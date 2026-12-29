import SwiftUI

/// The whole clip with the part that will be practiced: hear it, move its ends, hear it again.
struct TrimCard: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let audio: SoundClip
  let peaks: [Float]
  let range: PracticeClipSelection
  let onMove: (_ time: Double, _ isStart: Bool) -> Void
  let onPlaySelection: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      header
      TrimTrack(audio: audio, peaks: peaks, range: range, onMove: onMove)
      controls
    }
    .card()
  }

  @ViewBuilder
  private var header: some View {
    let name = Text(audio.name).font(.headline).lineLimit(2)
    let playClip = PlayClipButton(audio: audio)
    if size.isAccessibilitySize {
      VStack(alignment: .leading, spacing: 4) {
        name
        playClip
      }
    } else {
      HStack(spacing: 8) {
        name
        Spacer(minLength: 0)
        playClip.fixedSize()
      }
    }
  }

  private var controls: some View {
    HStack(spacing: 12) {
      PlaySelectionButton(action: onPlaySelection)
      Spread {
        Text("\(Phone.clock(range.start)) – \(Phone.clock(range.end))")
          .fontWeight(.semibold).foregroundStyle(Studio.ink)
        Spacer(minLength: 0)
        ClipPosition(audio: audio)
      }
      .font(.subheadline.monospacedDigit())
      // The handles and the position in the clip say the same to VoiceOver.
      .accessibilityHidden(true)
    }
  }
}

/// Where Play clip goes on, once the playhead was put somewhere in the clip.
private struct ClipPosition: View {
  @Environment(AppState.self) private var app
  let audio: SoundClip

  var body: some View {
    if app.player.isActive(audio) {
      Text(Phone.clock(app.player.time)).foregroundStyle(Studio.secondary)
    }
  }
}

/// Always plays only the part that will be saved, wherever the playhead was left.
private struct PlaySelectionButton: View {
  @Environment(AppState.self) private var app
  let action: () -> Void

  var body: some View {
    let isPlaying = app.player.isPlaying(label: PhrasePreview.label)
    let isPaused = app.player.label == PhrasePreview.label && !isPlaying
    Button(action: action) { PlayCircle(isPlaying: isPlaying, size: 52) }
      .buttonStyle(.plain)
      .accessibilityLabel("\(isPlaying ? "Pause" : isPaused ? "Resume" : "Play") selection")
  }
}

/// Plays the sound around the selection, from the playhead if it was moved. It is always as wide as
/// its longest word.
private struct PlayClipButton: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let audio: SoundClip

  var body: some View {
    let isPlaying = app.player.isPlaying(audio)
    let title = "\(isPlaying ? "Pause" : app.player.isActive(audio) ? "Resume" : "Play") clip"
    Button {
      app.player.toggle(audio)
    } label: {
      Text("Resume clip").hidden()
        .overlay(alignment: size.isAccessibilitySize ? .leading : .trailing) { Text(title) }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Studio.accent)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
  }
}

/// A handle on its way. It moves slower the farther the finger is from where it took the handle, so
/// an edge can be placed exactly in a long clip, with the finger out of the way.
struct HandleDrag {
  let touch: CGPoint
  /// Where the handle would be without limits.
  private(set) var value: Double
  private var x: CGFloat

  init(touch: CGPoint, value: Double) {
    self.touch = touch
    self.value = value
    x = touch.x
  }

  /// Only sideways movement counts, each at the speed of its moment. Moving away moves nothing.
  mutating func move(to point: CGPoint, secondsPerPoint: Double) {
    value += Double(point.x - x) * secondsPerPoint * Self.speed(at: abs(point.y - touch.y))
    x = point.x
  }

  static func speed(at distance: CGFloat) -> Double {
    switch distance {
    case ..<44: 1
    case ..<88: 0.5
    case ..<132: 0.25
    default: 0.1
    }
  }
}

/// The waveform of the whole clip. The handles change the selection, and everything else on it only
/// moves the playhead.
private struct TrimTrack: View {
  @Environment(AppState.self) private var app
  let audio: SoundClip
  let peaks: [Float]
  let range: PracticeClipSelection
  let onMove: (_ time: Double, _ isStart: Bool) -> Void
  /// By whether it is the start. A cancelled drag never reports an end, so a new one is known by
  /// its first touch.
  @State private var drags: [Bool: HandleDrag] = [:]

