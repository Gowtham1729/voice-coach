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

  static func freeSpeechName(date: Date) -> String { datedName("Free speech", date) }

  static func datedName(_ kind: String, _ date: Date) -> String {
    let format = Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute()
    return "\(kind) · \(date.formatted(format))"
  }

  /// Adds the take and selects it in one step, or changes nothing.
  private func commit(_ take: PracticeSession, draft: TakeDraft) -> Bool {
    let previous = sessions
    let existing = sessions.first { $0.id == draft.sessionID }
    var session: CoachingSession
    if let existing {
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
    if existing == nil, draft.newPractice == .freeSpeech, !draft.isPartial {
      scheduleDeferredSmartTitle(for: session, from: take)
    }
    return true
  }

  /// Only called after saving a new practice. A title only edits the index.
  func scheduleDeferredSmartTitle(for session: CoachingSession, from take: PracticeSession) {
    let sessionID = session.id
    let sourceID = take.id
    let isReference = session.isMimic
    let fallback = session.name
    guard let transcript = take.transcription?.text, pendingTitles[sessionID] == nil else { return }

    // The reference can be replaced or transcribed again while the model is working.
    let eligible = { [weak self] in
      guard AutoTitlePreference.isEnabled, !LibraryWords.areHidden,
        let self, !self.libraryLoadFailed,
        let current = self.sessions.first(where: { $0.id == sessionID }),
        !current.hidesWords, current.state?.sampleID == nil,
        current.state?.isNamedByHand != true, current.name == fallback
      else { return false }
      let source =
        isReference ? current.mimicReference?.take : current.takes.first { $0.id == sourceID }
      return source?.id == sourceID && source?.transcription?.text == transcript
    }
    guard eligible(), SmartTitleRules.transcriptPassesGates(transcript) else { return }

    pendingTitles[sessionID] = Task(priority: .utility) { [weak self, suggestTitle, titleStatus] in
      defer { self?.pendingTitles[sessionID] = nil }
      do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
      let ready = await SmartTitleGenerator.waitForModel(status: titleStatus, eligible: eligible)
      guard ready,
        let title = await suggestTitle(transcript), !Task.isCancelled,
        let self, eligible()
      else { return }
      update(sessionID) { $0.name = title }
    }
  }

  func cancelPendingTitles() {
    for task in pendingTitles.values { task.cancel() }
  }
}
