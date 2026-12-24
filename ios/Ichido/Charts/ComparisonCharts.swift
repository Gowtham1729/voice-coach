import SwiftUI
import VoiceCoachCore

/// How words are named on a chart. While they are hidden, only their place is shown.
struct WordNames {
  let areHidden: Bool

  func callAsFunction(_ word: ComparisonData.Word) -> String {
    areHidden ? "Word \(word.id + 1)" : word.text
  }

  func quoted(_ word: ComparisonData.Word) -> String {
    areHidden ? "Word \(word.id + 1)" : "“\(word.text)”"
  }
}

// MARK: - Pitch

struct PitchChart: View {
  let data: ComparisonData
  let takeName: String
  /// On the reference's timeline.
  let cursor: Double?
  var onDrag: ((Double) -> Void)?

  private var reference: PlotLine {
    PlotLine(segments: data.referencePitch, color: Phone.reference, isDashed: true)
  }
  private var take: PlotLine { PlotLine(segments: data.takePitch, color: Studio.accent) }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Pitch in semitones").font(.headline)
      Text("Each voice is centered on its own pitch.").font(.subheadline)
        .foregroundStyle(Studio.secondary)
      PlotFrame(scale: data.pitchScale, startLabel: "Start", endLabel: "End") {
        LinePlot(
          lines: [reference, take], scale: data.pitchScale, duration: data.duration,
          cursor: cursor
        )
        .modifier(TimeDrag(duration: data.duration) { onDrag?($0) })
      }
      .frame(height: 210)
      .accessibilityElement()
      .accessibilityLabel("Pitch in semitones, reference and \(takeName)")
      .accessibilityValue(
        "Reference \(value(reference)), \(takeName) \(value(take))"
      )
      .accessibilityAdjustableAction { direction in
        let step = data.duration / 20
        onDrag?(
          max(0, min(data.duration, (cursor ?? 0) + (direction == .increment ? step : -step))))
      }
      Divider()
      Group {
        LabeledContent("Reference (dashed)") { Text(value(reference)) }
          .foregroundStyle(Phone.reference)
        LabeledContent("\(takeName) (solid)") { Text(value(take)) }
          .foregroundStyle(Studio.accent)
      }
      .labeledContentStyle(ReadoutStyle())
    }
  }

  private func value(_ line: PlotLine) -> String {
    guard let cursor, let value = line.value(at: cursor) else { return "no pitch here" }
    return "\(Phone.signed(value)) st"
  }
}

private struct ReadoutStyle: LabeledContentStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack {
      configuration.label
      Spacer()
      configuration.content.fontWeight(.medium).monospacedDigit()
    }
    .frame(minHeight: 26)
  }
}

// MARK: - Timing and emphasis

/// One row per word with a bar for the reference above a bar for the take.
struct WordBars: View {
  enum Kind { case timing, emphasis }

  let kind: Kind
  let data: ComparisonData
  let takeName: String
  let names: WordNames
  let selected: Int?
  var onSelect: ((Int) -> Void)?

  @ScaledMetric private var nameWidth: CGFloat = 62
  @ScaledMetric private var valueWidth: CGFloat = 62

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(kind == .timing ? "Word length" : "Emphasis by word").font(.headline)
      Text(
        kind == .timing
          ? "Reference above, \(takeName) below."
          : "Relative to each clip’s speech level. Reference above, \(takeName) below."
      )
      .font(.subheadline).foregroundStyle(Studio.secondary)
      .padding(.bottom, 4)
      ForEach(data.words) { word in
        row(word).id(word.id)
        if kind == .timing, let pause = word.pause, max(pause.reference, pause.take) >= 0.1 {
          pauseRow(pause)
        }
      }
      if let word = data.words.first(where: { $0.id == selected }) {
        Text(summary(word)).font(.subheadline.weight(.semibold)).padding(.top, 6)
      }
    }
  }

  private func row(_ word: ComparisonData.Word) -> some View {
    let isSelected = word.id == selected
    return Button {
      onSelect?(word.id)
    } label: {
      HStack(spacing: 8) {
        Text(names(word)).fontWeight(isSelected ? .semibold : .regular)
          .foregroundStyle(isSelected ? Studio.accent : Studio.ink)
          .lineLimit(1).minimumScaleFactor(0.7)
          .frame(width: nameWidth, alignment: .leading)
        VStack(spacing: 7) {
          bar(values(word).0, color: Phone.reference)
          bar(values(word).1, color: Studio.accent)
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
      .padding(.horizontal, 8)
      .frame(minHeight: 46)
      .background(isSelected ? Phone.soft : .clear, in: RoundedRectangle(cornerRadius: 10))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .padding(.horizontal, -8)
    .accessibilityLabel(names(word))
    .accessibilityValue(
      "Reference \(text(values(word).0)), \(takeName) \(text(values(word).1))"
    )
    .accessibilityAddTraits(isSelected ? .isSelected : [])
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

  private func bar(_ value: Double?, color: Color) -> some View {
    GeometryReader { geometry in
      let full = kind == .timing ? geometry.size.width : geometry.size.width / 2
      let width = max(3, full * CGFloat(abs(value ?? 0) / largest))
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
        "\(Int(value.rounded()).formatted(.number.sign(strategy: .always(includingZero: false)))) dB"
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
      .accessibilityLabel(
        "Pause, reference \(reference) milliseconds, \(takeName) \(take) milliseconds")
  }

  private func summary(_ word: ComparisonData.Word) -> String {
    switch kind {
    case .timing: WordDifference.length(word, name: names.quoted(word))
    case .emphasis: WordDifference.emphasis(word, name: names.quoted(word))
    }
  }
}

/// The same difference in words, always from the numbers as they are shown.
enum WordDifference {
  static func length(_ word: ComparisonData.Word, name: String) -> String {
    let change =
      Int((word.takeLength * 1000).rounded()) - Int((word.referenceLength * 1000).rounded())
    if change == 0 { return "\(name) was the same length." }
    return "\(name) was \(abs(change)) ms \(change < 0 ? "shorter" : "longer")."
  }

  static func emphasis(_ word: ComparisonData.Word, name: String) -> String {
    guard let reference = word.referenceEmphasis, let take = word.takeEmphasis else {
      return "\(name) couldn’t be measured."
    }
    let change = Int(take.rounded()) - Int(reference.rounded())
    if change == 0 { return "\(name) was at the same level." }
    return "\(name) was \(abs(change)) dB \(change < 0 ? "lower" : "higher")."
  }
}
