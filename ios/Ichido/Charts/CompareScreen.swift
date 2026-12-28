import SwiftUI
import VoiceCoachCore

enum CompareView: String, CaseIterable, Identifiable {
  case words = "Words"
  case pitch = "Pitch"
  case timing = "Timing"
  case emphasis = "Emphasis"
  var id: Self { self }
}

/// One recording next to its reference. It stays with the recording it was opened for, and
/// switching between words and charts never interrupts the player.
struct CompareScreen: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let id: UUID
  @State private var view = CompareView.words
  @State private var word: Int?
  @State private var cursor: Double?
  @State private var playsReference = false

  init(id: UUID, word: Int?) {
    self.id = id
    _word = State(initialValue: word)
  }

  var body: some View {
    if let session = app.session, let data = app.comparisonData(for: id),
      let reference = session.mimicReference, let recording = app.clip(id)
    {
      comparison(
        data, transcript: reference.take.transcription,
        clips: ClipPair(reference: SoundClip(reference: reference), recording: recording))
    } else {
      // The transcript changed while this was open.
      ContentUnavailableView(
        "Nothing to compare", systemImage: "waveform",
        description: Text("Comparing words needs clear, timed words in both clips."))
    }
  }

  private struct RowFocus: Equatable {
    let view: CompareView
    let word: Int?
  }

  private func comparison(
    _ data: ComparisonData, transcript: TranscriptionResult?, clips: ClipPair
  ) -> some View {
    let current = data.words.first { $0.id == word } ?? data.words.first
    return ScrollViewReader { reader in
      CardPage {
        if view == .words, let current, let transcript {
          WordComparison(
            word: current, transcript: transcript, takeName: clips.recording.name,
            select: { choose($0, in: data, clips) }, matched: Set(data.words.map(\.id)))
        } else if view == .pitch {
          PlayingPitch(data: data, clips: clips, cursor: cursor) { move(to: $0, in: data, clips) }
            .card()
        } else {
          chart(data, name: clips.recording.name) { choose($0, in: data, clips) }.card()
        }
      }
      .task(id: RowFocus(view: view, word: word)) {
        guard view == .timing || view == .emphasis, let word else { return }
        await Task.yield()
        if !Task.isCancelled { reader.scrollTo(word) }
      }
    }
    .navigationTitle("Compare")
    .toolbar {
      if view != .words {
        ToolbarItem(placement: .topBarTrailing) { share(data, name: clips.recording.name) }
      }
    }
    .safeAreaInset(edge: .top, spacing: 0) {
      viewPicker.padding(.horizontal, Phone.margin).padding(.vertical, 6)
        .frame(maxWidth: .infinity).background(Studio.background)
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      VStack(spacing: 6) {
        if let current, let index = data.words.firstIndex(of: current) {
          WordBar(
            title: current.text, canGoBack: index > 0, canGoForward: index + 1 < data.words.count,
            onStep: { choose(data.words[index + $0].id, in: data, clips) },
            items: [
              .word(current.reference, in: clips.reference),
              .word(current.take, in: clips.recording),
            ])
        }
        ComparePlayer(clips: clips, data: data, playsReference: $playsReference)
      }
      .padding(.horizontal, Phone.margin).padding(.vertical, 6)
      .frame(maxWidth: 640).frame(maxWidth: .infinity)
      .background(Studio.background)
    }
    .onAppear {
      if app.player.isActive(clips.reference) { playsReference = true }
      if cursor == nil, let current { focus(current, in: data) }
    }
    .background {
      PlaybackFollower(data: data, clips: clips) { id in
        if word != id { word = id }
      }
    }
  }

  @ViewBuilder
  private var viewPicker: some View {
    let picker = Picker("Compare", selection: $view) {
      ForEach(CompareView.allCases) { Text($0.rawValue).tag($0) }
    }
    if size.isAccessibilitySize {
      picker.pickerStyle(.menu).dynamicTypeSize(...DynamicTypeSize.accessibility1)
    } else {
      picker.pickerStyle(.segmented).controlSize(.large)
    }
  }

  private func share(_ data: ComparisonData, name: String) -> some View {
    ShareLink(
      item: SharedImage(name: "Ichido \(view.rawValue.lowercased()) chart") {
        ChartExport(title: "Reference and \(name)") { chart(data, name: name) }
      },
      preview: SharePreview("\(view.rawValue) · Reference and \(name)")
    ) {
      Label("Share chart", systemImage: "square.and.arrow.up")
    }
  }

  @ViewBuilder
  private func chart(
    _ data: ComparisonData, name: String, select: ((Int) -> Void)? = nil
  ) -> some View {
    switch view {
    case .words, .pitch: PitchChart(data: data, takeName: name, cursor: cursor)
    case .timing:
      WordBars(kind: .timing, data: data, takeName: name, selected: word, onSelect: select)
    case .emphasis:
      WordBars(kind: .emphasis, data: data, takeName: name, selected: word, onSelect: select)
    }
  }

  // MARK: - Following a word

  private func focus(_ selected: ComparisonData.Word, in data: ComparisonData) {
    word = selected.id
    let middle = (selected.reference.lowerBound + selected.reference.upperBound) / 2
    let voiced = data.referencePitch.joined().filter { selected.reference.contains($0.time) }
    cursor = voiced.min { abs($0.time - middle) < abs($1.time - middle) }?.time ?? middle
  }

  private func choose(_ id: Int, in data: ComparisonData, _ clips: ClipPair) {
    guard let selected = data.words.first(where: { $0.id == id }) else { return }
    focus(selected, in: data)
    seek(selected.reference.lowerBound, in: data, clips)
  }

  private func move(to time: Double, in data: ComparisonData, _ clips: ClipPair) {
    cursor = time
    word = data.word(at: time, reference: true)?.id
    seek(time, in: data, clips)
  }

  /// `time` is on the reference's timeline.
  private func seek(_ time: Double, in data: ComparisonData, _ clips: ClipPair) {
    if playsReference {
      app.player.seek(clips.reference, to: time)
    } else {
      app.player.seek(clips.recording, to: data.time(time, fromReference: true))
    }
  }
}

