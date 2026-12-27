import Foundation
import VoiceCoachCore

public enum PracticeMode: String, Codable, CaseIterable, Identifiable, Sendable {
  case general
  case prompt
  case freeSpeaking
  case mimic

  // Keep legacy cases decodable for existing libraries, but new capture is Record or Mimic.
  public static var allCases: [PracticeMode] { [.general, .mimic] }

  public var id: Self { self }

  public var title: String {
    switch self {
    case .general: "Practice"
    case .prompt: "Read a prompt"
    case .freeSpeaking: "Free speaking"
    case .mimic: "Practice with reference"
    }
  }

  public var detail: String {
    switch self {
    case .general: "Speak on any topic."
    case .prompt: "Read a short prompt aloud."
    case .freeSpeaking: "Speak on a topic of your choice."
    case .mimic: "Listen, record, and compare."
    }
  }

  public var icon: String {
    switch self {
    case .general: "mic.fill"
    case .prompt: "doc.text.fill"
    case .freeSpeaking: "chart.bar.fill"
    case .mimic: "waveform.path"
    }
  }
}

public enum MimicStyle: String, Codable, CaseIterable, Identifiable, Sendable {
  case listenAndRepeat
  case speakAlong

  public var id: Self { self }
  public var title: String {
    switch self {
    case .listenAndRepeat: "Listen & Repeat"
    case .speakAlong: "Speak Along"
    }
  }
}

public struct MimicReference: Codable, Equatable, Sendable {
  public var sourceName: String
  public var take: PracticeSession
  public var sourceStart: Double
  public var sourceEnd: Double

  public init(sourceName: String, take: PracticeSession, sourceStart: Double, sourceEnd: Double) {
    self.sourceName = sourceName
    self.take = take
    self.sourceStart = sourceStart
    self.sourceEnd = sourceEnd
  }
}

public struct CoachingSession: Codable, Identifiable, Equatable, Sendable {
  public let id: UUID
  public var name: String
  public let createdAt: Date
  public var updatedAt: Date
  public var mode: PracticeMode
  public var prompt: String
  public var keepsRecordings: Bool
  public var takes: [PracticeSession]
  public var mimicReference: MimicReference?
  public var mimicStyle: MimicStyle?
  public var mimicAttemptStyles: [UUID: MimicStyle]?
  public var transcriptionLocaleIdentifier: String?
  public var archived: Bool
  public var state: PracticeState?

  public init(
    id: UUID = UUID(),
    name: String,
    createdAt: Date = Date(),
    updatedAt: Date = Date(),
    mode: PracticeMode,
    prompt: String,
    keepsRecordings: Bool,
    takes: [PracticeSession] = [],
    mimicReference: MimicReference? = nil,
    mimicStyle: MimicStyle? = nil,
    mimicAttemptStyles: [UUID: MimicStyle]? = nil,
    transcriptionLocaleIdentifier: String? = nil,
    archived: Bool = false,
    state: PracticeState? = nil
  ) {
    self.id = id
    self.name = name
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.mode = mode
    self.prompt = prompt
    self.keepsRecordings = keepsRecordings
    self.takes = takes
    self.mimicReference = mimicReference
    self.mimicStyle = mimicStyle
    self.mimicAttemptStyles = mimicAttemptStyles
    self.transcriptionLocaleIdentifier = transcriptionLocaleIdentifier
    self.archived = archived
    self.state = state
  }

  public var latestTake: PracticeSession? { takes.last }
  public var takeCount: Int { takes.count }
  public var isMimic: Bool { mode == .mimic }
  public var trimmedPrompt: String { prompt.trimmingCharacters(in: .whitespacesAndNewlines) }
  /// Visible grouping for repeating general work. Mimic is a separate workspace.
  public var isRetryStack: Bool { !isMimic && (!trimmedPrompt.isEmpty || takes.count >= 2) }
  public var isStandaloneRecording: Bool { !isMimic && trimmedPrompt.isEmpty && takes.count == 1 }
  public var isEmptyLegacy: Bool { !isMimic && takes.isEmpty }

