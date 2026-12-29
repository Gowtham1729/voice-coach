import Foundation
import Observation
import VoiceCoachCore
import VoiceCoachSession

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

  /// One word and nothing of the words around it.
  static func word(
    _ range: ClosedRange<Double>, in clip: SoundClip, of recording: PracticeSession
  ) -> SoundItem {
    let excerpt = WordExcerpt.range(
      of: range, words: recording.transcription?.words ?? [], result: recording.result)
    return SoundItem(clip: clip, range: excerpt)
  }

  /// A longer part with a little room around it, so its first and last sounds are heard.
  static func part(_ range: ClosedRange<Double>, in clip: SoundClip) -> SoundItem {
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
  /// Keeps two voices apart when they play in turn.
  nonisolated static let gap = 0.2

  /// What is playing or paused. Nil at rest.
  private(set) var items: [SoundItem] = []
  private(set) var index = 0
  private(set) var isPlaying = false
  private(set) var time: Double = 0
  /// Which button started this. Lets that button show Stop.
  private(set) var label: String?
  /// The full clip a preview interrupted, at its own time.
  private var interrupted: (clip: SoundClip, time: Double)?
  var playbackError: String?
  var referenceRate: Float = 1 {
    didSet { if usesReferenceRate { output.playbackRate = referenceRate } }
  }

  /// Leaves a full clip open at its end, ready to replay, instead of closing it.
  @ObservationIgnored var restsAtEnd = false
  /// True while a recording is being prepared, so the audio session stays open for it.
  @ObservationIgnored var keepsSession = false
  @ObservationIgnored private let output: any AudioRecording
  @ObservationIgnored private var isHeld = false
  @ObservationIgnored private var timer: Timer?
  @ObservationIgnored private var release: Task<Void, Never>?

  init(output: any AudioRecording) {
    self.output = output
    output.onPlaybackFinished = { [weak self] in self?.itemEnded() }
  }

  var current: SoundItem? { items.indices.contains(index) ? items[index] : nil }
  var next: SoundItem? { items.indices.contains(index + 1) ? items[index + 1] : nil }

  /// The row of this clip is the one playing or paused, and not only a part of it.
  func isActive(_ clip: SoundClip) -> Bool {
    guard let current else { return false }
    return current.clip.id == clip.id && current.range == nil
  }

  func isPlaying(_ clip: SoundClip) -> Bool { isPlaying && isActive(clip) }
  func isPlaying(label: String) -> Bool { isPlaying && self.label == label }
  func time(in clip: SoundClip) -> Double { isActive(clip) ? time : 0 }

  /// The full clip that is open, also while a preview plays over it.
  var openClip: SoundClip? {
    if let interrupted { return interrupted.clip }
    return current?.range == nil && label == nil ? current?.clip : nil
  }

  /// Where a full clip is, which a preview never changes. Nil when it isn't open.
  func position(in clip: SoundClip) -> Double? {
    guard openClip?.id == clip.id else { return nil }
    return interrupted?.time ?? time
  }

  var isPreviewing: Bool { isPlaying && label != nil }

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

  /// Plays each item once, in order.
  func play(_ items: [SoundItem], label: String) {
    start(items, label: label)
  }

  /// Plays a word, or the same word in two clips, or stops it. The full clip that was open waits
  /// where it was and never starts again by itself.
  func preview(_ items: [SoundItem], label: String) {
    guard !isPlaying(label: label) else { return endPreview() }
    pause()
    let place = openClip.flatMap { clip in position(in: clip).map { (clip, $0) } }
    start(items, label: label, over: place)
  }

  /// Silences a preview and everything queued behind it.
  func endPreview() {
    guard label != nil else { return }
    close()
  }

  /// Play, pause or resume one labeled part. A part with another range starts at its beginning.
  func toggle(part: SoundItem, label: String) {
    if self.label == label, current == part {
      if isPlaying { pause() } else { resume() }
    } else {
      start([part], label: label)
    }
  }

  func pause() {
    guard isPlaying else { return }
    output.pausePlayback()
    if !isHeld { time = output.currentTime }
    isPlaying = false
    isHeld = false
    stopTimer()
    releaseSoon()
  }

  func resume() {
    guard let current, !isPlaying else { return }
    begin(current, at: time >= current.end - Self.endTolerance ? current.start : time)
  }

  func stop() {
    guard !items.isEmpty else { return }
    finish()
  }

  /// Moves inside the active clip and keeps what comes next. On another clip it stops everything
  /// and waits there silently.
  func seek(_ clip: SoundClip, to target: Double) {
    if !isActive(clip) {
      stop()
      items = [SoundItem(clip: clip)]
      index = 0
    }
    seek(to: target)
  }

  /// Moves inside what is playing or paused. A part of a clip keeps its start and its end.
  func seek(to target: Double) {
    guard let current else { return }
    time = max(current.start, min(target, current.end - 0.02))
    if isPlaying { output.seek(to: time) }
  }

  /// Silences what plays while a finger moves the playhead, so it can't end in the middle of that.
  func hold() {
    guard isPlaying, !isHeld else { return }
    isHeld = true
    output.pausePlayback()
    stopTimer()
  }

  /// Plays on from where the finger let go. At the end there is nothing left to play.
  func letGo() {
    guard isHeld, let current else { return }
    isHeld = false
    if time >= current.end - Self.endTolerance { finish() } else { begin(current, at: time) }
  }

  /// Moves to the same word in the other recording. It keeps playing or stays paused, and a
  /// running pair ends.
  func switchTo(_ clip: SoundClip, at target: Double) {
    let wasPlaying = isPlaying
    stop()
    seek(clip, to: target)
    // Nothing is left to play here, so it waits for Replay instead of starting over.
    if clip.isAtEnd(target) {
      time = clip.duration
    } else if wasPlaying {
      resume()
    }
  }

  // MARK: - Sequence

  private func start(
    _ items: [SoundItem], label: String? = nil, over place: (SoundClip, Double)? = nil
  ) {
    stop()
    guard let first = items.first else { return }
    interrupted = place
    self.items = items
    self.label = label
    index = 0
    begin(first, at: first.start)
  }

  private func begin(_ item: SoundItem, at start: Double, after silence: Double = 0) {
    release?.cancel()
    output.playbackVolume = 1
    output.playbackRate = usesReferenceRate ? referenceRate : 1
    do {
      if let end = item.range?.upperBound {
        try output.play(url: item.clip.url, from: start, to: end, after: silence)
      } else {
        try output.play(url: item.clip.url, from: start)
      }
      time = start
      isPlaying = true
      startTimer()
    } catch {
      playbackError = "\(item.clip.name) couldn’t be played. The audio may be unavailable."
      close()
    }
  }

  private func itemEnded() {
    guard isPlaying else { return }
    if let next {
      index += 1
      begin(next, at: next.start, after: Self.gap)
    } else {
      close(at: restsAtEnd ? openClip : nil)
    }
  }

  /// Ends what plays. A clip that a preview interrupted is open again, paused where it was.
  private func close(at ended: SoundClip? = nil) {
    let place = interrupted ?? ended.map { ($0, $0.duration) }
    finish()
    guard let place else { return }
    items = [SoundItem(clip: place.clip)]
    time = place.time
  }

  private func finish() {
    output.stopPlayback()
    stopTimer()
    isPlaying = false
    isHeld = false
    interrupted = nil
    items = []
    index = 0
    time = 0
    label = nil
    releaseSoon()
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
    // The end of a file and the end of a part both arrive as a callback.
    if now > 0 { time = min(now, current.end) }
  }
}
