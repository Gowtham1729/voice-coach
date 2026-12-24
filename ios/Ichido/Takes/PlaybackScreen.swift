import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// One recording at full width. Opening and closing it keeps the sound and the place.
struct PlaybackScreen: View {
  @Environment(AppState.self) private var app
  @State private var id: UUID
  /// Where the clip waits while a single word plays.
  @State private var rest = 0.0

  init(id: UUID) { _id = State(initialValue: id) }

  var body: some View {
    if let clip = app.clip(id) {
      let recording = app.recording(id)
      let words = recording?.transcription?.words ?? []
      let isHidden = app.session?.hidesWords ?? false
      CardPage {
        VStack(alignment: .leading, spacing: 12) {
          HStack {
            Eyebrow(clip.name)
            Spacer()
            if clip.isReference { SpeedMenu().padding(.vertical, -12).disabled(!clip.isAvailable) }
          }
          if isHidden {
            Text("Words are hidden.").foregroundStyle(Studio.secondary)
          } else if let text = recording?.transcription?.text {
            Text(text).font(text.count > 90 ? .headline : .title3.weight(.semibold))
          }
          if clip.isAvailable {
            Track(clip: clip, rest: $rest)
            Transport(clip: clip, rest: $rest)
          } else {
            Label("Audio is unavailable", systemImage: "speaker.slash")
          }
          if app.player.isActive(clip), app.player.isSequence {
            let place = "\(app.player.index + 1) of \(app.player.items.count)"
            Text(app.player.next.map { "\(place) · Next: \($0.clip.name)" } ?? place)
              .font(.subheadline).foregroundStyle(Studio.secondary).frame(maxWidth: .infinity)
          }
        }
        .card()
        if words.isEmpty && clip.isAvailable {
          jumps(clip)
        } else if !words.isEmpty {
          WordSection(clip: clip, words: words, isHidden: isHidden, rest: $rest) { id = $0 }
        }
      }
      .navigationTitle("Playback")
      .onChange(of: app.player.time) {
        if app.player.isActive(clip) { rest = app.player.time }
      }
      .onChange(of: app.player.current) { old, new in
        if old?.clip.id == clip.id, let new, new.range == nil, app.player.isPlaying {
          // The next clip of a pair takes over this page.
          id = new.clip.id
          rest = app.player.time(in: new.clip)
        } else if new == nil, rest >= clip.duration - 0.1 {
          rest = 0
        }
      }
      .onAppear {
        if app.player.isActive(clip) { rest = app.player.time(in: clip) }
      }
    }
  }

  private func jumps(_ clip: SoundClip) -> some View {
    Spread {
      TextButton(title: "Back 5 seconds", symbol: "gobackward.5") { jump(-5, clip) }
      Spacer(minLength: 0)
      TextButton(title: "Forward 5 seconds", symbol: "goforward.5") { jump(5, clip) }
    }
    .font(.subheadline)
    .card()
  }

  private func jump(_ seconds: Double, _ clip: SoundClip) {
    app.player.seek(clip, to: rest + seconds)
    rest = app.player.time(in: clip)
  }
}

private struct Track: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip
  @Binding var rest: Double

  var body: some View {
    let time = app.player.isActive(clip) ? app.player.time : rest
    VStack(spacing: 8) {
      WaveBars(
        levels: app.levels(clip.id), color: clip.isReference ? Phone.reference : Studio.accent,
        progress: clip.duration > 0 ? time / clip.duration : 0, barWidth: 4, spacing: 1.6
      )
      .frame(height: 108)
      .modifier(TimeDrag(duration: clip.duration, onChange: seek))
      .accessibilityElement()
      .accessibilityLabel("Position in \(clip.isReference ? "reference" : clip.name)")
      .accessibilityValue("\(Phone.spoken(time)) of \(Phone.spoken(clip.duration))")
      .accessibilityAdjustableAction { seek(time + ($0 == .increment ? 0.5 : -0.5)) }
      HStack {
        Text(Phone.clock(time)).fontWeight(.medium)
        Spacer()
        Text(Phone.clock(clip.duration)).foregroundStyle(Studio.secondary)
      }
      .monospacedDigit()
      .accessibilityHidden(true)
    }
  }

  private func seek(_ time: Double) {
    app.player.seek(clip, to: time)
    rest = app.player.time(in: clip)
  }
}

