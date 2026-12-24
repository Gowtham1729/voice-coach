import Foundation
import Observation

/// One recording a person can hear: the reference, a take, a source clip or an unsaved draft.
struct SoundClip: Equatable, Hashable {
  let id: UUID
  let url: URL
  /// "Reference" or "Recording 3", as shown and spoken.
  let name: String
  let duration: Double
  var isReference = false
  var isAvailable: Bool { FileManager.default.isReadableFile(atPath: url.path) }

  func isAtEnd(_ position: Double) -> Bool {
    position > 0 && position >= duration - SoundPlayer.endTolerance
  }
}

/// A whole clip or one labeled part of it.
struct SoundItem: Equatable {
  let clip: SoundClip
  var range: ClosedRange<Double>?

  var start: Double { range?.lowerBound ?? 0 }
  var end: Double { range?.upperBound ?? clip.duration }

  /// A word with a little room around it, so its first and last sounds are heard.
  static func word(_ range: ClosedRange<Double>, in clip: SoundClip) -> SoundItem {
    let start = max(0, range.lowerBound - 0.15)
    let end = min(clip.duration, range.upperBound + 0.15)
    return SoundItem(clip: clip, range: start...max(start, end))
  }
}

/// The only thing in the iPhone app that plays sound. Playing a sound never changes which take is
/// selected or how the next recording starts.
@MainActor
@Observable
final class SoundPlayer {
  nonisolated static let endTolerance = 0.03
  /// The reference under a Speak Along recording.
  static let alongLabel = "along"

  /// What is playing or paused. Nil at rest.
  private(set) var items: [SoundItem] = []
  private(set) var index = 0
  private(set) var isPlaying = false
  private(set) var time: Double = 0
  /// Which button started this. Lets that button show Stop.
  private(set) var label: String?
  private(set) var failed = false
  var playbackError: String?
  var referenceRate: Float = 1 {
    didSet { if usesReferenceRate { output.playbackRate = referenceRate } }
  }

  /// True while a recording is being prepared, so the audio session stays open for it.
  @ObservationIgnored var keepsSession = false
  @ObservationIgnored private let output: any AudioRecording
  @ObservationIgnored private var timer: Timer?
  @ObservationIgnored private var onEnd: ((Bool) -> Void)?
  @ObservationIgnored private var release: Task<Void, Never>?

  init(output: any AudioRecording) {
    self.output = output
    output.onPlaybackFinished = { [weak self] in self?.itemEnded() }
  }

  var current: SoundItem? { items.indices.contains(index) ? items[index] : nil }
  var next: SoundItem? { items.indices.contains(index + 1) ? items[index + 1] : nil }
  var isSequence: Bool { items.count > 1 }

  /// The row of this clip is the one playing or paused, and not only a part of it.
  func isActive(_ clip: SoundClip) -> Bool {
    guard let current else { return false }
    return current.clip.id == clip.id && current.range == nil
  }

  func isPlaying(_ clip: SoundClip) -> Bool { isPlaying && isActive(clip) }
  func isPlaying(label: String) -> Bool { isPlaying && self.label == label }
  func time(in clip: SoundClip) -> Double { isActive(clip) ? time : 0 }

  private var usesReferenceRate: Bool {
    guard items.count == 1, let current else { return false }
    return current.clip.isReference && current.range == nil && label == nil
  }

  // MARK: - Listening

  /// Play, pause or resume one row. Another row always starts at zero.
  func toggle(_ clip: SoundClip) {
    if isActive(clip) {
      if isPlaying { pause() } else { resume() }
    } else {
      start([SoundItem(clip: clip)])
    }
  }

  /// Plays each item once, in order. `onEnd` gets false when something stopped it early.
  func play(_ items: [SoundItem], label: String, onEnd: ((Bool) -> Void)? = nil) {
    start(items, label: label, onEnd: onEnd)
  }

  /// A button for a labeled part or pair: starts it, or stops it while it plays.
  func toggle(_ items: [SoundItem], label: String) {
    if isPlaying(label: label) { stop() } else { start(items, label: label) }
  }

