import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

struct PlayButton: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip

  var body: some View {
    let isPlaying = app.player.isPlaying(clip)
    Button {
      app.player.toggle(clip)
    } label: {
      PlayCircle(isPlaying: isPlaying)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(action(isPlaying)) \(clip.isReference ? "reference" : clip.name)")
  }

  private func action(_ isPlaying: Bool) -> String {
    if isPlaying { return "Pause" }
    guard app.player.isActive(clip), app.player.time > 0 else { return "Play" }
    return clip.isAtEnd(app.player.time) ? "Replay" : "Resume"
  }
}

/// The face of every round play button.
struct PlayCircle: View {
  let isPlaying: Bool
  var size: CGFloat = 44

  var body: some View {
    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
      .font(.system(size: size * 16 / 44, weight: .semibold))
      .foregroundStyle(isPlaying ? .white : Studio.accent)
      .frame(width: size, height: size)
      .background(isPlaying ? Phone.brand : Phone.soft, in: Circle())
      .contentShape(Circle())
  }
}

/// One voice of a recording's details: play, name, length and a waveform to seek in.
struct TrackRow: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip

  var body: some View {
    HStack(spacing: 12) {
      PlayButton(clip: clip).disabled(!clip.isAvailable)
      VStack(alignment: .leading, spacing: 0) {
        Spread {
          Text(clip.name).fontWeight(.medium)
          Spacer(minLength: 0)
          Text(
            clip.isAvailable
              ? app.player.progressText(clip) ?? Phone.clock(clip.duration) : "Audio is missing"
          )
          .font(.subheadline.monospacedDigit()).foregroundStyle(Studio.secondary)
        }
        if clip.isAvailable { SeekableWave(clip: clip) }
      }
    }
  }
}

extension SoundPlayer {
  /// "0:00.9 / 0:02.1" while a clip plays or is paused.
  func progressText(_ clip: SoundClip) -> String? {
    isActive(clip) ? "\(Phone.clock(time)) / \(Phone.clock(clip.duration))" : nil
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
  var height: CGFloat = 28

  private func seek(_ seconds: Double) { app.player.seek(clip, to: seconds) }

  var body: some View {
    let isActive = app.player.isActive(clip)
    let time = isActive ? app.player.time : 0
    WaveBars(
      levels: app.levels(clip.id),
      color: clip.isReference ? Phone.reference : Studio.accent,
      progress: isActive && clip.duration > 0 ? time / clip.duration : nil
    )
    .frame(height: height)
    // Easier to touch than it looks.
    .padding(.vertical, 8)
    .modifier(TimeDrag(duration: clip.duration) { seek($0) })
    .accessibilityElement()
    .accessibilityLabel("Position in \(clip.isReference ? "reference" : clip.name)")
    .accessibilityValue("\(Phone.spoken(time)) of \(Phone.spoken(clip.duration))")
    .accessibilityAdjustableAction { direction in
      seek(time + (direction == .increment ? 0.5 : -0.5))
    }
  }
}

/// Applies to the reference on its own. Single words always play at 1×.
struct SpeedMenu: View {
  @Environment(AppState.self) private var app

  var body: some View {
    let speed = SpeedPicker.name(app.player.referenceRate)
    Menu {
      SpeedPicker()
    } label: {
      HStack(spacing: 3) {
        Text(speed).fontWeight(.medium)
        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
      }
      .foregroundStyle(Studio.accent)
      .frame(minWidth: 44, minHeight: 44)
      .contentShape(Rectangle())
    }
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .accessibilityLabel("Reference speed, \(speed)")
  }
}

struct SpeedPicker: View {
  @Environment(AppState.self) private var app
  private static let speeds: [Float] = [0.5, 0.75, 1, 1.25]

  var body: some View {
    @Bindable var player = app.player
    Picker("Reference speed", selection: $player.referenceRate) {
      ForEach(Self.speeds, id: \.self) { Text(Self.name($0)).tag($0) }
    }
  }

  static func name(_ speed: Float) -> String {
    "\(speed.formatted(.number.precision(.fractionLength(0...2))))×"
  }
}

/// Plays one part of a clip, or the same word in two of them. The same button stops them.
struct SequenceButton: View {
  @Environment(AppState.self) private var app
  let title: String
  /// Names what will be heard, in order.
  var spokenTitle: String?
  let id: String
  let items: [SoundItem]
  var onStart: (() -> Void)?

  var body: some View {
    let isPlaying = app.player.isPlaying(label: id)
    TextButton(title: isPlaying ? "Stop" : title, symbol: isPlaying ? "stop.fill" : "ear") {
      if !isPlaying { onStart?() }
      app.player.toggle(items, label: id)
    }
    .accessibilityLabel(isPlaying ? "Stop playback" : spokenTitle ?? title)
    .disabled(!items.allSatisfy { $0.clip.isAvailable })
  }
}
