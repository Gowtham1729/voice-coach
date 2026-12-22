import Foundation

public struct PracticeSession: Codable, Sendable, Identifiable, Equatable {
  public let id: UUID
  public let createdAt: Date
  public let audioURL: URL
  /// `nil` is retained for recordings saved by earlier app versions.
  public let source: TakeSource?
  public let result: AnalysisResult
  public let transcription: TranscriptionResult?
  public let words: [WordAnalysis]
  public let savedTarget: TargetFocus?
  /// Sound comparison results and the cached Reference analysis, per engine. Nil when none.
  public let sounds: TakeSounds?

  public init(
    id: UUID = UUID(),
    createdAt: Date = Date(),
    audioURL: URL,
    source: TakeSource? = nil,
    result: AnalysisResult,
    transcription: TranscriptionResult? = nil,
    words: [WordAnalysis] = [],
    savedTarget: TargetFocus? = nil,
    sounds: TakeSounds? = nil
  ) {
    self.id = id
    self.createdAt = createdAt
    self.audioURL = audioURL
    self.source = source
    self.result = result
    self.transcription = transcription
    self.words = words
    self.savedTarget = savedTarget
    self.sounds = sounds.flatMap { $0.isEmpty ? nil : $0 }
  }

  public var takeSource: TakeSource { source ?? .recorded }

  /// A copy of this take with a different pinned retry target.
  public func replacingSavedTarget(_ target: TargetFocus?) -> PracticeSession {
    PracticeSession(
      id: id, createdAt: createdAt, audioURL: audioURL, source: source, result: result,
      transcription: transcription, words: words, savedTarget: target, sounds: sounds)
  }

  /// A copy of this take with different sound comparison data.
  public func replacingSounds(_ sounds: TakeSounds?) -> PracticeSession {
    PracticeSession(
      id: id, createdAt: createdAt, audioURL: audioURL, source: source, result: result,
      transcription: transcription, words: words, savedTarget: savedTarget, sounds: sounds)
  }
}

public enum TakeSource: String, Codable, Sendable, Equatable {
  case recorded
  case importedAudio
  case importedVideo
  case systemAudio

  public var title: String {
    switch self {
    case .recorded: "Recorded"
    case .importedAudio: "Imported"
    case .importedVideo: "Imported video"
    case .systemAudio: "\(HostDevice.name) audio"
    }
  }

  public var icon: String {
    switch self {
    case .recorded: "mic.fill"
    case .importedAudio: "waveform"
    case .importedVideo: "video.fill"
    case .systemAudio: "speaker.wave.2.fill"
    }
  }
}
