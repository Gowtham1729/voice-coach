import SwiftUI
import VoiceCoachCore

// MARK: - Pitch

/// One word, what its pitch did, and the pitch of both voices around it.
struct ComparePitch: View {
  @Environment(\.dynamicTypeSize) private var size
  @ScaledMetric(relativeTo: .title) private var titleSize: CGFloat = 31
  let data: ComparisonData
  let listening: RecordingListening

  var body: some View {
    let name = listening.clip(.recording)?.name ?? ""
    if let word = listening.word(in: data) {
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          title(word)
          Spacer(minLength: 8)
          Button("Pitch readings and scale", systemImage: "info.circle") {
            listening.showsReadings.toggle()
          }
          .labelStyle(.iconOnly)
          .font(.title3)
          .foregroundStyle(listening.showsReadings ? Studio.accent : Studio.secondary)
          .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
          .frame(width: 44, height: 44)
          .contentShape(Rectangle())
          .buttonStyle(.plain)
          .padding(.trailing, -10)
          .accessibilityValue(listening.showsReadings ? "Shown" : "Hidden")
        }
        Text(PitchReading.summary(word, in: listening.voice))
          .font(.system(size: min(titleSize * 0.58, 30)))
          .foregroundStyle(Studio.secondary)
          .fixedSize(horizontal: false, vertical: true)
        PitchPlot(data: data, word: word, takeName: name, listening: listening)
          .containerRelativeFrame(.vertical) { height, _ in max(125, min(254, height * 0.46)) }
          .padding(.top, 32)
        if size.isAccessibilitySize { PitchKey(takeName: name).padding(.top, 25) }
        if listening.showsReadings {
          Divider().padding(.top, 28).padding(.bottom, 13)
          PitchReadings(data: data, word: word, takeName: name, listening: listening)
        }
      }
      .padding(.horizontal, Phone.margin + 10)
      .padding(.top, 14)
      .padding(.bottom, 32)
    }
  }

  private func title(_ word: ComparisonData.Word) -> some View {
    let voice = listening.voice
    let token = word.token(in: voice)
    return WordButton(
      text: word.text(in: voice), label: word.text(in: voice), name: listening.clip?.name ?? "",
      isSelected: true, isPlaying: listening.heardVoice == voice, isDifferent: word.isDifferent,
      offersMenu: listening.offersMenu(for: token)
    ) {
      listening.hear(token)
    } actions: {
      CompareWordButton(word: word, listening: listening)
    }
    .font(.system(size: min(titleSize, 48), weight: .semibold))
  }
}

/// What the pitch of a word did, in words and in numbers.
enum PitchReading {
  static func summary(_ word: ComparisonData.Word, in voice: Voice) -> String {
    if word.isDifferent {
      return voice == .reference
        ? "Your transcript reads “\(word.takeText)”." : "The reference reads “\(word.text)”."
    }
    guard let reference = word.referencePitch, let take = word.takePitch else {
      return "Too little pitch to compare."
    }
    if abs(take - reference) < 0.5 { return "Similar pitch in both voices." }
    return take > reference ? "Your pitch was higher." : "Your pitch was lower."
  }

  /// Why one or both voices have no number here.
  static func gap(_ word: ComparisonData.Word, reference: Double?, take: Double?) -> String? {
    if word.isDifferent { return "Pitch is compared only on matching words." }
    switch (reference, take) {
    case (nil, nil): return "No clear pitch at this point."
    case (nil, _), (_, nil): return "Only one voice has a clear pitch here."
    default: return nil
    }
  }
}

extension ComparisonData {
  var referenceLine: PlotLine {
    PlotLine(segments: referencePitch, color: Phone.reference, isDashed: true)
  }
  var takeLine: PlotLine { PlotLine(segments: takePitch, color: Studio.accent) }

  /// Semitones of both voices at a moment of the reference. Different words have none.
  func pitch(at time: Double, of word: Word) -> (reference: Double?, take: Double?) {
    word.isDifferent ? (nil, nil) : (referenceLine.value(at: time), takeLine.value(at: time))
  }
}

