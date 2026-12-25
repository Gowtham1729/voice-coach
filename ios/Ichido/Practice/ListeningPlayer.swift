import SwiftUI
import VoiceCoachCore

/// One transport for an entire sentence. Word previews have their own explicit action.
enum ListenTo: Hashable {
  case original, recording, both

  func clips(in pair: [SoundClip]) -> [SoundClip] {
    select(pair.filter(\.isAvailable))
  }

  fileprivate func select(_ available: [SoundClip]) -> [SoundClip] {
    guard available.count == 2 else { return available }
    switch self {
    case .original: return [available[0]]
    case .recording: return [available[1]]
    case .both: return available
    }
  }
}

extension SoundPlayer {
  func matches(_ clips: [SoundClip]) -> Bool {
    !clips.isEmpty && items.count == clips.count
      && zip(items, clips).allSatisfy { $0.range == nil && $0.clip.id == $1.id }
  }

  func toggleFull(_ clips: [SoundClip]) {
    if matches(clips) {
      if isPlaying { pause() } else { resume() }
    } else {
      cue(clips, at: 0, playing: true)
    }
  }

  func seekFull(_ clips: [SoundClip], to seconds: Double) {
    if matches(clips), let current {
      seek(current.clip, to: seconds)
    } else {
      cue(clips, at: seconds, playing: false)
    }
  }
}

/// The sources share one Play button. Both plays the original first.
struct ListeningPlayer: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let pair: [SoundClip]
  @Binding var source: ListenTo

  var body: some View {
    let available = pair.filter(\.isAvailable)
    let clips = source.select(available)
    let player = app.player
    let active = player.matches(clips)
    VStack(spacing: 6) {
      if let first = clips.first {
        let clip = active ? player.current?.clip ?? first : first
        if available.count == 2 {
          if size.isAccessibilitySize {
            picker.pickerStyle(.menu).dynamicTypeSize(...DynamicTypeSize.accessibility1)
          } else {
            picker.pickerStyle(.segmented).controlSize(.large)
          }
        }
        if available.count < pair.count, let missing = pair.first(where: { $0.id != first.id }) {
          Text("\(missing.name) audio is unavailable.").font(.subheadline)
            .foregroundStyle(Studio.secondary)
        }
        HStack(spacing: 12) {
          FullPlayButton(clips: clips, active: active, clip: clip)
          VStack(alignment: .leading, spacing: 0) {
            SeekableWave(clip: clip) { player.seekFull(clips, to: $0) }
              .id(clip.id)
            HStack {
              if clips.count > 1 || available.count == 1 {
                Text(label(clip)).fontWeight(.medium)
              }
              Spacer(minLength: 0)
              PlayerClock(clip: clip)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .font(.footnote).foregroundStyle(Studio.secondary)
          }
          if clip.isReference, clips.count == 1 { SpeedMenu() }
        }
      } else {
        Label("Audio unavailable", systemImage: "speaker.slash")
          .foregroundStyle(Studio.secondary)
      }
    }
    .padding(.horizontal, 14).padding(.vertical, 10)
    .frame(maxWidth: .infinity)
    .studioCard(cornerRadius: Phone.cardRadius)
    .onAppear {
      // Returning from the detailed player can change which voice is active.
      if let current = player.current, current.range == nil, !player.isSequence,
        pair.count == 2, pair.contains(where: { $0.id == current.clip.id })
      {
        source = current.clip.id == pair.first?.id ? .original : .recording
      }
    }
  }

  private var picker: some View {
    Picker("Listen to", selection: Binding(get: { source }, set: { change($0) })) {
      Text(pair.first?.isReference == true ? "Reference" : "Previous").tag(ListenTo.original)
      Text(pair.first?.isReference == true ? "You" : "Selected").tag(ListenTo.recording)
      Text("Both").tag(ListenTo.both)
    }
  }

  private func label(_ clip: SoundClip) -> String {
    if clip.isReference { return "Reference" }
    if pair.first?.isReference == true, clip.id == pair.last?.id { return "You" }
    return clip.name
  }

  private func change(_ next: ListenTo) {
    guard next != source else { return }
    let player = app.player
    let previous = source.clips(in: pair)
    source = next
    let clips = next.clips(in: pair)
    guard player.matches(previous), let from = player.current?.clip, let to = clips.first
    else {
      player.stop()
      return
    }
    var position = player.time
    if next == .both {
      position = 0
    } else if from.id != to.id {
      if let take = app.inspectedTake, let alignment = app.comparison(with: take) {
        position = alignment.matchingTime(position, fromReference: from.isReference)
      } else {
        position = 0
      }
    }
    player.cue(clips, at: position, playing: player.isPlaying)
  }
}

private struct PlayerClock: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip

  var body: some View {
    Text("\(Phone.clock(app.player.time(in: clip))) / \(Phone.clock(clip.duration))")
      .monospacedDigit().accessibilityHidden(true)
  }
}

private struct FullPlayButton: View {
  @Environment(AppState.self) private var app
  let clips: [SoundClip]
  let active: Bool
  let clip: SoundClip

  var body: some View {
    let player = app.player
    let playing = active && player.isPlaying
    let replay = !playing && active && clip.isAtEnd(player.time)
    let action = playing ? "Pause" : replay ? "Replay" : active && player.time > 0 ? "Resume" : "Play"
    let remaining = active ? clips.dropFirst(player.index) : clips[...]
    return Button { player.toggleFull(clips) } label: {
      Image(systemName: playing ? "pause.fill" : replay ? "arrow.counterclockwise" : "play.fill")
        .font(.system(size: 21, weight: .semibold)).foregroundStyle(.white)
        .frame(width: 50, height: 50).background(Phone.brand, in: Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(action) \(remaining.map(\.name).joined(separator: ", then "))")
  }
}
