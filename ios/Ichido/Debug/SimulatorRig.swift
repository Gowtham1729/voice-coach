#if DEBUG && targetEnvironment(simulator)
  import AVFoundation
  import Foundation
  import VoiceCoachCore
  import VoiceCoachSession

  /// Stands in for what a simulator doesn't have: a voice, speech recognition and other apps' sound.
  /// `ICHIDO_RIG` names a folder on the Mac with `mic-1.wav`, `mic-2.wav`, … used in turn for each
  /// recording, `app-audio.wav` for iPhone audio, and next to each a `.json` transcript when words
  /// should be recognized. `phrase.json` is for a part cut by hand. `ICHIDO_RIG_WORDS_AFTER` is how
  /// many seconds that takes. Never part of a release build or of the app on a phone.
  @MainActor
  enum SimulatorRig {
    private static let environment = ProcessInfo.processInfo.environment

    static func makeModel() -> AppModel? {
      guard let path = environment["ICHIDO_RIG"], !path.isEmpty else { return nil }
      let folder = URL(fileURLWithPath: path, isDirectory: true)
      let root = environment["VOICECOACH_SUPPORT_DIR"].map { URL(fileURLWithPath: $0) }
      guard let live = try? AppDependencies.live(storageRoot: root) else { return nil }
      let words = RigTranscripts(folder: folder)
      let wait = environment["ICHIDO_RIG_WORDS_AFTER"].flatMap(Double.init) ?? 0
      return AppModel(
        dependencies: AppDependencies(
          recorder: RigMicrophone(folder: folder, words: words),
          systemAudioCapture: RigAppAudio(source: folder.appendingPathComponent("app-audio.wav")),
          captureStatus: live.captureStatus,
          sessionStore: live.sessionStore, sessionChatResponder: live.sessionChatResponder,
          transcribe: { url, _, _ in
            if wait > 0 { try await Task.sleep(for: .seconds(wait)) }
            return try words.outcome(for: url)
          },
          soundComparison: live.soundComparison))
    }

    static var access: MicrophoneAccess {
      switch environment["ICHIDO_RIG_MICROPHONE"] {
      case "denied": MicrophoneAccess(status: { .denied }, request: { false })
      case "system": .system
      case "undetermined": undetermined
      default: MicrophoneAccess(status: { .granted }, request: { true })
      }
    }

    /// Asks nobody and says yes, the way a first Allow does.
    private static var undetermined: MicrophoneAccess {
      final class Answer { var status = MicrophoneAccess.Status.undetermined }
      let answer = Answer()
      return MicrophoneAccess(
        status: { answer.status },
        request: {
          answer.status = .granted
          return true
        })
    }

    /// Opens a practice, a recording and a screen, so every screen can be looked at in every size.
    static func open(_ app: AppState) {
      if environment["ICHIDO_RIG_SCREEN"] == "clip", let folder = environment["ICHIDO_RIG"] {
        app.model.startMimic()
        app.model.prepareMimicReference(
          from: URL(fileURLWithPath: folder).appendingPathComponent("app-audio.wav"))
        return
      }
      guard let id = environment["ICHIDO_RIG_PRACTICE"].flatMap(UUID.init(uuidString:)) else {
        if let route = route(environment["ICHIDO_RIG_SCREEN"], take: nil) { app.path = [route] }
        return
      }
      app.open(id)
      let number = environment["ICHIDO_RIG_TAKE"].flatMap(Int.init)
      let take = app.session.flatMap { session in
        session.takes.last { number == nil || session.number(of: $0.id) == number }
      }
      if let route = route(environment["ICHIDO_RIG_SCREEN"], take: take?.id) {
        app.path.append(route)
      }
      show(environment, in: app)
    }

    /// The voice and view to start on: `ICHIDO_RIG_VOICE=reference`, `ICHIDO_RIG_VIEW=pitch`,
    /// `ICHIDO_RIG_EXPANDED=1`.
    private static func show(_ environment: [String: String], in app: AppState) {
      guard let listening = app.listening else { return }
      if environment["ICHIDO_RIG_VOICE"] == "reference" { listening.listen(to: .reference) }
      if let view = CompareView.allCases.first(where: {
        $0.rawValue.lowercased() == environment["ICHIDO_RIG_VIEW"]
      }), listening.data != nil {
        listening.view = view
      }
      listening.isExpanded = environment["ICHIDO_RIG_EXPANDED"] == "1"
      listening.showsReadings = environment["ICHIDO_RIG_READINGS"] == "1"
    }

    private static func route(_ name: String?, take: UUID?) -> Route? {
      switch name {
      case "details": return take.map(Route.details)
      case "measurements": return take.map(Route.measurements)
      case "reference-player": return .referencePlayer
      case "transcript": return .referenceTranscript
      case "line": return .writeLine
      case "audio-intro": return .deviceAudioIntro
      case "no-audio": return .noDeviceAudio
      case "settings": return .settings
      default: return nil
      }
    }
  }

  /// Transcripts by recording. A take is named after its own id, so the microphone says which file
  /// it came from.
  private final class RigTranscripts: @unchecked Sendable {
    private let folder: URL
    private let lock = NSLock()
    private var source: URL?

    init(folder: URL) { self.folder = folder }

    func use(_ url: URL) { lock.withLock { source = url } }

    func outcome(for url: URL) throws -> TranscriptionOutcome {
      let recorded = lock.withLock { source }
      let words =
        switch url.lastPathComponent {
        case let name where name.hasPrefix("take-"):
          recorded?.deletingPathExtension().appendingPathExtension("json")
        case "reference.wav": folder.appendingPathComponent("phrase.json")
        default: folder.appendingPathComponent("app-audio.json")
        }
      guard let words, let data = try? Data(contentsOf: words) else {
        throw TranscriptionError.launchFailed("No transcript in the rig")
      }
      return TranscriptionOutcome(
        result: try JSONDecoder().decode(TranscriptionResult.self, from: data), engine: .system)
    }
  }

  /// Plays for real and "records" the next file of the folder.
  private final class RigMicrophone: AudioRecording {
    private let speaker = AudioRecorder()
    private let folder: URL
    private let words: RigTranscripts
    private var count = 0
    private var started: Date?
    private var recording: (source: URL, target: URL)?
    private var peaks: [Float] = []

    init(folder: URL, words: RigTranscripts) {
      self.folder = folder
      self.words = words
    }

    func start(url: URL) throws {
      let number = count % max(1, available) + 1
      count += 1
      let source = folder.appendingPathComponent("mic-\(number).wav")
      peaks = try AudioImportService.waveform(from: source).peaks
      words.use(source)
      recording = (source, url)
      started = Date()
    }

    private var available: Int {
      (1...20).prefix {
        FileManager.default.fileExists(
          atPath: folder.appendingPathComponent("mic-\($0).wav").path)
      }.count
    }

    func stop() {
      guard let recording else { return }
      try? FileManager.default.removeItem(at: recording.target)
      try? FileManager.default.copyItem(at: recording.source, to: recording.target)
      self.recording = nil
      started = nil
    }

    var recordedTime: TimeInterval? { started.map { Date().timeIntervalSince($0) } ?? 0 }

    func peakLevel() -> Float {
      guard !peaks.isEmpty, let time = recordedTime else { return -80 }
      let level = peaks[Int(time * 20) % peaks.count]
      return 20 * log10(max(level, 0.0001))
    }

    var onPlaybackFinished: (() -> Void)? {
      get { speaker.onPlaybackFinished }
      set { speaker.onPlaybackFinished = newValue }
    }
    var onRecordingInterrupted: (() -> Void)?
    var onSystemStop: (() -> Void)? {
      get { speaker.onSystemStop }
      set { speaker.onSystemStop = newValue }
    }
    var currentTime: TimeInterval {
      get { speaker.currentTime }
      set { speaker.currentTime = newValue }
    }
    var playbackVolume: Float {
      get { speaker.playbackVolume }
      set { speaker.playbackVolume = newValue }
    }
    var playbackRate: Float {
      get { speaker.playbackRate }
      set { speaker.playbackRate = newValue }
    }
    func play(url: URL, from time: TimeInterval) throws { try speaker.play(url: url, from: time) }
    func play(
      url: URL, from start: TimeInterval, to end: TimeInterval, after silence: TimeInterval
    ) throws {
      try speaker.play(url: url, from: start, to: end, after: silence)
    }
    func pausePlayback() { speaker.pausePlayback() }
    func stopPlayback() { speaker.stopPlayback() }
    func seek(to time: TimeInterval) { speaker.seek(to: time) }
    func releaseSession() { speaker.releaseSession() }
  }

  /// Another app's sound: two quiet seconds, then the file.
  private final class RigAppAudio: SystemAudioCapturing {
    var onCaptureInterrupted: (() -> Void)?
    private let source: URL
    private var target: URL?
    private var started: Date?

    init(source: URL) { self.source = source }

    var capturedDuration: TimeInterval? {
      guard FileManager.default.fileExists(atPath: source.path) else { return 0 }
      return started.map { max(0, Date().timeIntervalSince($0) - 2) }
    }
    /// Like an app that blocks its sound, when the folder has no `app-audio.wav`.
    var heardAudio: Bool {
      (capturedDuration ?? 0) > 0 && FileManager.default.fileExists(atPath: source.path)
    }

    func peakLevel() -> Float {
      guard let time = capturedDuration, time > 0 else { return -80 }
      return Float(-8 - 24 * abs(sin(time * 5)))
    }

    @MainActor
    func requestStart(
      url: URL, completion: @escaping @MainActor @Sendable (Result<Void, Error>) -> Void
    ) {
      // Apple's prompt, left open.
      if ProcessInfo.processInfo.environment["ICHIDO_RIG_APP_AUDIO"] == "waiting" { return }
      target = url
      started = Date()
      completion(.success(()))
    }

    func stop() {
      if let target, heardAudio { try? FileManager.default.copyItem(at: source, to: target) }
      target = nil
      started = nil
    }
  }
#endif