private struct PitchPlot: View {
  let data: ComparisonData
  let word: ComparisonData.Word
  let takeName: String
  let listening: RecordingListening

  var body: some View {
    let edge = data.pitchScale.range.upperBound
    let shows = listening.showsReadings
    PlotFrame(
      scale: PlotScale(range: -edge...edge, ticks: [-edge, 0, edge]),
      tickLabel: { value in
        if shows { return "\(Phone.whole(value)) st" }
        return value > 0 ? "Higher" : value < 0 ? "Lower" : "Usual"
      }, labelWidth: 44, font: .footnote
    ) {
      LinePlot(
        lines: [data.referenceLine, data.takeLine], scale: data.pitchScale, duration: data.duration
      )
      .background { WordBand(range: word.reference, duration: data.duration) }
      .overlay { PitchMarks(data: data, word: word, listening: listening) }
      .modifier(TimeDrag(duration: data.duration, onChange: listening.seekPitch))
    }
    .modifier(PitchSlider(data: data, word: word, takeName: takeName, listening: listening))
  }
}

/// The word in focus, behind the lines.
private struct WordBand: View {
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  let range: ClosedRange<Double>
  let duration: Double

  var body: some View {
    GeometryReader { geometry in
      let start = TimelineScale.x(
        for: range.lowerBound, duration: duration, width: geometry.size.width)
      let end = TimelineScale.x(
        for: range.upperBound, duration: duration, width: geometry.size.width)
      RoundedRectangle(cornerRadius: 7)
        .fill(reduceTransparency ? Phone.soft : Studio.accent.opacity(0.1))
        .frame(width: max(2, end - start))
        .offset(x: start)
    }
  }
}

/// The moment and both values there. Only this is drawn again while the sound plays.
private struct PitchMarks: View {
  let data: ComparisonData
  let word: ComparisonData.Word
  let listening: RecordingListening

  var body: some View {
    let time = listening.pitchTime(in: data)
    let values = data.pitch(at: time, of: word)
    GeometryReader { geometry in
      let x = TimelineScale.x(for: time, duration: data.duration, width: geometry.size.width)
      if listening.showsPitchTime {
        Rectangle().fill(Studio.secondary).frame(width: 1).offset(x: x)
      }
      ForEach([Voice.reference, .recording], id: \.self) { voice in
        if let value = voice == .reference ? values.reference : values.take {
          Circle().fill(
            voice == .reference ? AnyShapeStyle(Phone.solidReference) : AnyShapeStyle(Studio.accent)
          )
          .frame(width: 8, height: 8)
          .padding(1.6)
          .background(Studio.background, in: Circle())
          .position(x: x, y: data.pitchScale.y(value, height: geometry.size.height))
        }
      }
    }
    .allowsHitTesting(false)
  }
}

private struct PitchSlider: ViewModifier {
  let data: ComparisonData
  let word: ComparisonData.Word
  let takeName: String
  let listening: RecordingListening

  func body(content: Content) -> some View {
    let time = listening.pitchTime(in: data)
    content
      .accessibilityElement()
      .accessibilityLabel("Pitch in semitones, reference dashed, \(takeName) solid")
      .accessibilityValue(value(at: time))
      .accessibilityAdjustableAction { direction in
        let step = data.duration / 20
        listening.seekPitch(
          to: max(0, min(data.duration, time + (direction == .increment ? step : -step))))
      }
  }

  private func value(at time: Double) -> String {
    let values = data.pitch(at: time, of: word)
    return [
      Phone.spoken(time),
      values.reference.map { "Reference \(Phone.signed($0)) semitones" },
      values.take.map { "\(takeName) \(Phone.signed($0)) semitones" },
      PitchReading.gap(word, reference: values.reference, take: values.take),
    ].compactMap { $0 }.joined(separator: ", ")
  }
}