  func pause() {
    guard isPlaying else { return }
    output.pausePlayback()
    time = output.currentTime
    isPlaying = false
    stopTimer()
    releaseSoon()
  }

  func resume() {
    guard let current, !isPlaying else { return }
    begin(current, at: time >= current.end - Self.endTolerance ? current.start : time)
  }

  func stop() {
    guard !items.isEmpty else { return }
    finish(completed: false)
  }

  /// Scrubbing or selecting another voice must keep the rest of a full playback queue.
  /// A paused player stays paused. No selected word limits the end of a clip.
  func cue(_ clips: [SoundClip], at position: Double, playing: Bool) {
    guard let first = clips.first else { return }
    stop()
    failed = false
    items = clips.map { SoundItem(clip: $0) }
    index = 0
    time = min(max(position, 0), max(first.duration - 0.02, 0))
    if playing { resume() }
  }

  /// Moves inside the active clip and keeps what comes next. On another clip it stops everything
  /// and waits there silently.
  func seek(_ clip: SoundClip, to target: Double) {
    let target = min(max(0, target), max(0, clip.duration - 0.02))
    if isActive(clip) {
      time = target
      if isPlaying { output.seek(to: target) }
    } else {
      stop()
      items = [SoundItem(clip: clip)]
      index = 0
      time = target
    }
  }

  /// Opens a clip at rest, or leaves it alone when it is already the active one.
  func open(_ clip: SoundClip) {
    if !isActive(clip) { seek(clip, to: 0) }
  }

  /// Moves to the same word in the other recording. It keeps playing or stays paused, and a
  /// running pair ends.
  func switchTo(_ clip: SoundClip, at target: Double) {
    let wasPlaying = isPlaying
    stop()
    seek(clip, to: target)
    if wasPlaying { resume() }
  }

  // MARK: - Sequence

  private func start(
    _ items: [SoundItem], label: String? = nil, onEnd: ((Bool) -> Void)? = nil
  ) {
    stop()
    failed = false
    guard let first = items.first else { return }
    self.items = items
    self.label = label
    self.onEnd = onEnd
    index = 0
    begin(first, at: first.start)
  }

  private func begin(_ item: SoundItem, at start: Double) {
    release?.cancel()
    // Quieter while the microphone is open, so less of it reaches the take.
    output.playbackVolume = label == Self.alongLabel ? 0.75 : 1
    output.playbackRate = usesReferenceRate ? referenceRate : 1
    do {
      try output.play(url: item.clip.url, from: start)
      time = start
      isPlaying = true
      startTimer()
    } catch {
      if !keepsSession {
        playbackError = "\(item.clip.name) couldn’t be played. The audio may be unavailable."
      }
      failed = true
      finish(completed: false)
    }
  }

  private func itemEnded() {
    guard isPlaying else { return }
    if let next {
      index += 1
      begin(next, at: next.start)
    } else {
      finish(completed: true)
    }
  }

  private func finish(completed: Bool) {
    output.stopPlayback()
    stopTimer()
    isPlaying = false
    items = []
    index = 0
    time = 0
    label = nil
    releaseSoon()
    let onEnd = onEnd
    self.onEnd = nil
    onEnd?(completed)
  }

  /// Waits a moment, so the audio session isn't dropped between two sounds.
  func releaseSoon() {
    release?.cancel()
    release = Task { [weak self] in
      try? await Task.sleep(for: .seconds(1))
      guard let self, !Task.isCancelled, !isPlaying, !keepsSession else { return }
      output.releaseSession()
    }
  }

  private func startTimer() {
    stopTimer()
    let timer = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tick() }
    }
    self.timer = timer
    RunLoop.main.add(timer, forMode: .common)
  }

  private func stopTimer() {
    timer?.invalidate()
    timer = nil
  }

  func tick() {
    guard isPlaying, let current else { return }
    let now = output.currentTime
    // The file's own end arrives as a callback. A part of a clip ends here.
    if current.range != nil, now >= current.end {
      output.stopPlayback()
      itemEnded()
    } else if now > 0 {
      time = min(now, current.clip.duration)
    }
  }
}
