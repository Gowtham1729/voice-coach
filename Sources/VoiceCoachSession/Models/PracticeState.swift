import Foundation
import VoiceCoachCore

/// What Record take does first.
public enum PracticeStart: String, Codable, CaseIterable, Identifiable, Sendable {
  case direct
  case listenAndRepeat
  case speakAlong

  public var id: Self { self }

  public var title: String {
    switch self {
    case .direct: "Direct"
    case .listenAndRepeat: MimicStyle.listenAndRepeat.title
    case .speakAlong: MimicStyle.speakAlong.title
    }
  }

  /// Direct and Listen & Repeat are two starts for speaking alone, so their takes compare.
  public var style: MimicStyle { self == .speakAlong ? .speakAlong : .listenAndRepeat }
}

/// Choices and take identity the iPhone app keeps with a practice. Every field is optional on
/// disk, so libraries from older versions load unchanged.
public struct PracticeState: Codable, Equatable, Sendable {
  public var start: PracticeStart?
  public var hidesWords = false
  /// The name a practice shows while its words are hidden: "Practice 5".
  public var hiddenNumber: Int?
  /// Take numbers that stay the same after another take is deleted.
  public var takeNumbers: [UUID: Int] = [:]
  public var lastTakeNumber = 0
  /// Takes an interruption cut short. They can be played, but never coached or compared.
  public var partialTakeIDs: Set<UUID> = []
  /// Set when the person typed the name, so it can't be recognized text.
  public var isNamedByHand = false
  /// The bundled sample this practice was made from.
  public var sampleID: String?

  public init() {}

  private enum CodingKeys: String, CodingKey {
    case start, hidesWords, hiddenNumber, takeNumbers, lastTakeNumber, partialTakeIDs
    case isNamedByHand, sampleID
  }

  public init(from decoder: Decoder) throws {
    // A value from a later version falls back to the default. One such field must never stop the
    // whole library from loading.
    let container = try decoder.container(keyedBy: CodingKeys.self)
    func value<Value: Decodable>(_ key: CodingKeys) -> Value? {
      try? container.decode(Value.self, forKey: key)
    }
    start = value(.start)
    hidesWords = value(.hidesWords) ?? false
    hiddenNumber = value(.hiddenNumber)
    takeNumbers = value(.takeNumbers) ?? [:]
    lastTakeNumber = value(.lastTakeNumber) ?? 0
    partialTakeIDs = value(.partialTakeIDs) ?? []
    isNamedByHand = value(.isNamedByHand) ?? false
    sampleID = value(.sampleID)
  }
}

extension CoachingSession {
  /// A lead-in chosen in an earlier version is kept. Everything else starts Direct.
  public var start: PracticeStart {
    guard isMimic else { return .direct }
    if let start = state?.start { return start }
    switch mimicStyle {
    case .listenAndRepeat: return .listenAndRepeat
    case .speakAlong: return .speakAlong
    case nil: return .direct
    }
  }

  public var hidesWords: Bool { state?.hidesWords ?? false }

  public func isPartial(_ takeID: UUID) -> Bool {
    state?.partialTakeIDs.contains(takeID) ?? false
  }

  /// Takes that ended normally, oldest first.
  public var completeTakes: [PracticeSession] { takes.filter { !isPartial($0.id) } }

  public func number(of takeID: UUID) -> Int {
    state?.takeNumbers[takeID] ?? takeNumber(for: takeID) ?? 0
  }

  public var nextTakeNumber: Int {
    max(state?.lastTakeNumber ?? 0, takes.map { number(of: $0.id) }.max() ?? 0) + 1
  }

  /// Fixes the number of every take. Call before removing a take and after adding one.
  public mutating func assignTakeNumbers() {
    var state = state ?? PracticeState()
    for take in takes where state.takeNumbers[take.id] == nil {
      let next = max(state.lastTakeNumber, state.takeNumbers.values.max() ?? 0) + 1
      state.takeNumbers[take.id] = next
      state.lastTakeNumber = next
    }
    self.state = state
  }

  /// Drops a deleted take. Its number is never used again.
  public mutating func forgetTake(_ takeID: UUID) {
    state?.takeNumbers[takeID] = nil
    state?.partialTakeIDs.remove(takeID)
  }
}