  public func takeNumber(for takeID: UUID) -> Int? {
    guard let index = takes.firstIndex(where: { $0.id == takeID }) else { return nil }
    return index + 1
  }

  public func userRecordedDuration() -> Double {
    takes.reduce(0) { sum, take in
      take.takeSource == .recorded ? sum + take.result.metrics.duration : sum
    }
  }

  var allPracticeTakes: [PracticeSession] {
    var items = takes
    if let reference = mimicReference?.take {
      items.append(reference)
    }
    return items
  }

  /// Applies `change` to the sound data of one take or of the Reference. False when no take
  /// has that id.
  @discardableResult
  public mutating func updateSounds(
    takeID: UUID, _ change: (inout TakeSounds) -> Void
  ) -> Bool {
    func updated(_ take: PracticeSession) -> PracticeSession {
      var sounds = take.sounds ?? TakeSounds()
      change(&sounds)
      return take.replacingSounds(sounds)
    }
    if let index = takes.firstIndex(where: { $0.id == takeID }) {
      takes[index] = updated(takes[index])
      return true
    }
    if let reference = mimicReference?.take, reference.id == takeID {
      mimicReference?.take = updated(reference)
      return true
    }
    return false
  }

  /// Removes everything one engine made in this practice (FR-27). Returns the ids of the takes
  /// whose analysis file changed. Audio, transcripts and other analysis stay as they are.
  public mutating func removeSoundResults(engineID: String) -> Set<UUID> {
    let changed = allPracticeTakes.filter {
      $0.sounds?.comparisons[engineID] != nil || $0.sounds?.referenceAnalyses[engineID] != nil
    }.map(\.id)
    for id in changed { updateSounds(takeID: id) { $0 = $0.removingEngine(engineID) } }
    return Set(changed)
  }

  enum CodingKeys: String, CodingKey {
    case id, name, createdAt, updatedAt, mode, prompt, keepsRecordings, takes
    case mimicReference, mimicStyle, mimicAttemptStyles, archived, transcriptionLocaleIdentifier
    case state
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    createdAt = try container.decode(Date.self, forKey: .createdAt)
    updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    mode = try container.decode(PracticeMode.self, forKey: .mode)
    prompt = try container.decode(String.self, forKey: .prompt)
    keepsRecordings = try container.decode(Bool.self, forKey: .keepsRecordings)
    takes = try container.decodeIfPresent([PracticeSession].self, forKey: .takes) ?? []
    mimicReference = try container.decodeIfPresent(MimicReference.self, forKey: .mimicReference)
    mimicStyle = try container.decodeIfPresent(MimicStyle.self, forKey: .mimicStyle)
    mimicAttemptStyles = try container.decodeIfPresent(
      [UUID: MimicStyle].self, forKey: .mimicAttemptStyles)
    transcriptionLocaleIdentifier = try container.decodeIfPresent(
      String.self, forKey: .transcriptionLocaleIdentifier)
    archived = try container.decodeIfPresent(Bool.self, forKey: .archived) ?? false
    state = try container.decodeIfPresent(PracticeState.self, forKey: .state)
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(name, forKey: .name)
    try container.encode(createdAt, forKey: .createdAt)
    try container.encode(updatedAt, forKey: .updatedAt)
    try container.encode(mode, forKey: .mode)
    try container.encode(prompt, forKey: .prompt)
    try container.encode(keepsRecordings, forKey: .keepsRecordings)
    try container.encode(takes, forKey: .takes)
    try container.encodeIfPresent(mimicReference, forKey: .mimicReference)
    try container.encodeIfPresent(mimicStyle, forKey: .mimicStyle)
    try container.encodeIfPresent(mimicAttemptStyles, forKey: .mimicAttemptStyles)
    try container.encodeIfPresent(
      transcriptionLocaleIdentifier, forKey: .transcriptionLocaleIdentifier)
    if archived { try container.encode(true, forKey: .archived) }
    try container.encodeIfPresent(state, forKey: .state)
  }
}

public enum RecordingTitle {
  public static func make(date: Date = Date()) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "d MMM, h:mm a"
    return "Recording · \(formatter.string(from: date))"
  }
}
