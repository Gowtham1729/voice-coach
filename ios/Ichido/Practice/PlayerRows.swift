import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

struct PlayButton: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip
  /// What starting it is called. A list of takes says "Preview".
  var verb = "Play"

  var body: some View {
    let isPlaying = app.player.isPlaying(clip)
    Button {
      app.player.toggle(clip)
    } label: {
      PlaySymbol(name: isPlaying ? "pause.fill" : "play.fill")
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(action(isPlaying)) \(clip.isReference ? "reference" : clip.name)")
  }

  private func action(_ isPlaying: Bool) -> String {
    if isPlaying { return "Pause" }
    guard app.player.isActive(clip), app.player.time > 0 else { return verb }
    return clip.isAtEnd(app.player.time) ? "Replay" : "Resume"
  }
}

/// The round pale button of every row that plays.
struct PlaySymbol: View {
  let name: String

  var body: some View {
    Image(systemName: name)
      .font(.system(size: 14, weight: .semibold))
      .foregroundStyle(Studio.accent)
      .frame(width: 36, height: 36)
      .background(Phone.soft, in: Circle())
      .frame(width: 44, height: 44)
      .contentShape(Rectangle())
  }
}

/// One recording: play, name, time, a waveform to seek in, and a larger player.
struct PlayerRow: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let clip: SoundClip

  var body: some View {
    let isMissing = !clip.isAvailable
    ViewThatFits(in: .horizontal) {
      if !size.isAccessibilitySize {
        HStack(spacing: 8) {
          PlayButton(clip: clip).disabled(isMissing)
          title(isMissing: isMissing)
          SeekableWave(clip: clip).frame(minWidth: 72).disabled(isMissing)
          tools(isMissing)
        }
      }
      VStack(alignment: .leading, spacing: 0) {
        ViewThatFits(in: .horizontal) {
          HStack {
            PlayButton(clip: clip).disabled(isMissing)
            title(isMissing: isMissing)
            Spacer(minLength: 0)
            tools(isMissing)
          }
          VStack(alignment: .leading) {
            HStack {
              PlayButton(clip: clip).disabled(isMissing)
              title(isMissing: isMissing)
            }
            tools(isMissing)
          }
        }
        if !isMissing { SeekableWave(clip: clip) }
      }
    }
    .frame(minHeight: 54)
  }

  @ViewBuilder
  private func tools(_ isMissing: Bool) -> some View {
    if clip.isReference { SpeedMenu().disabled(isMissing) }
    expandButton.disabled(isMissing)
  }

  private func title(isMissing: Bool) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(clip.name).fontWeight(.medium).lineLimit(1)
      if isMissing {
        Text("Audio is missing").font(.subheadline).foregroundStyle(Studio.secondary)
      } else {
        ClipTime(clip: clip)
      }
    }
    .fixedSize(horizontal: !size.isAccessibilitySize, vertical: false)
  }

  private var expandButton: some View {
    Button {
      app.player.open(clip)
      app.path.append(.playback(clip.id))
    } label: {
      Image(systemName: "arrow.up.left.and.arrow.down.right")
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(Studio.accent)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Open \(clip.isReference ? "reference" : clip.name) in Playback")
  }
}

/// Use the same space for elapsed time and duration so the seek target never moves.
struct ClipTime: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip

  var body: some View {
    let isActive = app.player.isActive(clip)
    Text(Phone.clock(clip.duration))
      .hidden()
      .overlay(alignment: .leading) {
        Text(Phone.clock(isActive ? app.player.time : clip.duration))
      }
      .font(.subheadline.monospacedDigit())
      .foregroundStyle(Studio.secondary)
      .lineLimit(1)
      .accessibilityElement(children: .ignore)
      // Read when asked, never while a short clip plays.
      .accessibilityLabel(
        isActive
          ? "\(Phone.spoken(app.player.time)) of \(Phone.spoken(clip.duration))"
          : "Length \(Phone.spoken(clip.duration))")
  }
}

