import Foundation
import VoiceCoachCore
import VoiceCoachSession

enum TakeSaveResult: Equatable {
  case saved
  /// There is nothing to keep in this audio. The text says why.
  case rejected(String)
  /// The audio is good, but it couldn't be analyzed or written. The draft stays.
  case failed
}

/// Saving takes for the iPhone app. The original recording is copied, never moved, so a failure at
/// any step leaves it where it was.
extension AppModel {
  var canRecordTake: Bool {
    !isRecording && !isAnalyzing && !mimicIsPreparing && !isCapturingMimicReference
      && !isRequestingPermission && practiceClipCreationProgress == nil
  }

  /// A practice keeps its own language. A new one uses the language in Settings.
  func localeForTake(in sessionID: UUID) -> Locale? {
    sessions.first { $0.id == sessionID }?.transcriptionLocaleIdentifier
      .map(Locale.init(identifier:)) ?? newSessionTranscriptionLocale
  }

  func saveTake(_ draft: TakeDraft, recording: URL) async -> TakeSaveResult {
    if sessions.contains(where: { $0.takes.contains { $0.id == draft.id } }) { return .saved }
    guard !libraryLoadFailed else { return .failed }
    guard let audio = try? store.recordingURL(sessionID: draft.sessionID, takeID: draft.id)
    else { return .failed }

    do {
      let acoustic = try await Task.detached(priority: .userInitiated) {
        try? FileManager.default.removeItem(at: audio)
        try FileManager.default.copyItem(at: recording, to: audio)
        // A recording that can't be trimmed is still worth keeping whole.
        try? AudioImportService.trimSilentEdges(of: audio)
        return try AudioAnalyzer().analyze(url: audio)
      }.value
      try RecordingValidation.validateAudio(acoustic)
      let locale = draft.localeIdentifier.map(Locale.init(identifier:))
      let (transcription, _) = try await transcribeForAnalysis(
        url: audio, engine: transcriptionEngine, locale: locale)
      let words =
        transcription.map { WordAcousticAnalyzer().analyze(transcription: $0, result: acoustic) }
        ?? []
      let take = PracticeSession(
        id: draft.id, createdAt: draft.createdAt, audioURL: audio, source: .recorded,
        result: acoustic, transcription: transcription, words: words,
        savedTarget: draft.isPartial ? nil : draft.target)
      guard commit(take, draft: draft) else {
        removeCopy(of: draft)
        return .failed
      }
      return .saved
    } catch AnalysisError.emptyRecording, AnalysisError.silentRecording {
      removeCopy(of: draft)
      return .rejected("No recording saved. Check your microphone and try again.")
    } catch TranscriptionError.noSpeechRecognized {
      removeCopy(of: draft)
      return .rejected("No recording saved. We didn’t hear any words. Try again.")
    } catch {
      removeCopy(of: draft)
      return .failed
    }
  }

  /// Removes what saving left in the library folder. The folder goes only when nothing else is in
  /// it, because a practice the library couldn't read still has its files there.
  func removeCopy(of draft: TakeDraft) {
    guard let audio = try? store.recordingURL(sessionID: draft.sessionID, takeID: draft.id)
    else { return }
    try? FileManager.default.removeItem(at: audio)
    try? store.deleteTakeAnalysis(sessionID: draft.sessionID, takeID: draft.id)
    let folder = audio.deletingLastPathComponent()
    if (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.isEmpty == true {
      try? store.deleteSessionData(sessionID: draft.sessionID)
    }
  }

  private static func freeSpeechName(date: Date) -> String {
    let format = Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute()
    return "Free speech · \(date.formatted(format))"
  }

  /// Adds the take and selects it in one step, or changes nothing.
  private func commit(_ take: PracticeSession, draft: TakeDraft) -> Bool {
    let previous = sessions
    var session: CoachingSession
    if let existing = sessions.first(where: { $0.id == draft.sessionID }) {
      session = existing
    } else {
      // A practice deleted while its take was waiting can't be rebuilt from the take alone.
      guard let newPractice = draft.newPractice else { return false }
      session = CoachingSession(
        id: draft.sessionID,
        name: newPractice.line.map { String($0.prefix(80)) }
          ?? Self.freeSpeechName(date: draft.createdAt),
        createdAt: draft.createdAt, mode: .general, prompt: newPractice.line ?? "",
        keepsRecordings: true, transcriptionLocaleIdentifier: draft.localeIdentifier)
    }
    session.assignTakeNumbers()
    session.takes.append(take)
    session.assignTakeNumbers()
    // An older practice could be set to keep one take only. The iPhone app never replaces a take.
    session.keepsRecordings = true
    if draft.isPartial { session.state?.partialTakeIDs.insert(take.id) }
    if session.isMimic {
      session.mimicAttemptStyles = session.mimicAttemptStyles ?? [:]
      session.mimicAttemptStyles?[take.id] = draft.style
    }
    session.updatedAt = Date()
    sessions.removeAll { $0.id == session.id }
    sessions.insert(session, at: 0)
    sortSessions()
    do {
      try store.save(sessions, analysisTakeIDs: [take.id])
    } catch {
      sessions = previous
      return false
    }
    if draft.newPractice != nil { selectedSessionID = session.id }
    if !draft.isPartial, selectedSessionID == session.id { selectedTakeID = take.id }
    if draft.newPractice == .freeSpeech, let text = take.transcription?.text {
      scheduleDeferredSmartTitle(
        sessionID: session.id, fallbackName: session.name, transcript: text)
    }
    return true
  }
}