private struct PitchReadings: View {
  let data: ComparisonData
  let word: ComparisonData.Word
  let takeName: String
  let listening: RecordingListening

  var body: some View {
    let values = data.pitch(at: listening.pitchTime(in: data), of: word)
    let gap = PitchReading.gap(word, reference: values.reference, take: values.take)
    VStack(alignment: .leading, spacing: 8) {
      Text(
        [gap, "Pitch is in semitones (st). Zero is each voice’s usual pitch."]
          .compactMap { $0 }.joined(separator: " ")
      )
      .font(.subheadline).foregroundStyle(Studio.secondary)
      .fixedSize(horizontal: false, vertical: true)
      if let value = values.reference { row("Reference", .reference, value) }
      if let value = values.take { row(takeName, .recording, value) }
    }
  }

  private func row(_ name: String, _ voice: Voice, _ value: Double) -> some View {
    Spread {
      HStack(spacing: 7) {
        LineKey(voice: voice).frame(width: 20)
        Text(name)
      }
      Spacer(minLength: 8)
      Text("\(Phone.signed(value)) st").fontWeight(.medium).monospacedDigit()
        .foregroundStyle(voice == .reference ? Studio.secondary : Studio.accent)
    }
    .accessibilityElement(children: .combine)
  }
}

private struct PitchKey: View {
  let takeName: String

  var body: some View {
    HStack(spacing: 16) {
      ForEach([Voice.reference, .recording], id: \.self) { voice in
        HStack(spacing: 7) {
          LineKey(voice: voice).frame(width: 20)
          Text(voice == .reference ? "Reference" : takeName)
        }
      }
    }
    .font(.subheadline).foregroundStyle(Studio.secondary)
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .accessibilityHidden(true)
  }
}

// MARK: - Sharing

/// The chart on screen, as a picture with its scale and key.
struct ComparisonChart {
  let view: CompareView
  let data: ComparisonData
  let name: String
  let word: ComparisonData.Word?

  var title: String { "\(view.rawValue) chart" }
  var detail: String { "Reference and \(name)" }

  @MainActor @ViewBuilder
  var picture: some View {
    switch view {
    case .words, .pitch:
      VStack(alignment: .leading, spacing: 14) {
        PitchKey(takeName: name)
        PlotFrame(scale: data.pitchScale, startLabel: "Start", endLabel: "End") {
          LinePlot(
            lines: [data.referenceLine, data.takeLine], scale: data.pitchScale,
            duration: data.duration)
        }
        .frame(height: 210)
        Text("Semitones from each voice’s usual pitch.").font(.footnote)
          .foregroundStyle(Studio.secondary)
      }
    case .timing: WordBars(kind: .timing, data: data, takeName: name, selected: word)
    case .emphasis: WordBars(kind: .emphasis, data: data, takeName: name, selected: word)
    }
  }
}

// MARK: - Timing and emphasis

/// The bars on the page. Tapping a row plays its word in the voice that is listened to.
struct CompareBars: View {
  let kind: WordBars.Kind
  let data: ComparisonData
  let listening: RecordingListening
  @Environment(\.dynamicTypeSize) private var size
  @State private var layout = BarLayout()
  @State private var height: CGFloat = 0

  var body: some View {
    let word = listening.word(in: data)
    ScrollViewReader { reader in
      CardPage {
        WordBars(
          kind: kind, data: data, takeName: listening.clip(.recording)?.name ?? "", selected: word,
          listening: listening
        ) { id, frame in
          layout.rows[id] = frame
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .card()
        .id(BarLayout.top)
        .coordinateSpace(.named(BarLayout.space))
      }
      // Room to start at a whole row even when the last word is chosen.
      .contentMargins(.bottom, size.isAccessibilitySize ? 150 : 60, for: .scrollContent)
      .onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: {
        height = $0
      }
      .task(id: Focus(kind: kind, word: word?.id, height: height)) {
        // The summary above the rows may need another line for this word.
        try? await Task.sleep(for: .milliseconds(30))
        guard !Task.isCancelled else { return }
        let start = layout.start(showing: word?.id, in: height)
        reader.scrollTo(start, anchor: .top)
        guard layout.height != height else { return }
        // While the player grows, the page can't scroll as far as it can afterwards.
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        layout.height = height
        reader.scrollTo(start, anchor: .top)
      }
    }
  }

  private struct Focus: Equatable {
    let kind: WordBars.Kind
    let word: Int?
    let height: CGFloat
  }
}

/// Where the rows are, to start the page at the summary or at a whole row, never in between.
@MainActor
final class BarLayout {
  static let space = "bars"
  /// The summary, above every row.
  static let top = -1
  var rows: [Int: CGRect] = [:]
  /// The height the page last settled at.
  var height: CGFloat = 0

