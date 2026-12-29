import AVFoundation
import Foundation

@MainActor
protocol AudioRecording: AnyObject {
  var onPlaybackFinished: (() -> Void)? { get set }
  var onRecordingInterrupted: (() -> Void)? { get set }
  var currentTime: TimeInterval { get set }
  var playbackVolume: Float { get set }

  func start(url: URL) throws
  func stop()
  func peakLevel() -> Float
  func play(url: URL, from time: TimeInterval) throws
  /// Plays one part of a file after a moment of silence, and finishes at its end.
  func play(url: URL, from start: TimeInterval, to end: TimeInterval, after silence: TimeInterval)
    throws
  func pausePlayback()
  func stopPlayback()
  func seek(to time: TimeInterval)

  /// Speed of the current playback. 1 is the original speed.
  var playbackRate: Float { get set }
  /// Audio captured so far. Zero until the microphone delivers sound, nil when unknown.
  var recordedTime: TimeInterval? { get }
  /// A call, Siri or an unplugged device took the audio away. Replaces the two callbacks above.
  var onSystemStop: (() -> Void)? { get set }
  /// Lets other apps' sound continue once nothing plays or records.
  func releaseSession()
}

extension AudioRecording {
  var playbackRate: Float {
    get { 1 }
    set {}
  }
  var recordedTime: TimeInterval? { nil }
  var onSystemStop: (() -> Void)? {
    get { nil }
    set {}
  }
  func releaseSession() {}
  func play(url: URL, from start: TimeInterval, to end: TimeInterval, after silence: TimeInterval)
    throws
  {
    try play(url: url, from: start)
  }

  func play(url: URL) throws {
    try play(url: url, from: 0)
  }
}

@MainActor
final class AudioRecorder: NSObject, AudioRecording, AVAudioRecorderDelegate, AVAudioPlayerDelegate
{
  private var recorder: AVAudioRecorder?
  private var player: AVAudioPlayer?
  #if os(iOS)
    /// Plays instead of `player` when only a part of a file is wanted.
    private var part: PartPlayer?
  #endif
  var onPlaybackFinished: (() -> Void)?
  var onRecordingInterrupted: (() -> Void)?
  var onPlaybackInterrupted: (() -> Void)?
  var onSystemStop: (() -> Void)?
  var playbackRate: Float = 1 {
    didSet { player?.rate = playbackRate }
  }
  var recordedTime: TimeInterval? { recorder?.currentTime ?? 0 }

  var currentTime: TimeInterval {
    get {
      #if os(iOS)
        if let part { return part.currentTime }
      #endif
      return player?.currentTime ?? 0
    }
    set { player?.currentTime = newValue }
  }
  var playbackVolume: Float = 1 {
    didSet { player?.volume = playbackVolume }
  }

  #if os(iOS)
    override init() {
      super.init()
      let center = NotificationCenter.default
      center.addObserver(
        self, selector: #selector(audioInterrupted), name: AVAudioSession.interruptionNotification,
        object: nil)
      center.addObserver(
        self, selector: #selector(audioRouteChanged), name: AVAudioSession.routeChangeNotification,
        object: nil)
    }

    /// A phone call or Siri takes the audio away: keep what was recorded and stop playback.
    @objc private nonisolated func audioInterrupted(_ notification: Notification) {
      guard
        notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
          == AVAudioSession.InterruptionType.began.rawValue
      else { return }
      Task { @MainActor [weak self] in self?.stopForSystem() }
    }

    /// Unplugged headphones must not send a private recording to the speaker.
    @objc private nonisolated func audioRouteChanged(_ notification: Notification) {
      guard
        notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
          == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
      else { return }
      Task { @MainActor [weak self] in self?.stopForSystem() }
    }

    private func stopForSystem() {
      let wasRecording = recorder != nil
      recorder?.stop()
      recorder = nil
      if let onSystemStop {
        onSystemStop()
      } else if wasRecording {
        onRecordingInterrupted?()
      } else if player != nil || part != nil {
        onPlaybackInterrupted?()
      }
    }

    func releaseSession() {
      guard recorder == nil, player?.isPlaying != true, part?.isPlaying != true else { return }
      try? AVAudioSession.sharedInstance().setActive(
        false, options: .notifyOthersOnDeactivation)
    }

    func play(
      url: URL, from start: TimeInterval, to end: TimeInterval, after silence: TimeInterval
    ) throws {
      try activateSession(recording: false)
      stopPlayback()
      let part = try PartPlayer(url: url, from: start, to: end, after: silence)
      part.onFinished = { [weak self] in self?.onPlaybackFinished?() }
      part.onOutputLost = { [weak self] in self?.stopForSystem() }
      try part.play()
      self.part = part
    }

