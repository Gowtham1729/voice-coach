import SwiftUI
import VoiceCoachCore

/// The evidence behind a suggestion, and the same words to hear.
struct ChartsScreen: View {
  @Environment(AppState.self) private var app
  @State private var metric: ChartMetric
  @State private var word: Int?
  @State private var cursor: Double?
  @State private var plot = AnalysisPlot.pitch
  private let opensAtMetric: Bool

  init(metric: ChartMetric?, word: Int?) {
    opensAtMetric = metric != nil
    _metric = State(initialValue: metric ?? .pitch)
    _word = State(initialValue: word)
  }

  var body: some View {
    if let session = app.session, let take = app.inspectedTake {
      let name = session.name(of: take.id)
      if let data = app.comparisonData {
        ScrollViewReader { reader in
          comparison(
            data, take: take, name: name, names: WordNames(areHidden: session.hidesWords))
          .task(id: RowFocus(metric: metric, word: word)) {
            guard metric != .pitch, let word else { return }
            // The picker changes the row hierarchy and the player reserves a bottom inset.
            await Task.yield()
            guard !Task.isCancelled else { return }
            reader.scrollTo(word)
          }
        }
      } else {
        single(take, name: name, hasReference: session.isMimic)
      }
    }
  }

  private struct RowFocus: Equatable {
    let metric: ChartMetric
    let word: Int?
  }

  // MARK: - Reference and take

  private func comparison(
    _ data: ComparisonData, take: PracticeSession, name: String, names: WordNames
  ) -> some View {
    CardPage {
      Text("Reference and \(name)").font(.title3.weight(.semibold)).padding(.horizontal, 6)
        .accessibilityAddTraits(.isHeader)
      Picker("Chart", selection: $metric) {
        ForEach(ChartMetric.allCases) { Text($0.rawValue).tag($0) }
      }
      .pickerStyle(.segmented)
      .controlSize(.large)
      chart(data, name: name, names: names).card()
      ShareLink(
        item: SharedImage(name: "Ichido \(metric.rawValue.lowercased()) chart") {
          ChartExport(title: "Reference and \(name)") {
            chart(data, name: name, names: names)
          }
        },
        preview: SharePreview("\(metric.rawValue) · Reference and \(name)")
      ) {
        Label("Share chart", systemImage: "square.and.arrow.up").fontWeight(.medium)
          .frame(minHeight: 44)
      }
      .padding(.horizontal, 8)
    }
    .navigationTitle("Charts")
    .safeAreaInset(edge: .bottom) {
      if let current = data.words.first(where: { $0.id == word }) {
        WordBar(
          title: names(current),
          canGoBack: current.id != data.words.first?.id,
          canGoForward: current.id != data.words.last?.id,
          onStep: { step(by: $0, in: data) },
          items: clips(take).map { clip in
            SoundItem.word(clip.isReference ? current.reference : current.take, in: clip)
          }
        )
        .padding(.horizontal, Phone.margin)
        .padding(.vertical, 8)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(Studio.background)
      }
    }
    .onAppear {
      if !opensAtMetric { metric = app.lastMetric }
      let isKnown = data.words.contains { $0.id == word }
      select(isKnown ? word : data.words.first?.id, in: data)
    }
    .onChange(of: metric) { _, metric in app.lastMetric = metric }
  }

  @ViewBuilder
  private func chart(
    _ data: ComparisonData, name: String, names: WordNames
  ) -> some View {
    switch metric {
    case .pitch:
      PitchChart(data: data, takeName: name, cursor: cursor) { time in
        cursor = time
        // The word bar follows the finger.
        word = data.words.last { $0.reference.lowerBound <= time }?.id ?? data.words.first?.id
      }
    case .timing, .emphasis:
      WordBars(
        kind: metric == .timing ? .timing : .emphasis, data: data, takeName: name, names: names,
        selected: word
      ) { id in
        select(id, in: data)
        app.exploredInComparison(id)
      }
    }
  }

  private func clips(_ take: PracticeSession) -> [SoundClip] {
    [app.session?.mimicReference?.take.id, take.id].compactMap { $0.flatMap(app.clip) }
  }

  private func step(by offset: Int, in data: ComparisonData) {
    guard let index = data.words.firstIndex(where: { $0.id == word }),
      data.words.indices.contains(index + offset)
    else { return }
    app.player.stop()
    select(data.words[index + offset].id, in: data)
    app.exploredInComparison(word)
  }

  /// Puts the cursor where the word's pitch can be read, near its middle.
  private func select(_ id: Int?, in data: ComparisonData) {
    word = id
    guard let word = data.words.first(where: { $0.id == id }) else { return }
    let middle = (word.reference.lowerBound + word.reference.upperBound) / 2
    let voiced = data.referencePitch.joined().filter { word.reference.contains($0.time) }
    cursor =
      voiced.min { abs($0.time - middle) < abs($1.time - middle) }?.time ?? middle
  }

  // MARK: - One take

  private func single(_ take: PracticeSession, name: String, hasReference: Bool) -> some View {
    CardPage {
      Text(name).font(.title3.weight(.semibold)).padding(.horizontal, 6)
        .accessibilityAddTraits(.isHeader)
      TakePlots(recording: take, plot: $plot).card()
      if hasReference {
        Text("Comparing words needs clear, timed words in both clips.").font(.subheadline)
          .foregroundStyle(Studio.secondary).padding(.horizontal, 8)
      }
      ShareTakeChart(take: take, name: name, plot: plot)
    }
    .navigationTitle("Charts")
  }
}

/// Moves between words and plays the chosen one. Stays in place while a chart scrolls.
struct WordBar: View {
  @Environment(AppState.self) private var app
  let title: String
  let canGoBack: Bool
  let canGoForward: Bool
  let onStep: (Int) -> Void
  let items: [SoundItem]
  var onPlay: ((SoundItem) -> Void)?

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        arrow("Previous word", symbol: "chevron.left", isEnabled: canGoBack) { onStep(-1) }
        Spacer()
        Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.6)
        Spacer()
        arrow("Next word", symbol: "chevron.right", isEnabled: canGoForward) { onStep(1) }
      }
      Divider()
      Spread {
        ForEach(items, id: \.clip.id) { item in
          if item.clip.id != items.first?.clip.id { Spacer(minLength: 0) }
          SequenceButton(
            title: item.clip.name, spokenTitle: "Play \(title), \(item.clip.name)",
            id: "word-\(item.clip.id)", items: [item],
            onStart: onPlay.map { play in { play(item) } }
          )
          .lineLimit(1)
        }
      }
      // The spacer between them must not stretch a stack of two.
      .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 2)
    .studioCard(cornerRadius: Phone.cardRadius)
  }

  private func arrow(
    _ name: String, symbol: String, isEnabled: Bool, action: @escaping () -> Void
  ) -> some View {
    Button(name, systemImage: symbol, action: action)
      .labelStyle(.iconOnly)
      .accessibilityValue(title)
      .fontWeight(.semibold)
      .foregroundStyle(isEnabled ? Studio.accent : Studio.secondary.opacity(0.4))
      .frame(width: 44, height: 44)
      .contentShape(Rectangle())
      .buttonStyle(.plain)
      .disabled(!isEnabled)
  }
}