  private static let height: CGFloat = 92
  private static let gripWidth: CGFloat = 13
  private static let touchWidth: CGFloat = 44

  var body: some View {
    GeometryReader { geometry in
      let width = geometry.size.width
      let left = TimelineScale.x(for: range.start, duration: audio.duration, width: width)
      let right = TimelineScale.x(for: range.end, duration: audio.duration, width: width)
      // Too close for two full targets. Start takes the upper half and End the lower one.
      let isNarrow = right - left + Self.gripWidth < Self.touchWidth
      ZStack(alignment: .topLeading) {
        WaveBars(levels: peaks, color: Phone.reference, barWidth: 3, spacing: 2)
          .padding(.vertical, 8)
          .accessibilityHidden(true)
        Rectangle().fill(Studio.accent.opacity(0.13))
          .overlay(Rectangle().strokeBorder(Phone.brand, lineWidth: 2))
          .frame(width: max(0, right - left), height: Self.height)
          .offset(x: left)
          .accessibilityHidden(true)
        SeekLayer(audio: audio)
        handle(isStart: true, x: left - Self.gripWidth / 2, width: width, isHalf: isNarrow)
        handle(isStart: false, x: right + Self.gripWidth / 2, width: width, isHalf: isNarrow)
      }
    }
    .frame(height: Self.height)
    // The handles sit outside the selection, so its edges are exactly where the sound is cut.
    .padding(.horizontal, Self.gripWidth)
  }

  private func handle(isStart: Bool, x: CGFloat, width: CGFloat, isHalf: Bool) -> some View {
    let value = isStart ? range.start : range.end
    let height = isHalf ? Self.height / 2 : Self.height
    return RoundedRectangle(cornerRadius: 5).fill(Phone.brand)
      .overlay { Capsule().fill(.white).frame(width: 3, height: 20) }
      .frame(width: Self.gripWidth, height: height)
      .frame(width: Self.touchWidth, height: height)
      .contentShape(Rectangle())
      .position(x: x, y: isHalf && !isStart ? height * 1.5 : height / 2)
      .gesture(
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
          .onChanged { touch in
            var drag =
              drags[isStart].flatMap { $0.touch == touch.startLocation ? $0 : nil }
              ?? HandleDrag(touch: touch.startLocation, value: value)
            drag.move(to: touch.location, secondsPerPoint: audio.duration / max(width, 1))
            drags[isStart] = drag
            onMove(drag.value, isStart)
          }
          .onEnded { _ in drags[isStart] = nil }
      )
      .accessibilityElement()
      .accessibilityLabel(isStart ? "Selection start" : "Selection end")
      .accessibilityValue(Phone.spoken(value))
      .accessibilityAdjustableAction { direction in
        onMove(value + (direction == .increment ? 0.1 : -0.1), isStart)
      }
  }
}

/// Takes every touch that isn't on a handle, and draws the playhead. On its own, so nothing else is
/// drawn again while the clip plays.
private struct SeekLayer: View {
  @Environment(AppState.self) private var app
  let audio: SoundClip

  private var isCued: Bool { app.player.current?.clip.id == audio.id }

  var body: some View {
    let time = isCued ? app.player.time : 0
    GeometryReader { geometry in
      if isCued {
        Rectangle().fill(Studio.ink).frame(width: 1.5)
          .offset(
            x: TimelineScale.x(for: time, duration: audio.duration, width: geometry.size.width)
              - 0.75)
      }
    }
    .modifier(
      TimeDrag(duration: audio.duration, onChange: seek) {
        switch $0 {
        case .moves: app.player.hold()
        case .ended: app.player.letGo()
        // Nobody let go, so nothing starts by itself.
        case .cancelled: app.player.pause()
        }
      }
    )
    .accessibilityElement()
    .accessibilityLabel("Position in clip")
    .accessibilityValue("\(Phone.spoken(time)) of \(Phone.spoken(audio.duration))")
    .accessibilityAdjustableAction { direction in
      seek(to: time + (direction == .increment ? 0.5 : -0.5))
    }
  }

  /// The selection keeps its end while it plays or is paused. At rest the whole clip is cued.
  private func seek(to time: Double) {
    if isCued { app.player.seek(to: time) } else { app.player.seek(audio, to: time) }
  }
}
