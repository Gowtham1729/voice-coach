import Foundation
import VoiceCoachCore
import VoiceCoachSession

/// What the iPhone screens ask of the library. Sound is stopped by the caller.
extension AppModel {
  /// The complete take Practice works with. A partial take is never selected by itself.
  func currentTake(in session: CoachingSession) -> PracticeSession? {
    let takes = session.completeTakes
    return takes.first { $0.id == selectedTakeID } ?? takes.last
  }

  func open(_ id: UUID) {
    guard let session = sessions.first(where: { $0.id == id }) else { return }
    selectedSessionID = id
    selectedTakeID = session.completeTakes.last?.id
  }

  func close() {
    selectedSessionID = nil
    selectedTakeID = nil
  }

  /// Changes one practice, or nothing when it can't be written.
  @discardableResult
  func update(_ id: UUID, _ change: (inout CoachingSession) -> Void) -> Bool {
    guard let index = sessions.firstIndex(where: { $0.id == id }) else { return false }
    let previous = sessions
    change(&sessions[index])
    guard persist() else {
      sessions = previous
      return false
    }
    return true
  }

  private func updateState(_ id: UUID, _ change: (inout PracticeState) -> Void) {
    update(id) { session in
      var state = session.state ?? PracticeState()
      change(&state)
      session.state = state
    }
  }

  func setStart(_ start: PracticeStart, for id: UUID) {
    updateState(id) { $0.start = start }
  }

  func setHidesWords(_ hides: Bool, for id: UUID) {
    let number = practiceNumbers[id]
    updateState(id) {
      $0.hidesWords = hides
      if hides, $0.hiddenNumber == nil { $0.hiddenNumber = number }
    }
  }

  /// The number each practice keeps, or the next free one in the order they were made. No two
  /// practices share a number.
  private var practiceNumbers: [UUID: Int] {
    let kept = Set(sessions.compactMap { $0.state?.hiddenNumber })
    var numbers: [UUID: Int] = [:]
    var number = 0
    for session in sessions.sorted(by: { $0.createdAt < $1.createdAt }) {
      if let own = session.state?.hiddenNumber {
        numbers[session.id] = own
      } else {
        repeat { number += 1 } while kept.contains(number)
        numbers[session.id] = number
      }
    }
    return numbers
  }

  /// A name that is safe to show, speak, search and share. `inLibrary` also follows the Library
  /// setting, which covers every name that could have come from recognized or written words.
  func safeTitle(of session: CoachingSession, inLibrary: Bool = false) -> String {
    safeTitle(of: session, inLibrary: inLibrary, numbers: practiceNumbers)
  }

  private func safeTitle(
    of session: CoachingSession, inLibrary: Bool, numbers: @autoclosure () -> [UUID: Int]
  ) -> String {
    let isMasked =
      session.hidesWords
      || inLibrary && LibraryWords.areHidden
        && session.state?.isNamedByHand != true
    guard isMasked else { return PracticeCatalog.title(of: session) }
    return "Practice \(numbers()[session.id] ?? 1)"
  }

  // MARK: - Language

  /// The language in Settings, by name. Transcribing again uses it.
  var settingsLanguage: String {
    TranscriptionLanguagePreference.displayName(for: transcriptionLocale.identifier)
  }

  func isSwitchingLanguage(of session: CoachingSession) -> Bool {
    guard let own = session.transcriptionLocaleIdentifier else { return false }
    let locale = Locale(identifier: own)
    return locale.identifier(.bcp47) != transcriptionLocale.identifier(.bcp47)
  }

  func rename(_ id: UUID, to name: String) {
    let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty else { return }
    update(id) { session in
      session.name = name
      session.state = session.state ?? PracticeState()
      session.state?.isNamedByHand = true
    }
  }

  /// Practices for the Library, searched only by what the list may show.
  func libraryPractices(
    filter: PracticeListFilter, query: String, hidesWords: Bool = LibraryWords.areHidden
  ) -> [CoachingSession] {
    let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    let numbers = query.isEmpty ? [:] : practiceNumbers
    return PracticeCatalog.practices(from: sessions, filter: filter).filter { session in
      if session.hidesWords || hidesWords {
        return query.isEmpty
          || safeTitle(of: session, inLibrary: true, numbers: numbers)
            .localizedCaseInsensitiveContains(query)
      }
      return PracticeCatalog.matches(session, query: query)
    }
  }

  /// Deletes a take and, when it was the selected one, moves to the newest complete take.
  func removeTake(_ takeID: UUID, from sessionID: UUID) {
    let wasSelected = selectedTakeID == takeID
    deleteTake(sessionID: sessionID, takeID: takeID)
    guard wasSelected, let session = sessions.first(where: { $0.id == sessionID }),
      !session.takes.contains(where: { $0.id == takeID })
    else { return }
    selectedTakeID = session.completeTakes.last?.id
  }

  /// The setting, except for the last take of a plain practice: nothing would be left of that.
  func asksBeforeDeleting(_ takeID: UUID, in session: CoachingSession) -> Bool {
    let asks = UserDefaults.standard.object(forKey: DeleteQuestion.key) as? Bool ?? true
    return asks || isLastPlainTake(takeID, in: session)
  }

  func isLastPlainTake(_ takeID: UUID, in session: CoachingSession) -> Bool {
    !session.isMimic && session.takes.count == 1 && session.takes.first?.id == takeID
  }
}

/// Settings → Hide words in Library.
enum LibraryWords {
  static let key = "voiceCoach.hideTranscriptSnippets"
  static var areHidden: Bool { UserDefaults.standard.bool(forKey: key) }
}

/// "Ask before deleting a recording" in Settings.
enum DeleteQuestion {
  static let key = "voiceCoach.confirmBeforeDelete"
}

extension CoachingSession {
  func name(of takeID: UUID) -> String { "Recording \(number(of: takeID))" }
}
