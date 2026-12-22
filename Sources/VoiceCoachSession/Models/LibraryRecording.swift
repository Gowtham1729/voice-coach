import Foundation
import VoiceCoachCore

/// One take with its practice context. Mimic references are never included.
public struct LibraryRecording: Identifiable, Equatable, Sendable {
  public let sessionID: UUID
  public let take: PracticeSession
  public let groupName: String
  public let prompt: String
  public let isMimicAttempt: Bool
  public let mimicSourceName: String?
  public let takeNumber: Int
  public let takeCount: Int
  public let isRetryStack: Bool
  public let archived: Bool

  public var id: UUID { take.id }
  public var isImported: Bool { take.takeSource != .recorded }

  public var iconSymbol: String {
    isMimicAttempt ? "waveform.path" : take.takeSource.icon
  }

  public var sidebarTitle: String {
    if isMimicAttempt {
      return mimicSourceName.flatMap { $0.isEmpty ? nil : $0 } ?? groupName
    }
    if isRetryStack {
      return stackLabel
    }
    return groupName
  }

  public var sidebarSubtitle: String {
    if isMimicAttempt { return "Take \(takeNumber) · With reference" }
    return take.takeSource.title
  }

  public var displayTitle: String {
    if isMimicAttempt {
      let source = mimicSourceName.flatMap { $0.isEmpty ? nil : $0 } ?? groupName
      return "\(source) · Take \(takeNumber) · \(Self.timeText(take.createdAt))"
    }
    if isRetryStack {
      return "\(stackLabel) · Take \(takeNumber) · \(Self.timeText(take.createdAt))"
    }
    return groupName
  }

  public var subtitle: String {
    if isMimicAttempt { return "Take \(takeNumber) of \(takeCount) · With reference" }
    if isRetryStack { return prompt.isEmpty ? "Take \(takeNumber) of \(takeCount)" : prompt }
    return take.takeSource.title
  }

  public var accessibilityLabel: String {
    if isMimicAttempt {
      let source = mimicSourceName ?? groupName
      return "\(source), take \(takeNumber) of \(takeCount), with reference"
    }
    if isRetryStack {
      return "\(stackLabel), take \(takeNumber) of \(takeCount)"
    }
    return "\(groupName), \(take.takeSource.title)"
  }

  public var stackLabel: String {
    guard !prompt.isEmpty else { return groupName }
    // Compare word counts: collapsing repeated spaces shortens the text without
    // truncating it, and that must not add an ellipsis.
    let words = prompt.split(whereSeparator: \.isWhitespace)
    let excerpt = words.prefix(8).joined(separator: " ")
    return words.count > 8 ? "\(excerpt)…" : excerpt
  }

  private static func timeText(_ date: Date) -> String {
    date.formatted(date: .omitted, time: .shortened)
  }

  public static func make(session: CoachingSession, take: PracticeSession) -> LibraryRecording? {
    guard let number = session.takeNumber(for: take.id) else { return nil }
    return LibraryRecording(
      sessionID: session.id,
      take: take,
      groupName: session.name,
      prompt: session.trimmedPrompt,
      isMimicAttempt: session.isMimic,
      mimicSourceName: session.mimicReference?.sourceName,
      takeNumber: number,
      takeCount: session.takeCount,
      isRetryStack: session.isRetryStack,
      archived: session.archived
    )
  }

  public func matches(query: String) -> Bool {
    guard !query.isEmpty else { return true }
    if displayTitle.localizedCaseInsensitiveContains(query) { return true }
    if groupName.localizedCaseInsensitiveContains(query) { return true }
    if prompt.localizedCaseInsensitiveContains(query) { return true }
    if mimicSourceName?.localizedCaseInsensitiveContains(query) == true { return true }
    if take.takeSource.title.localizedCaseInsensitiveContains(query) { return true }
    return take.transcription?.text.localizedCaseInsensitiveContains(query) == true
  }
}

public enum RecordingCatalog {
  public static func recordings(from sessions: [CoachingSession], includeArchived: Bool = false)
    -> [LibraryRecording]
  {
    sessions.flatMap { session in
      if session.archived, !includeArchived { return [] as [LibraryRecording] }
      return session.takes.compactMap { LibraryRecording.make(session: session, take: $0) }
    }
    .sorted { $0.take.createdAt > $1.take.createdAt }
  }

  public static func recording(takeID: UUID, in sessions: [CoachingSession]) -> LibraryRecording? {
    for session in sessions {
      if let take = session.takes.first(where: { $0.id == takeID }) {
        return LibraryRecording.make(session: session, take: take)
      }
    }
    return nil
  }
}
