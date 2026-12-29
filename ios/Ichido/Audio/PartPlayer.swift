import AVFoundation

/// Plays one part of a file. The part is handed over with its exact number of samples, so nothing
/// after it is heard even when the app is too busy to stop it.
@MainActor
final class PartPlayer: NSObject {
  var onFinished: (() -> Void)?
  /// Playing ended because the output it used is gone.
  var onOutputLost: (() -> Void)?
  private(set) var isPlaying = false
  /// Stopped from any thread. Xcode 26 needs the marking, and Xcode 27 calls it unnecessary.
  private nonisolated(unsafe) let engine: AVAudioEngine
  private let node = AVAudioPlayerNode()
  private let file: AVAudioFile
  private let end: Double
  private var position: Double
  /// Silence before the part. A lost output or Stop during it cancels the part too.
  private var silence: Double
  /// Tells the end of what plays now from the end of something that was stopped.
  private var run = 0

  init(
    url: URL, from start: Double, to end: Double, after silence: Double = 0,
    engine: AVAudioEngine = AVAudioEngine()
  ) throws {
    file = try AVAudioFile(forReading: url)
    self.engine = engine
    self.end = min(end, Double(file.length) / file.processingFormat.sampleRate)
    position = start
    self.silence = silence
    super.init()
    engine.attach(node)
    engine.connect(node, to: engine.mainMixerNode, format: file.processingFormat)
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(outputChanged), name: .AVAudioEngineConfigurationChange,
      object: engine)
    center.addObserver(
      self, selector: #selector(outputChanged), name: AVAudioSession.routeChangeNotification,
      object: nil)
  }

  var currentTime: Double {
    // Asking about a time from before the first sound raises an exception.
    guard isPlaying, let now = node.lastRenderTime, now.isSampleTimeValid || now.isHostTimeValid,
      let played = node.playerTime(forNodeTime: now), played.isSampleTimeValid
    else { return position }
    return min(end, position + max(0, Double(played.sampleTime) / played.sampleRate - silence))
  }

  func play() throws {
    let rate = file.processingFormat.sampleRate
    let first = AVAudioFramePosition((position * rate).rounded())
    let last = AVAudioFramePosition((end * rate).rounded())
    guard first >= 0, last > first else { throw RecorderError.couldNotPlay }
    run += 1
    let run = run
    if silence > 0 {
      guard let quiet = Self.quiet(silence, format: file.processingFormat) else {
        throw RecorderError.couldNotPlay
      }
      node.scheduleBuffer(quiet)
    }
    node.scheduleSegment(
      file, startingFrame: first, frameCount: AVAudioFrameCount(last - first), at: nil,
      completionCallbackType: .dataPlayedBack
    ) { [weak self] _ in
      Task { @MainActor in self?.ended(run) }
    }
    if !engine.isRunning { try engine.start() }
    node.play()
    isPlaying = true
  }

  func stop() {
    position = currentTime
    silence = 0
    isPlaying = false
    run += 1
    node.stop()
    engine.stop()
  }

  func seek(to time: Double) throws {
    let wasPlaying = isPlaying
    stop()
    position = time
    if wasPlaying { try play() }
  }

  private static func quiet(_ seconds: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
    let count = AVAudioFrameCount((seconds * format.sampleRate).rounded())
    guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count) else { return nil }
    buffer.frameLength = count
    for part in UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList) {
      if let data = part.mData { memset(data, 0, Int(part.mDataByteSize)) }
    }
    return buffer
  }

  private func ended(_ run: Int) {
    guard run == self.run else { return }
    stop()
    onFinished?()
  }

  /// Unplugged headphones must not send a private recording to the speaker. The main thread may be
  /// busy, so the sound stops right here, and it never goes on by itself on another output.
  @objc private nonisolated func outputChanged(_ notification: Notification) {
    if notification.name == AVAudioSession.routeChangeNotification {
      guard
        notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
          == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
      else { return }
      engine.stop()
    }
    Task { @MainActor [weak self] in
      guard let self, isPlaying else { return }
      stop()
      onOutputLost?()
    }
  }
}
