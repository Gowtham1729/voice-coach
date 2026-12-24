import SwiftUI
import VoiceCoachCore

/// One review destination. Switching between words and charts never interrupts the player.
struct ChartsScreen: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  @State private var metric: ChartMetric
  @State private var word: Int?
  @State private var cursor: Double?
  @State private var plot = AnalysisPlot.pitch
  @State private var showsWords: Bool
  @State private var initialized = false
  private let opensAtMetric: Bool

  init(metric: ChartMetric?, word: Int?, showsWords: Bool = false) {
    opensAtMetric = metric != nil
    _metric = State(initialValue: metric ?? .pitch)
    _word = State(initialValue: word)
    _showsWords = State(initialValue: showsWords)
  }

  var body: some View {
    if let session = app.session, let take = app.inspectedTake {
      let name = session.name(of: take.id)
      if let data = app.comparisonData {
        comparison(data, take: take, name: name, names: WordNames(areHidden: session.hidesWords))
      } else {
        single(take, name: name, hasReference: session.isMimic)
      }
    }
  }

  private struct RowFocus: Equatable {
    let metric: ChartMetric?
    let word: Int?
  }

  private func comparison(
    _ data: ComparisonData, take: PracticeSession, name: String, names: WordNames
  ) -> some View {
    @Bindable var app = app
    let pair = clips(take)
    let words = showsWords && !names.areHidden
    let current = data.words.first { $0.id == word } ?? data.words.first
    return ScrollViewReader { reader in
      CardPage {
        if words, let current, let transcript = app.session?.mimicReference?.take.transcription {
          WordComparison(
            word: current, transcript: transcript, takeName: name,
            select: { choose($0, in: data) }, matched: Set(data.words.map(\.id)))
          LinkRow(title: "Transcripts", symbol: "text.alignleft") { app.path.append(.transcripts) }
            .card()
        } else {
          if metric == .pitch {
            PlayingPitch(data: data, name: name, pair: pair, cursor: cursor) { time in
              move(to: time, in: data)
            }.card()
          } else {
            chart(data, name: name, names: names).card()
          }
        }
      }
      .task(id: RowFocus(metric: words ? nil : metric, word: word)) {
        guard !words, metric != .pitch, let word else { return }
        await Task.yield()
        if !Task.isCancelled { reader.scrollTo(word) }
      }
    }
    .navigationTitle(names.areHidden ? "Charts" : "Compare")
    .toolbar {
      if !words {
        ToolbarItem(placement: .topBarTrailing) { share(data, name: name, names: names) }
      }
    }
    .safeAreaInset(edge: .top, spacing: 0) {
      modePicker(hidden: names.areHidden)
        .padding(.horizontal, Phone.margin).padding(.vertical, 6)
        .frame(maxWidth: .infinity).background(Studio.background)
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      VStack(spacing: 6) {
        if let current, let index = data.words.firstIndex(of: current) {
          WordBar(
            title: names(current), canGoBack: index > 0, canGoForward: index + 1 < data.words.count,
            onStep: { offset in
              guard data.words.indices.contains(index + offset) else { return }
              choose(data.words[index + offset].id, in: data)
            },
            items: app.listeningSource.clips(in: pair).map {
              SoundItem.word($0.isReference ? current.reference : current.take, in: $0)
            })
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        ListeningPlayer(pair: pair, source: $app.listeningSource)
      }
      .padding(.horizontal, Phone.margin).padding(.vertical, 6)
      .frame(maxWidth: 640).frame(maxWidth: .infinity)
      .background(Studio.background)
    }
    .onAppear {
      guard !initialized else { return }
      initialized = true
      if !opensAtMetric { metric = app.lastMetric }
      if let current { focus(current, in: data) }
    }
    .onChange(of: metric) { _, metric in app.lastMetric = metric }
    .background {
      PlaybackFollower(data: data, pair: pair) { id in
        if word != id { word = id }
      }
    }
  }

  @ViewBuilder
  private func modePicker(hidden: Bool) -> some View {
    let selection = Binding<ChartMetric?>(
      get: { showsWords && !hidden ? nil : metric },
      set: { value in
        showsWords = value == nil
        if let value {
          metric = value
          if let data = app.comparisonData, let current = data.words.first(where: { $0.id == word }) {
            focus(current, in: data)
          }
        }
      })
    let picker = Picker("Compare", selection: selection) {
      if !hidden { Text("Words").tag(ChartMetric?.none) }
      ForEach(ChartMetric.allCases) { Text($0.rawValue).tag(Optional($0)) }
    }
    if size.isAccessibilitySize {
      picker.pickerStyle(.menu).dynamicTypeSize(...DynamicTypeSize.accessibility1)
    } else {
      picker.pickerStyle(.segmented).controlSize(.large)
    }
  }

  private func share(_ data: ComparisonData, name: String, names: WordNames) -> some View {
    ShareLink(
      item: SharedImage(name: "Ichido \(metric.rawValue.lowercased()) chart") {
        ChartExport(title: "Reference and \(name)") {
          chart(data, name: name, names: names)
        }
      },
      preview: SharePreview("\(metric.rawValue) · Reference and \(name)")
    ) {
      Label("Share chart", systemImage: "square.and.arrow.up")
    }
  }

  @ViewBuilder
  private func chart(
    _ data: ComparisonData, name: String, names: WordNames
  ) -> some View {
    switch metric {
    case .pitch:
      PitchChart(data: data, takeName: name, cursor: cursor, onDrag: nil)
    case .timing, .emphasis:
      WordBars(
        kind: metric == .timing ? .timing : .emphasis, data: data, takeName: name, names: names,
        selected: word
      ) { id in
        choose(id, in: data)
      }
    }
  }

  private func clips(_ take: PracticeSession) -> [SoundClip] {
    [app.session?.mimicReference?.take.id, take.id].compactMap { $0.flatMap(app.clip) }
  }

  private func focus(_ selected: ComparisonData.Word, in data: ComparisonData) {
    word = selected.id
    let middle = (selected.reference.lowerBound + selected.reference.upperBound) / 2
    let voiced = data.referencePitch.joined().filter { selected.reference.contains($0.time) }
    cursor = voiced.min { abs($0.time - middle) < abs($1.time - middle) }?.time ?? middle
  }

  private func choose(_ id: Int, in data: ComparisonData) {
    guard let selected = data.words.first(where: { $0.id == id }) else { return }
    focus(selected, in: data)
    app.exploredInComparison(id)
    seek(selected.reference.lowerBound, in: data)
  }

  private func move(to time: Double, in data: ComparisonData) {
    cursor = time
    word = data.word(at: time, reference: true)?.id
    app.exploredInComparison(word)
    seek(time, in: data)
  }

  private func seek(_ time: Double, in data: ComparisonData) {
    guard let take = app.inspectedTake else { return }
    let queue = app.listeningSource.clips(in: clips(take))
    let player = app.player
    guard let clip = player.matches(queue) ? player.current?.clip : queue.first else { return }
    player.seekFull(queue, to: clip.isReference ? time : data.time(time, fromReference: true))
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
    .navigationTitle("Analysis")
    .safeAreaInset(edge: .bottom) {
      if let clip = app.clip(take.id) {
        ListeningPlayer(pair: [clip], source: .constant(.recording))
          .padding(.horizontal, Phone.margin).background(Studio.background)
      }
    }
  }
}

