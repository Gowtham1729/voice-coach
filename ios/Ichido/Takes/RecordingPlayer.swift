import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// The player of one recording: which voice, where it is, and Play. It stays in place while the
/// words and charts above it change, and grows for finer control.
struct RecordingPlayer: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let listening: RecordingListening
  /// The voices double as the key of the pitch chart.
  let showsLines: Bool
  /// With a home indicator, the player may sit a little closer to it.
  @State private var bottomInset: CGFloat = 0

  var body: some View {
    if let clip = listening.clip {
      let hasReference = app.session?.mimicReference != nil
      let isExpanded = listening.isExpanded && clip.isAvailable
      VStack(spacing: 6) {
        if isExpanded, listening.hidesWords, hasTimes { HiddenWordBar(listening: listening) }
        Group {
          if isExpanded {
            VStack(spacing: 4) {
              if hasReference { voices }
              expanded(clip)
            }
          } else {
            HStack(spacing: 12) {
              ListenButton(listening: listening, clip: clip)
              VStack(spacing: 0) {
                if hasReference {
                  HStack(spacing: 0) {
                    voices
                    if clip.isAvailable { expandButton }
                  }
                }
                track(clip)
              }
              if !hasReference, clip.isAvailable { expandButton }
            }
          }
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .padding(.top, hasReference ? 4 : 10)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .studioCard(cornerRadius: Phone.cardRadius)
      }
      .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      .padding(.horizontal, Phone.margin)
      .padding(.top, 6)
      .padding(.bottom, bottomInset > 0 ? -10 : 6)
      .frame(maxWidth: 640)
      .frame(maxWidth: .infinity)
      .background(Studio.background)
      .onGeometryChange(for: CGFloat.self) {
        $0.safeAreaInsets.bottom
      } action: {
        bottomInset = $0
      }
      .background { PlaybackFollower(listening: listening, clip: clip) }
    }
  }

  private var hasTimes: Bool { listening.take?.transcription?.words.isEmpty == false }

  // MARK: - Voices

  @ViewBuilder
  private var voices: some View {
    if size.isAccessibilitySize {
      Picker(
        "Listen to",
        selection: Binding(get: { listening.voice }, set: { listening.listen(to: $0) })
      ) {
        Text("Reference").tag(Voice.reference)
        Text(listening.clip(.recording)?.name ?? "").tag(Voice.recording)
      }
      .pickerStyle(.menu)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    } else {
      HStack(spacing: 4) {
        voiceButton(.reference)
        voiceButton(.recording)
      }
      .frame(maxWidth: 278)
      .frame(maxWidth: .infinity)
      .accessibilityElement(children: .contain)
      .accessibilityLabel("Listen to")
    }
  }

  private func voiceButton(_ voice: Voice) -> some View {
    let isSelected = listening.voice == voice
    // While two words play in turn, the line moves to the one that is heard.
    let isMarked = (listening.heardVoice ?? listening.voice) == voice
    return Button {
      listening.listen(to: voice)
    } label: {
      HStack(spacing: 6) {
        if showsLines { LineKey(voice: voice).frame(width: 16) }
        Text(listening.clip(voice)?.name ?? "").lineLimit(1).minimumScaleFactor(0.8)
      }
      .font(.subheadline.weight(isSelected ? .semibold : .regular))
      .foregroundStyle(
        listening.heardVoice == voice
          ? Studio.accent : isSelected ? Studio.ink : Studio.secondary
      )
      .frame(maxWidth: .infinity, minHeight: 44)
      .overlay(alignment: .bottom) {
        Capsule().fill(isMarked ? Studio.accent : .clear).frame(width: 20, height: 2)
          .padding(.bottom, 3)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  // MARK: - Track

  @ViewBuilder
  private func track(_ clip: SoundClip, height: CGFloat = 27) -> some View {
    if clip.isAvailable {
      VStack(spacing: 0) {
        SeekableWave(clip: clip, height: height, onSeek: listening.seek)
          .id(clip.id)
        Times(clip: clip, showsRate: !listening.isExpanded)
      }
    } else {
      Text("\(clip.name) audio is missing").font(.subheadline)
        .foregroundStyle(Studio.secondary)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
  }

  private func expanded(_ clip: SoundClip) -> some View {
    VStack(spacing: 2) {
      track(clip, height: 91)
      ZStack {
        HStack(spacing: 0) {
          symbolButton("Stop and return to start", "stop.fill") { listening.stop() }
            .foregroundStyle(Studio.accent)
          Spacer()
          if clip.isReference { SpeedMenu() }
          expandButton
        }
        HStack(spacing: 12) {
          if !hasTimes {
            symbolButton("Back 5 seconds", "gobackward.5") { jump(-5, clip) }
              .foregroundStyle(Studio.accent)
          }
          ListenButton(listening: listening, clip: clip)
          if !hasTimes {
            symbolButton("Forward 5 seconds", "goforward.5") { jump(5, clip) }
              .foregroundStyle(Studio.accent)
          }
        }
      }
      .padding(.leading, -12)
    }
    .padding(.trailing, 4)
  }

  private func jump(_ seconds: Double, _ clip: SoundClip) {
    listening.seek(to: (app.player.position(in: clip) ?? 0) + seconds)
  }

  private var expandButton: some View {
    symbolButton(
      listening.isExpanded ? "Collapse player" : "Expand player",
      listening.isExpanded ? "chevron.down" : "chevron.up"
    ) {
      withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { listening.isExpanded.toggle() }
    }
    .foregroundStyle(
      listening.isExpanded || app.session?.mimicReference == nil
        ? Studio.accent : Studio.secondary
    )
    .padding(.trailing, -4)
  }

  private func symbolButton(
    _ name: String, _ symbol: String, action: @escaping () -> Void
  ) -> some View {
    Button(name, systemImage: symbol, action: action)
      .labelStyle(.iconOnly)
      .font(.body.weight(.medium))
      .frame(width: 44, height: 44)
      .contentShape(Rectangle())
      .buttonStyle(.plain)
  }
}

/// How each voice is drawn: gray and dashed, or blue and solid.
struct LineKey: View {
  let voice: Voice

  var body: some View {
    Canvas { context, size in
      var path = Path()
      path.move(to: CGPoint(x: 0, y: size.height / 2))
      path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
      context.stroke(
        path, with: .color(voice == .reference ? Phone.reference : Studio.accent),
        style: StrokeStyle(lineWidth: 2.3, dash: voice == .reference ? [4.4, 3] : []))
    }
    .frame(height: 3)
    .accessibilityHidden(true)
  }
}

/// Plays the full clip. While a word plays, it only stops that word.
private struct ListenButton: View {
  @Environment(AppState.self) private var app
  let listening: RecordingListening
  let clip: SoundClip

  var body: some View {
    let isPreviewing = app.player.isPreviewing
    Button {
      listening.togglePlayback()
    } label: {
      PlayCircle(isPlaying: isPreviewing || app.player.isPlaying(clip), stops: isPreviewing)
    }
    .buttonStyle(.plain)
    .disabled(!clip.isAvailable)
    .opacity(clip.isAvailable ? 1 : 0.4)
    .accessibilityLabel(
      isPreviewing
        ? "Stop word playback" : "\(action) \(clip.isReference ? "reference" : clip.name)")
  }

  private var action: String {
    if app.player.isPlaying(clip) { return "Pause" }
    guard let time = app.player.position(in: clip), time > 0 else { return "Play" }
    return clip.isAtEnd(time) ? "Replay" : "Resume"
  }
}

private struct Times: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip
  let showsRate: Bool

  var body: some View {
    let rate = app.player.referenceRate
    HStack {
      Text(Phone.clock(app.player.position(in: clip) ?? 0))
      Spacer()
      if showsRate, clip.isReference, rate != 1 {
        Text(SpeedPicker.name(rate)).fontWeight(.medium).foregroundStyle(Studio.accent)
        Spacer()
      }
      Text(Phone.clock(clip.duration))
    }
    .font(.caption.monospacedDigit())
    .foregroundStyle(Studio.secondary)
    // The waveform already says the time.
    .accessibilityHidden(true)
  }
}

/// Keeps the word in step with playback without drawing the page at every tick.
private struct PlaybackFollower: View {
  @Environment(AppState.self) private var app
  let listening: RecordingListening
  let clip: SoundClip

  var body: some View {
    Color.clear.onChange(of: app.player.time) {
      if app.player.isPlaying(clip) { listening.follow() }
    }
  }
}

/// Moves by word and plays one, by number, where the text itself can't be shown.
private struct HiddenWordBar: View {
  @Environment(AppState.self) private var app
  let listening: RecordingListening

  var body: some View {
    if let clip = listening.clip, let recording = listening.take,
      let words = recording.transcription?.words
    {
      WordStepper(
        clip: clip, recording: recording, words: words,
        position: app.player.position(in: clip) ?? 0, isHidden: true,
        seek: listening.seek)
    }
  }
}

/// Steps through the words of one clip and plays the one it is on.
struct WordStepper: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip
  let recording: PracticeSession
  let words: [TranscriptWord]
  let position: Double
  let isHidden: Bool
  let seek: (Double) -> Void

  var body: some View {
    let index = words.lastIndex { $0.start <= position + 0.02 } ?? 0
    let word = words[index]
    let title = isHidden ? "word \(index + 1)" : "“\(PracticeWords.clean(word.word))”"
    // The word is found from the time, so a step goes to the next different time.
    let previous = words.last { $0.start < word.start - 0.02 }
    let next = words.first { $0.start > word.start + 0.02 }
    HStack {
      arrow("Previous word", "chevron.left", to: previous)
      Spacer(minLength: 0)
      PreviewButton(
        title: "Hear \(title)", spokenTitle: "Hear just \(title), \(clip.name)", id: "word",
        items: [.word(word.start...max(word.start, word.end), in: clip, of: recording)]
      )
      .lineLimit(2).minimumScaleFactor(0.65)
      Spacer(minLength: 0)
      arrow("Next word", "chevron.right", to: next)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 2)
    .studioCard(cornerRadius: Phone.cardRadius)
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
  }

  private func arrow(_ name: String, _ symbol: String, to word: TranscriptWord?) -> some View {
    Button(name, systemImage: symbol) { if let word { seek(word.start) } }
      .labelStyle(.iconOnly)
      .fontWeight(.semibold)
      .foregroundStyle(word == nil ? Studio.secondary.opacity(0.4) : Studio.accent)
      .frame(width: 44, height: 44)
      .contentShape(Rectangle())
      .buttonStyle(.plain)
      .disabled(word == nil)
  }
}