    /// Recording uses the iPhone's own microphone, so AirPods keep full-quality playback.
    private func activateSession(recording: Bool) throws {
      let session = AVAudioSession.sharedInstance()
      if recording {
        try session.setCategory(
          .playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        // iOS mutes haptics while the microphone is on, and one marks the start of a take.
        try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
      } else if recorder == nil {
        try session.setCategory(.playback, mode: .spokenAudio)
      }
      try session.setActive(true)
    }
  #endif

  func start(url: URL) throws {
    #if os(iOS)
      try activateSession(recording: true)
    #endif
    let settings: [String: Any] = [
      AVFormatIDKey: Int(kAudioFormatLinearPCM),
      AVSampleRateKey: 48_000.0,
      AVNumberOfChannelsKey: 1,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
      AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
    ]
    let recorder = try AVAudioRecorder(url: url, settings: settings)
    recorder.delegate = self
    recorder.isMeteringEnabled = true
    guard recorder.prepareToRecord(), recorder.record() else {
      throw RecorderError.couldNotStart
    }
    self.recorder = recorder
  }

  func stop() {
    recorder?.stop()
    recorder = nil
  }

  func peakLevel() -> Float {
    guard let recorder, recorder.isRecording else { return -80 }
    recorder.updateMeters()
    return recorder.peakPower(forChannel: 0)
  }

  func play(url: URL, from time: TimeInterval = 0) throws {
    #if os(iOS)
      try activateSession(recording: false)
      part?.stop()
      part = nil
    #endif
    if player == nil || player?.url != url {
      player = try AVAudioPlayer(contentsOf: url)
      player?.delegate = self
      #if os(iOS)
        player?.enableRate = true
      #endif
      player?.prepareToPlay()
    }
    guard let player else { throw RecorderError.couldNotPlay }
    player.volume = playbackVolume
    #if os(iOS)
      player.rate = playbackRate
    #endif
    // Always position the player: a paused player for the same file is reused, and
    // would otherwise resume mid-clip when asked to play from the start.
    player.currentTime = max(0, min(time, player.duration > 0 ? player.duration : time))
    guard player.play() else { throw RecorderError.couldNotPlay }
  }

  func pausePlayback() {
    #if os(iOS)
      part?.stop()
    #endif
    player?.pause()
  }

  func stopPlayback() {
    #if os(iOS)
      part?.stop()
      part = nil
    #endif
    player?.stop()
    player = nil
  }

  func seek(to time: TimeInterval) {
    #if os(iOS)
      if let part {
        do { try part.seek(to: time) } catch { onPlaybackFinished?() }
        return
      }
    #endif
    guard let player else { return }
    let target = max(0, min(time, player.duration))
    player.currentTime = target
  }

  nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    playbackEnded(for: ObjectIdentifier(player))
  }

  nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
    playbackEnded(for: ObjectIdentifier(player))
  }

  /// Ignores a finish callback from a player that has since been replaced, so a clip
  /// ending late cannot stop the one that started after it.
  private nonisolated func playbackEnded(for finished: ObjectIdentifier) {
    Task { @MainActor [weak self] in
      guard let self, let player = self.player, ObjectIdentifier(player) == finished else {
        return
      }
      self.onPlaybackFinished?()
    }
  }

  nonisolated func audioRecorderDidFinishRecording(
    _ recorder: AVAudioRecorder, successfully flag: Bool
  ) {
    Task { @MainActor [weak self] in
      guard let self, self.recorder === recorder else { return }
      self.recorder = nil
      self.onRecordingInterrupted?()
    }
  }

  nonisolated func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
    Task { @MainActor [weak self] in
      guard let self, self.recorder === recorder else { return }
      self.recorder = nil
      self.onRecordingInterrupted?()
    }
  }
}

enum RecorderError: LocalizedError {
  case couldNotStart
  case microphoneDenied
  case couldNotPlay

  var errorDescription: String? {
    switch self {
    case .couldNotStart:
      #if os(iOS)
        "The microphone may be in use, for example by a call. Try again."
      #else
        "Check that a microphone is connected, then try again."
      #endif
    case .couldNotPlay: "Try playing again, or record a new take."
    case .microphoneDenied:
      #if os(iOS)
        "Turn on Microphone for Ichido in Settings → Apps → Ichido."
      #else
        "Turn on Ichido in System Settings → Privacy & Security → Microphone."
      #endif
    }
  }
}