  /// What to put at the top so this word is seen whole: the summary while both fit, or else the
  /// earliest row that still leaves room for it.
  func start(showing word: Int?, in height: CGFloat) -> Int {
    guard let word, let row = rows[word], row.maxY > height else { return Self.top }
    let first =
      rows
      .filter { $0.value.minY <= row.minY && row.maxY - $0.value.minY <= height }
      .min { $0.value.minY < $1.value.minY }
    return first?.key ?? word
  }
}

/// One row per word with a bar for the reference above a bar for the take.
struct WordBars: View {
  enum Kind { case timing, emphasis }

  let kind: Kind
  let data: ComparisonData
  let takeName: String
  let selected: ComparisonData.Word?
  /// Nil in a shared picture, where nothing can be played.
  var listening: RecordingListening?
  var onFrame: ((Int, CGRect) -> Void)?

  @Environment(\.dynamicTypeSize) private var size
  @ScaledMetric private var nameWidth: CGFloat = 76
  @ScaledMetric private var valueWidth: CGFloat = 62

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if let selected {
        Text(summary(selected)).font(.title3.weight(.semibold))
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityAddTraits(.isHeader)
      }
      Text(
        (kind == .timing ? "Word length. " : "Emphasis relative to each clip’s speech level. ")
          + "Reference above, \(takeName) below."
      )
      .font(.subheadline).foregroundStyle(Studio.secondary)
      .fixedSize(horizontal: false, vertical: true)
      .padding(.bottom, 4)
      let scale = largest
      ForEach(data.words) { word in
        row(word, scale: scale)
          .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .named(BarLayout.space))
          } action: {
            onFrame?(word.id, $0)
          }
          .id(word.id)
        if kind == .timing, let pause = word.pause, max(pause.reference, pause.take) >= 0.1 {
          pauseRow(pause)
        }
      }
    }
  }

  @ViewBuilder
  private func row(_ word: ComparisonData.Word, scale: Double) -> some View {
    if let listening {
      let token = word.token(in: listening.voice)
      let values = "Reference \(text(values(word).0)), \(takeName) \(text(values(word).1))"
      WordMenu(offersMenu: listening.offersMenu(for: token)) {
        listening.hear(token)
      } label: {
        bars(word, scale: scale)
      } actions: {
        CompareWordButton(word: word, listening: listening)
      }
      .accessibilityLabel("Hear “\(word.text)” in \(listening.clip?.name ?? "")")
      .accessibilityValue(values)
      .accessibilityAddTraits(word == selected ? .isSelected : [])
    } else {
      bars(word, scale: scale)
    }
  }

  private func bars(_ word: ComparisonData.Word, scale: Double) -> some View {
    let isSelected = word == selected
    // Large names need the width, so the bars move below them.
    let isStacked = size.isAccessibilitySize
    let layout =
      isStacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
      : AnyLayout(HStackLayout(spacing: 8))
    return layout {
      Text(word.text).fontWeight(isSelected ? .semibold : .regular)
        .foregroundStyle(isSelected ? Studio.accent : Studio.ink)
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(width: isStacked ? nil : nameWidth, alignment: .leading)
      HStack(spacing: 8) {
        VStack(spacing: 6) {
          bar(values(word).0, scale: scale, color: Phone.reference)
          bar(values(word).1, scale: scale, color: Studio.accent)
        }
        .overlay {
          if kind == .emphasis {
            Rectangle().fill(Studio.secondary.opacity(0.7)).frame(width: 1)
              .padding(.vertical, -8)
          }
        }
        VStack(alignment: .trailing, spacing: 0) {
          Text(text(values(word).0)).foregroundStyle(Phone.reference)
          Text(text(values(word).1)).foregroundStyle(Studio.accent)
        }
        .font(.footnote).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        .frame(width: valueWidth, alignment: .trailing)
      }
    }
    .foregroundStyle(Studio.ink)
    .padding(.horizontal, 8)
    .padding(.vertical, isStacked ? 8 : 0)
    .frame(minHeight: 44)
    .background(isSelected ? Phone.soft : .clear, in: RoundedRectangle(cornerRadius: 10))
    .contentShape(Rectangle())
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .padding(.horizontal, -8)
  }

  private func values(_ word: ComparisonData.Word) -> (Double?, Double?) {
    switch kind {
    case .timing: (word.referenceLength * 1000, word.takeLength * 1000)
    case .emphasis: (word.referenceEmphasis, word.takeEmphasis)
    }
  }

  private var largest: Double {
    let all = data.words.flatMap { [values($0).0, values($0).1] }.compactMap { $0 }.map(abs)
    return max(all.max() ?? 1, kind == .timing ? 100 : 3)
  }

  private func bar(_ value: Double?, scale: Double, color: Color) -> some View {
    GeometryReader { geometry in
      let full = kind == .timing ? geometry.size.width : geometry.size.width / 2
      let width = max(3, full * CGFloat(abs(value ?? 0) / scale))
      let start: CGFloat =
        kind == .timing ? 0 : (value ?? 0) < 0 ? geometry.size.width / 2 - width : full
      if value != nil {
        Capsule().fill(color).frame(width: width, height: 8).offset(x: start)
      }
    }
    .frame(height: 8)
  }

  private func text(_ value: Double?) -> String {
    guard let value else { return "–" }
    switch kind {
    case .timing: return "\(Int(value.rounded())) ms"
    case .emphasis:
      return
        "\(Phone.whole(value)) dB"
    }
  }

  private func pauseRow(_ pause: (reference: Double, take: Double)) -> some View {
    let reference = Int((pause.reference * 1000).rounded())
    let take = Int((pause.take * 1000).rounded())
    return Text("Pause   \(reference) ms / \(take) ms").font(.footnote).monospacedDigit()
      .foregroundStyle(Studio.secondary)
      .padding(.horizontal, 12)
      .padding(.vertical, 5)
      .background(Studio.background, in: Capsule())
      .frame(maxWidth: .infinity)
      .dynamicTypeSize(...DynamicTypeSize.accessibility1)
      .accessibilityLabel(
        "Pause, reference \(reference) milliseconds, \(takeName) \(take) milliseconds")
  }

  private func summary(_ word: ComparisonData.Word) -> String {
    if word.isDifferent { return "Different words here." }
    return switch kind {
    case .timing: WordDifference.length(word, name: "“\(word.text)”")
    case .emphasis: WordDifference.emphasis(word, name: "“\(word.text)”")
    }
  }
}

/// The same difference in words, always from the numbers as they are shown.
enum WordDifference {
  static func length(_ word: ComparisonData.Word, name: String) -> String {
    let change = word.lengthChange
    if change == 0 { return "\(name) was the same length." }
    return "\(name) was \(abs(change)) ms \(change < 0 ? "shorter" : "longer")."
  }

  static func emphasis(_ word: ComparisonData.Word, name: String) -> String {
    guard let change = word.emphasisChange else {
      return "\(name) couldn’t be measured."
    }
    if change == 0 { return "\(name) was at the same level." }
    return "\(name) was \(abs(change)) dB \(change < 0 ? "quieter" : "louder")."
  }
}