struct SeekableWave: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip
  var barWidth: CGFloat = 2
  var spacing: CGFloat = 1.5

  var body: some View {
    let isActive = app.player.isActive(clip)
    let time = isActive ? app.player.time : 0
    WaveBars(
      levels: app.levels(clip.id),
      color: clip.isReference ? Phone.reference : Studio.accent,
      progress: isActive && clip.duration > 0 ? time / clip.duration : nil,
      barWidth: barWidth, spacing: spacing
    )
    .frame(height: 28)
    // Easier to touch than it looks.
    .padding(.vertical, 8)
    .modifier(TimeDrag(duration: clip.duration) { app.player.seek(clip, to: $0) })
    .accessibilityElement()
    .accessibilityLabel("Position in \(clip.isReference ? "reference" : clip.name)")
    .accessibilityValue("\(Phone.spoken(time)) of \(Phone.spoken(clip.duration))")
    .accessibilityAdjustableAction { direction in
      app.player.seek(clip, to: time + (direction == .increment ? 0.5 : -0.5))
    }
  }
}

/// Applies to the reference on its own. Pairs, words and lead-ins always play at 1×.
struct SpeedMenu: View {
  @Environment(AppState.self) private var app
  static let speeds: [Float] = [0.5, 0.75, 1, 1.25]

  var body: some View {
    @Bindable var player = app.player
    Menu {
      Picker("Reference speed", selection: $player.referenceRate) {
        ForEach(Self.speeds, id: \.self) { Text(Self.name($0)).tag($0) }
      }
    } label: {
      HStack(spacing: 3) {
        Text(Self.name(player.referenceRate)).fontWeight(.medium)
        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
      }
      .foregroundStyle(Studio.accent)
      .frame(minWidth: 44, minHeight: 44)
      .contentShape(Rectangle())
    }
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .accessibilityLabel("Reference speed, \(Self.name(player.referenceRate))")
  }

  static func name(_ speed: Float) -> String {
    "\(speed.formatted(.number.precision(.fractionLength(0...2))))×"
  }
}

/// Plays named sounds in order. The same button stops them.
struct SequenceButton: View {
  @Environment(AppState.self) private var app
  let title: String
  /// What will be heard, in order, for people who can't see the arrow caption.
  var spokenTitle: String?
  var caption: String?
  let id: String
  let items: [SoundItem]
  var onStart: (() -> Void)?

  var body: some View {
    let isPlaying = app.player.isPlaying(label: id)
    Button {
      if !isPlaying { onStart?() }
      app.player.toggle(items, label: id)
    } label: {
      VStack(alignment: .leading, spacing: 2) {
        Label(isPlaying ? "Stop" : title, systemImage: isPlaying ? "stop.fill" : "play.fill")
          .fontWeight(.medium)
          .foregroundStyle(Studio.accent)
        if let caption {
          Text(caption).font(.footnote).foregroundStyle(Studio.secondary)
        }
      }
      .multilineTextAlignment(.leading)
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(isPlaying ? "Stop playback" : spokenTitle ?? title)
    .disabled(!items.allSatisfy { $0.clip.isAvailable })
  }
}

/// The recordings on Practice, one row each, and one button for both.
struct PlayerCard: View {
  @Environment(AppState.self) private var app
  let session: CoachingSession

  private let pairID = "both"

  var body: some View {
    let clips = app.pair.compactMap { app.clip($0.id) }
    VStack(alignment: .leading, spacing: 0) {
      ForEach(clips, id: \.id) { clip in
        PlayerRow(clip: clip)
        if clip.id != clips.last?.id || clips.count == 2 { Divider() }
      }
      if clips.count == 2 { footer(clips) }
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 6)
    .frame(maxWidth: .infinity)
    .studioCard(cornerRadius: Phone.cardRadius)
  }

  private func footer(_ clips: [SoundClip]) -> some View {
    let player = app.player
    let isActive = player.label == pairID
    return Spread {
      if isActive, let current = player.current {
        HStack(spacing: 8) {
          Text("\(player.index + 1) of \(player.items.count)").fontWeight(.semibold)
          Text(
            player.next.map { "\(current.clip.name), then \($0.clip.name)" } ?? current.clip.name
          )
          .foregroundStyle(Studio.secondary)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
        Spacer(minLength: 0)
        TextButton(title: "Stop", symbol: "stop.fill") { player.stop() }
          .accessibilityLabel("Stop playback")
      } else {
        SequenceButton(
          title: "Play both clips",
          spokenTitle: "Play \(clips[0].name), then \(clips[1].name)", id: pairID,
          items: clips.map { SoundItem(clip: $0) })
        Spacer(minLength: 0)
        Text("\(clips[0].name) → \(clips[1].name)").font(.subheadline)
          .foregroundStyle(Studio.secondary).accessibilityHidden(true)
      }
    }
    .frame(minHeight: 46)
  }
}
