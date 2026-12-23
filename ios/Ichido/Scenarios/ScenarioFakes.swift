#if ICHIDO_SCENARIOS
  import AVFoundation
  import Foundation
  import VoiceCoachCore
  import VoiceCoachSession

  /// Generates small deterministic speech-like PCM WAV files in code. Never touches real audio.
  enum ScenarioAudioGenerator {
    static let sampleRate: Double = 16_000

    static func samples(
      duration: Double,
      baseFrequency: Double = 162,
      shortPauses: Bool = false
    ) -> [Float] {
      let count = max(1, Int(sampleRate * duration))
      return (0..<count).map { index -> Float in
        let time = Double(index) / sampleRate
        // Keep brief edges below speech and strong voiced syllables inside so AudioAnalyzer
        // extracts clear pitch, HNR, loudness contours, and passes RecordingValidation.
        if time < 0.08 || time > duration - 0.08 {
          return 0.0001
        }
        let cycle = shortPauses ? 0.95 : 2.2
        let pauseStart = shortPauses ? 0.72 : 1.85
        let phrase = time.truncatingRemainder(dividingBy: cycle)
        let amplitude = phrase > pauseStart ? 0.0004 : (0.24 + 0.08 * sin(time * 3.1))
        let pitchDrift = baseFrequency + 18 * sin(time * 2.1) + 7 * cos(time * 4.3)
        let phase = 2 * Double.pi * pitchDrift * time
        return Float(amplitude * (sin(phase) + 0.28 * sin(2 * phase) + 0.12 * sin(3 * phase)))
      }
    }

    static func writeWAV(
      to url: URL,
      duration: Double,
      baseFrequency: Double = 162,
      shortPauses: Bool = false
    ) throws {
      let data = samples(duration: duration, baseFrequency: baseFrequency, shortPauses: shortPauses)
      try writeWAV(samples: data, to: url)
    }

    static func writeWAV(samples: [Float], to url: URL) throws {
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      if FileManager.default.fileExists(atPath: url.path) {
        try FileManager.default.removeItem(at: url)
      }
      guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
        let buffer = AVAudioPCMBuffer(
          pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
        let channel = buffer.floatChannelData?[0]
      else {
        throw CocoaError(.fileWriteUnknown)
      }
      buffer.frameLength = AVAudioFrameCount(samples.count)
      for i in 0..<samples.count {
        channel[i] = samples[i]
      }
      let file = try AVAudioFile(forWriting: url, settings: format.settings)
      try file.write(from: buffer)
    }
  }

  /// Fake `AudioRecording` for scenarios: delegates playback to the real `AudioRecorder` (so real
  /// playback and real missing-audio errors work), while recording writes synthetic WAV audio and
  /// optionally simulates a phone-call interruption via `onRecordingInterrupted`.
  @MainActor
  final class ScenarioAudioRecorder: AudioRecording {
    private let player = AudioRecorder()
    private let recordingDuration: Double
    private let interruptAfter: TimeInterval?
    private var activeURL: URL?
    private var startedAt: Date?
    private var interruptionTask: Task<Void, Never>?

    var onPlaybackFinished: (() -> Void)? {
      get { player.onPlaybackFinished }
      set { player.onPlaybackFinished = newValue }
    }
    var onRecordingInterrupted: (() -> Void)?
    var currentTime: TimeInterval {
      get { player.currentTime }
      set { player.currentTime = newValue }
    }
    var playbackVolume: Float {
      get { player.playbackVolume }
      set { player.playbackVolume = newValue }
    }

    init(recordingDuration: Double = 1.6, interruptAfter: TimeInterval? = nil) {
      self.recordingDuration = recordingDuration
      self.interruptAfter = interruptAfter
    }

    func start(url: URL, alongPlayback: Bool) throws {
      interruptionTask?.cancel()
      activeURL = url
      startedAt = Date()
      if let interruptAfter {
        interruptionTask = Task { @MainActor [weak self] in
          try? await Task.sleep(for: .seconds(interruptAfter))
          guard let self, !Task.isCancelled, self.activeURL != nil else { return }
          self.finishWritingSyntheticAudio()
          self.onRecordingInterrupted?()
        }
      }
    }

    func stop() {
      interruptionTask?.cancel()
      interruptionTask = nil
      finishWritingSyntheticAudio()
    }

    private func finishWritingSyntheticAudio() {
      guard let url = activeURL else { return }
      activeURL = nil
      startedAt = nil
      try? ScenarioAudioGenerator.writeWAV(to: url, duration: recordingDuration)
    }

    func peakLevel() -> Float {
      guard let startedAt else { return -80 }
      let elapsed = Date().timeIntervalSince(startedAt)
      return Float(-16 + 10 * sin(elapsed * 7.5))
    }

    func play(url: URL, from time: TimeInterval) throws {
      try player.play(url: url, from: time)
    }

    func pausePlayback() { player.pausePlayback() }
    func stopPlayback() { player.stopPlayback() }
    func seek(to time: TimeInterval) { player.seek(to: time) }
  }

  /// Wraps a real isolated `SessionStore` and fails every `save` call with a disk-full error so
  /// `AppModel`'s real rollback, alert, and retry UI run unchanged.
  final class FailingSaveSessionStore: SessionStoring {
    private let wrapped: SessionStore
    let saveError: Error

    init(
      wrapped: SessionStore,
      saveError: Error = CocoaError(.fileWriteOutOfSpace)
    ) {
      self.wrapped = wrapped
      self.saveError = saveError
    }

    var rootURL: URL { wrapped.rootURL }
    var lastLoadSkippedTakeCount: Int { wrapped.lastLoadSkippedTakeCount }

    func load() throws -> [CoachingSession] { try wrapped.load() }

    func save(_ sessions: [CoachingSession], analysisTakeIDs: Set<UUID>?) throws {
      throw saveError
    }

    func recordingURL(sessionID: UUID, takeID: UUID) throws -> URL {
      try wrapped.recordingURL(sessionID: sessionID, takeID: takeID)
    }

    func importedAudioURL(sessionID: UUID, takeID: UUID, fileExtension: String) throws -> URL {
      try wrapped.importedAudioURL(
        sessionID: sessionID, takeID: takeID, fileExtension: fileExtension)
    }

    func referenceURL(sessionID: UUID) throws -> URL {
      try wrapped.referenceURL(sessionID: sessionID)
    }

    func analysisURL(sessionID: UUID, takeID: UUID) -> URL {
      wrapped.analysisURL(sessionID: sessionID, takeID: takeID)
    }

    func takeDirectory(sessionID: UUID) throws -> URL {
      try wrapped.takeDirectory(sessionID: sessionID)
    }

    func deleteSessionData(sessionID: UUID) throws {
      try wrapped.deleteSessionData(sessionID: sessionID)
    }

    func deleteTakeAnalysis(sessionID: UUID, takeID: UUID) throws {
      try wrapped.deleteTakeAnalysis(sessionID: sessionID, takeID: takeID)
    }

    func removeOrphanedSessionDirectories(knownSessionIDs: Set<UUID>) throws -> Int {
      try wrapped.removeOrphanedSessionDirectories(knownSessionIDs: knownSessionIDs)
    }
  }
#endif