/// Keep high-frequency playhead changes local to the plot.
private struct PlayingPitch: View {
  @Environment(AppState.self) private var app
  let data: ComparisonData
  let name: String
  let pair: [SoundClip]
  let cursor: Double?
  let move: (Double) -> Void
  @State private var lastTime: Double?

  var body: some View {
    let player = app.player
    PitchChart(data: data, takeName: name, cursor: lastTime ?? cursor, onDrag: move)
      .onChange(of: player.time, initial: true) { update() }
      .onChange(of: player.current) { update() }
  }

  private func update() {
    let player = app.player
    guard let item = player.current, item.range == nil,
      pair.contains(where: { $0.id == item.clip.id }) else { return }
    lastTime = item.clip.isReference ? player.time : data.time(player.time, fromReference: false)
  }
}

/// Word views update only at word boundaries.
private struct PlaybackFollower: View {
  @Environment(AppState.self) private var app
  let data: ComparisonData
  let pair: [SoundClip]
  let follow: (Int) -> Void

  var body: some View {
    let player = app.player
    Color.clear
      .onChange(of: player.time, initial: true) { update() }
      .onChange(of: player.current) { update() }
      .onChange(of: player.isPlaying) { if player.isPlaying { update() } }
  }

  private func update() {
    let player = app.player
    guard let item = player.current, item.range == nil,
      pair.contains(where: { $0.id == item.clip.id }) else { return }
    let reference = item.clip.isReference
    guard let word = data.word(at: player.time, reference: reference) else { return }
    follow(word.id)
  }
}

/// Moves between words and plays the chosen one. Stays in place while a chart scrolls.
struct WordBar: View {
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
        let audible = items.filter(\.clip.isAvailable)
        SequenceButton(
          title: "Hear “\(title)”", spokenTitle: "Hear just \(title), "
            + audible.map(\.clip.name).joined(separator: ", then "),
          id: "selected-word", items: audible,
          onStart: { if let first = audible.first { onPlay?(first) } }, symbol: "ear"
        )
        .disabled(audible.isEmpty)
        .lineLimit(2).minimumScaleFactor(0.65)
        Spacer()
        arrow("Next word", symbol: "chevron.right", isEnabled: canGoForward) { onStep(1) }
      }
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