struct ClipPair {
  let reference: SoundClip
  let recording: SoundClip

  func contains(_ clip: SoundClip) -> Bool { clip.id == reference.id || clip.id == recording.id }
}

/// Plays one voice at a time. Changing the voice carries on from the same word.
private struct ComparePlayer: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let clips: ClipPair
  let data: ComparisonData
  @Binding var playsReference: Bool

  var body: some View {
    let clip = playsReference ? clips.reference : clips.recording
    VStack(spacing: 6) {
      if size.isAccessibilitySize {
        picker.pickerStyle(.menu).dynamicTypeSize(...DynamicTypeSize.accessibility1)
      } else {
        picker.pickerStyle(.segmented).controlSize(.large)
      }
      if clip.isAvailable {
        HStack(spacing: 12) {
          PlayButton(clip: clip)
          SeekableWave(clip: clip).id(clip.id)
          ClipTime(clip: clip).dynamicTypeSize(...DynamicTypeSize.accessibility1)
          if clip.isReference { SpeedMenu() }
        }
      } else {
        Label("Audio unavailable", systemImage: "speaker.slash")
          .foregroundStyle(Studio.secondary).frame(minHeight: 44)
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 10)
    .frame(maxWidth: .infinity)
    .studioCard(cornerRadius: Phone.cardRadius)
  }

  private var picker: some View {
    // Swift 6.3 crashes when a setter is passed by name.
    Picker(
      "Listen to", selection: Binding(get: { playsReference }, set: { change($0) })
    ) {
      Text("Reference").tag(true)
      Text(clips.recording.name).tag(false)
    }
  }

  private func change(_ toReference: Bool) {
    guard toReference != playsReference else { return }
    let from = playsReference ? clips.reference : clips.recording
    let to = toReference ? clips.reference : clips.recording
    playsReference = toReference
    if app.player.isActive(from), to.isAvailable {
      app.player.switchTo(to, at: data.time(app.player.time, fromReference: !toReference))
    } else {
      app.player.stop()
    }
  }
}

/// Keep high-frequency playhead changes local to the plot.
private struct PlayingPitch: View {
  @Environment(AppState.self) private var app
  let data: ComparisonData
  let clips: ClipPair
  let cursor: Double?
  let move: (Double) -> Void
  @State private var lastTime: Double?

  var body: some View {
    let player = app.player
    PitchChart(
      data: data, takeName: clips.recording.name, cursor: lastTime ?? cursor, onDrag: move
    )
    .onChange(of: player.time, initial: true) { update() }
    .onChange(of: player.current) { update() }
  }

  private func update() {
    let player = app.player
    guard let item = player.current, item.range == nil, clips.contains(item.clip) else { return }
    lastTime = item.clip.isReference ? player.time : data.time(player.time, fromReference: false)
  }
}

/// Word views update only at word boundaries.
private struct PlaybackFollower: View {
  @Environment(AppState.self) private var app
  let data: ComparisonData
  let clips: ClipPair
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
    guard let item = player.current, item.range == nil, clips.contains(item.clip),
      let word = data.word(at: player.time, reference: item.clip.isReference)
    else { return }
    follow(word.id)
  }
}

/// Moves between words and plays the chosen one, and nothing else. When both clips have the word,
/// the button says that it plays both versions.
struct WordBar: View {
  let title: String
  let canGoBack: Bool
  let canGoForward: Bool
  let onStep: (Int) -> Void
  let items: [SoundItem]
  var onPlay: (() -> Void)?

  var body: some View {
    let audible = items.filter(\.clip.isAvailable)
    HStack {
      arrow("Previous word", symbol: "chevron.left", isEnabled: canGoBack) { onStep(-1) }
      Spacer(minLength: 0)
      SequenceButton(
        title: audible.count == 2 ? "Compare “\(title)”" : "Hear “\(title)”",
        spokenTitle: "Hear just \(title), "
          + audible.map(\.clip.name).joined(separator: ", then "),
        id: "selected-word", items: audible, onStart: onPlay
      )
      .disabled(audible.isEmpty)
      .lineLimit(2).minimumScaleFactor(0.65)
      Spacer(minLength: 0)
      arrow("Next word", symbol: "chevron.right", isEnabled: canGoForward) { onStep(1) }
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 2)
    .studioCard(cornerRadius: Phone.cardRadius)
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