private struct Transport: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let clip: SoundClip
  @Binding var rest: Double

  var body: some View {
    let isPlaying = app.player.isPlaying(clip)
    let name = clip.isReference ? "reference" : clip.name
    let replay = !isPlaying && clip.isAtEnd(rest)
    let verb = isPlaying ? "Pause" : replay ? "Replay" : rest > 0 ? "Resume" : "Play"
    let layout =
      size.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      : AnyLayout(HStackLayout(spacing: 48))
    layout {
      TextButton(
        title: verb, symbol: isPlaying ? "pause.fill" : replay ? "arrow.counterclockwise" : "play.fill"
      ) {
        if !app.player.isActive(clip) { app.player.seek(clip, to: rest) }
        app.player.toggle(clip)
      }
      .accessibilityLabel("\(verb) \(name)")
      TextButton(title: "Stop", symbol: "stop.fill") {
        app.player.stop()
        rest = 0
      }
      .accessibilityLabel("Stop playback")
    }
    .frame(maxWidth: .infinity, alignment: size.isAccessibilitySize ? .leading : .center)
  }
}

/// Steps through the words of this clip, and to the same word in the other one.
private struct WordSection: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip
  let words: [TranscriptWord]
  let isHidden: Bool
  @Binding var rest: Double
  let onSwitch: (UUID) -> Void

  var body: some View {
    let index = words.lastIndex { $0.start <= rest + 0.02 } ?? 0
    let match = match(index)
    // Counted in the reference, so the same word has the same number everywhere.
    let title =
      isHidden
      ? "Word \((match?.referenceIndex ?? index) + 1)" : PracticeWords.clean(words[index].word)
    let items = items(index, match)
    Eyebrow("Selected word").padding(.horizontal, 8).padding(.top, 8)
    // The word is found from the time, so a step goes to the next different time.
    let time = words[index].start
    let previous = words.last { $0.start < time - 0.02 }
    let next = words.first { $0.start > time + 0.02 }
    WordBar(
      title: title, canGoBack: previous != nil, canGoForward: next != nil,
      onStep: { if let word = $0 < 0 ? previous : next { move(to: word.start) } }, items: items,
      onPlay: { _ in rest = words[index].start })
    if let match, let other = app.clip(match.other) {
      VStack(spacing: 0) {
        LinkRow(
          title: "Switch to \(other.isReference ? "reference" : other.name) here",
          detail: "Same word · \(title)", symbol: "arrow.trianglehead.swap", showsChevron: false
        ) {
          guard other.isAvailable else {
            app.player.stop()
            app.player.playbackError = "\(other.name) audio is unavailable."
            return
          }
          // An excerpt that is playing isn't this clip, so the other one waits.
          if !app.player.isActive(clip) { app.player.stop() }
          app.player.switchTo(other, at: match.range.lowerBound)
          rest = match.range.lowerBound
          onSwitch(other.id)
        }
        .disabled(!other.isAvailable)
        if !other.isAvailable {
          Text("\(other.name) audio is unavailable.")
            .font(.subheadline).foregroundStyle(Studio.secondary)
        }
        if !isHidden {
          Divider()
          LinkRow(title: "Word comparison", symbol: "text.word.spacing") {
            app.path.append(.wordComparison(match.referenceIndex))
          }
        }
      }
      .card()
    }
  }

  private func move(to time: Double) {
    app.player.seek(clip, to: time)
    rest = app.player.time(in: clip)
  }

  private struct Match {
    let other: UUID
    let range: ClosedRange<Double>
    let referenceIndex: Int
  }

  /// Nil when the two recordings don't have this word in the same place for certain.
  private func match(_ index: Int) -> Match? {
    guard let reference = app.session?.mimicReference?.take,
      let take = app.inspectedTake, clip.isReference || take.id == clip.id,
      app.session?.isPartial(take.id) == false,
      let comparison = app.comparison(with: take),
      let pair = comparison.pairs.first(where: {
        (clip.isReference ? $0.referenceIndex : $0.attemptIndex) == index
      })
    else { return nil }
    let word = clip.isReference ? pair.attempt : pair.reference
    return Match(
      other: clip.isReference ? take.id : reference.id,
      range: word.start...max(word.start, word.end), referenceIndex: pair.referenceIndex)
  }

  /// Reference first, whichever clip is open.
  private func items(_ index: Int, _ match: Match?) -> [SoundItem] {
    let word = words[index]
    let own = SoundItem.word(word.start...max(word.start, word.end), in: clip)
    guard let match, let other = app.clip(match.other) else { return [own] }
    let second = SoundItem.word(match.range, in: other)
    return clip.isReference ? [own, second] : [second, own]
  }
}
