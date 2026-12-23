import Foundation
import VoiceCoachCore
import VoiceCoachSession

extension AppModel {
  /// False while capture, analysis, a permission prompt, a Mimic phase, or a batch of
  /// practice clips owns the selection. Sidebar, Home, and Library actions check this
  /// before they change anything.
  var canNavigate: Bool {
    !isRecording && !isAnalyzing && !isRequestingPermission && !isCapturingMimicReference
      && mimicPhase == .ready && practiceClipCreationProgress == nil
  }

  /// Delete and archive are refused while a take is being captured or analysed, or while
  /// a Mimic phase is running for that same session.
  func canModifySession(_ id: UUID) -> Bool {
    if isRecording || isAnalyzing || practiceClipCreationProgress != nil { return false }
    return mimicPhase == .ready || selectedSessionID != id
  }

  func navigate(to destination: AppDestination) {
    guard canNavigate else { return }
    stopPlayback()
    self.destination = destination
  }

  /// Show a list filter with nothing open. The start panel fills the detail column.
  func showList(_ filter: PracticeListFilter) {
    guard canNavigate else { return }
    stopPlayback()
    listFilter = filter
    selectedSessionID = nil
    selectedTakeID = nil
    destination = filter == .withReference ? .mimics : .library
  }

  /// Leave the New practice sheet without creating anything: back to where it opened.
  func returnFromCreateSheet() {
    guard destination == .mimicStart else { return }
    let previous = destinationBeforeCreate
    switch previous {
    case .practice(let id) where sessions.contains(where: { $0.id == id }):
      destination = previous
    case .take(let sessionID, let takeID)
    where sessions.first(where: { $0.id == sessionID })?.takes.contains(where: { $0.id == takeID })
      == true:
      destination = previous
    case .library, .mimics:
      destination = previous
    default:
      destination = .home
    }
  }

  /// Immediate capture from Home. Does not create a library item until a valid recording is saved.
  /// With `line`, the new practice keeps that sentence as its prompt and title.
  func startHomeRecording(line: String? = nil) {
    if isRecording {
      stopRecording()
      return
    }
    guard !isAnalyzing, !isRequestingPermission, !isCapturingMimicReference,
      !mimicIsPreparing, !hasMenuBarReference, mimicPhase == .ready, requireWritableLibrary()
    else { return }
    mimicCountInTask?.cancel()
    mimicAlong = false
    stopPlayback()
    discardPendingStandaloneIfEmpty()
    selectedTakeID = nil
    destination = .home
    prepareStandaloneCapture()
    pendingPrompt = line
    requestPermissionAndRecord()
  }

  func resumeSession(_ id: UUID) {
    guard canNavigate else { return }
    guard let session = sessions.first(where: { $0.id == id }) else { return }
    if session.isMimic {
      selectedSessionID = id
      selectedTakeID = session.latestTake?.id
      lastUsedMimicID = id
      mimicWorkspaceMode = session.latestTake != nil ? .compare : .practice
      navigate(to: .practice(id))
    } else if let latest = session.latestTake {
      openTake(sessionID: id, takeID: latest.id)
    } else {
      selectedSessionID = nil
      selectedTakeID = nil
      navigate(to: .library)
    }
  }

  func openTake(sessionID: UUID, takeID: UUID? = nil) {
    guard canNavigate else { return }
    guard let session = sessions.first(where: { $0.id == sessionID }),
      let take = takeID.flatMap({ id in session.takes.first(where: { $0.id == id }) })
        ?? session.latestTake
    else { return }
    selectedSessionID = sessionID
    selectedTakeID = take.id
    if session.isMimic {
      lastUsedMimicID = sessionID
      setMimicWorkspaceMode(.compare)
      navigate(to: .practice(sessionID))
    } else {
      navigate(to: .take(sessionID, take.id))
    }
  }

  func selectTake(_ takeID: UUID) {
    guard canNavigate else { return }
    guard let selectedSession, selectedSession.takes.contains(where: { $0.id == takeID }) else {
      return
    }
    stopPlayback()
    selectedTakeID = takeID
    if selectedSession.mode == .mimic, mimicWorkspaceMode == .practice {
      mimicWorkspaceMode = .compare
    }
    mimicSelectedWord = nil
    if case .take(let sessionID, _) = destination { destination = .take(sessionID, takeID) }
  }

  func stepTake(by delta: Int) {
    if selectedSession?.mode == .mimic {
      stepMimicTake(by: delta)
      return
    }
    guard canStepTake(by: delta), let session = selectedSession else { return }
    let currentID = selectedTakeID ?? session.latestTake?.id
    guard let currentID,
      let current = session.takes.firstIndex(where: { $0.id == currentID })
    else { return }
    selectTake(session.takes[current + delta].id)
  }

  func canStepTake(by delta: Int) -> Bool {
    guard let session = selectedSession, !isRecording, session.takes.count > 1 else { return false }
    if session.mode == .mimic, mimicPhase != .ready { return false }
    let currentID = selectedTakeID ?? session.latestTake?.id
    guard let currentID,
      let current = session.takes.firstIndex(where: { $0.id == currentID })
    else { return false }
    return session.takes.indices.contains(current + delta)
  }

  /// Switch Mimic Practice / Compare / Analysis while keeping take selection coherent.
  func setMimicWorkspaceMode(_ mode: MimicWorkspaceMode) {
    stopPlayback()
    if mode != .practice, selectedTakeID == nil {
      selectedTakeID = selectedSession?.latestTake?.id
    }
    mimicWorkspaceMode = mode
  }

  func renameSession(_ id: UUID, to name: String) {
    guard let index = sessions.firstIndex(where: { $0.id == id }) else { return }
    let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !cleanName.isEmpty else { return }
    // The reference keeps its own source name; the practice title is `name`.
    sessions[index].name = cleanName
    sessions[index].updatedAt = Date()
    sortSessions()
    persist()
  }

  func deleteSession(_ id: UUID) {
    guard canModifySession(id) else { return }
    if pendingMimicSessionID == id {
      presentError(
        title: "Can’t Delete",
        message: "This practice has an unsaved take. Save it first.")
      return
    }
    stopPlayback()
    guard let session = sessions.first(where: { $0.id == id }) else { return }
    let previousSessions = sessions
    let previousSessionID = selectedSessionID
    let previousTakeID = selectedTakeID
    let previousDestination = destination
    let previousLastUsedMimicID = lastUsedMimicID
    let wasMimic = session.isMimic
    let attemptCount = session.takeCount
    sessions.removeAll { $0.id == id }
    if lastUsedMimicID == id { lastUsedMimicID = nil }
    if selectedSessionID == id {
      selectedSessionID = nil
      selectedTakeID = nil
      destination = wasMimic ? .mimics : .library
    }
    guard persist() else {
      sessions = previousSessions
      selectedSessionID = previousSessionID
      selectedTakeID = previousTakeID
      destination = previousDestination
      lastUsedMimicID = previousLastUsedMimicID
      return
    }
    forgetRetryCardState(for: session.takes.map(\.id))
    do {
      removeSessionChats(sessionID: id)
      try store.deleteSessionData(sessionID: id)
      toastMessage = deleteMessage(wasMimic: wasMimic, attemptCount: attemptCount)
    } catch {
      presentError(
        title: "Delete failed",
        message: "Removed from the library, but the folder couldn’t be deleted.")
    }
  }

  private func deleteMessage(wasMimic: Bool, attemptCount: Int) -> String {
    guard wasMimic, attemptCount > 0 else { return "Practice deleted" }
    let noun = attemptCount == 1 ? "take" : "takes"
    return "Practice and \(attemptCount) \(noun) deleted"
  }

  func archiveMimic(_ id: UUID, archived: Bool = true) {
    archiveSession(id, archived: archived)
  }

  /// Archive hides a practice from All practices and With reference; Restore brings it back.
  func archiveSession(_ id: UUID, archived: Bool = true) {
    guard canModifySession(id),
      let index = sessions.firstIndex(where: { $0.id == id })
    else { return }
    let wasMimic = sessions[index].isMimic
    let previousSessions = sessions
    let previousLastUsedMimicID = lastUsedMimicID
    sessions[index].archived = archived
    sessions[index].updatedAt = Date()
    if archived, lastUsedMimicID == id { lastUsedMimicID = nil }
    guard persist() else {
      sessions = previousSessions
      lastUsedMimicID = previousLastUsedMimicID
      return
    }
    if archived, selectedSessionID == id {
      selectedSessionID = nil
      selectedTakeID = nil
      destination = wasMimic ? .mimics : .library
    }
    toastMessage = archived ? "Practice archived" : "Practice restored"
  }

  func cleanupEmptyLegacySessions() {
    let emptyIDs = sessions.filter(\.isEmptyLegacy).map(\.id)
    guard !emptyIDs.isEmpty else {
      toastMessage = "No unused folders"
      return
    }
    let previousSessions = sessions
    sessions.removeAll { emptyIDs.contains($0.id) }
    guard persist() else {
      sessions = previousSessions
      return
    }
    for id in emptyIDs {
      try? store.deleteSessionData(sessionID: id)
    }
    if emptyIDs.count == 1 {
      toastMessage = "Removed 1 unused folder"
    } else {
      toastMessage = "Removed \(emptyIDs.count) unused folders"
    }
  }

  /// Removes one take. Selection only changes when the removed take was the selected one.
  /// The last take of a plain recording removes the whole session, since it would be empty.
  func deleteTake(sessionID: UUID, takeID: UUID) {
    guard canModifySession(sessionID) else { return }
    stopPlayback()
    guard let sessionIndex = sessions.firstIndex(where: { $0.id == sessionID }),
      let takeIndex = sessions[sessionIndex].takes.firstIndex(where: { $0.id == takeID })
    else { return }

    let previousSessions = sessions
    let previousSessionID = selectedSessionID
    let previousTakeID = selectedTakeID
    let previousDestination = destination
    #if os(iOS)
      sessions[sessionIndex].assignTakeNumbers()
    #endif
    let removed = sessions[sessionIndex].takes.remove(at: takeIndex)
    sessions[sessionIndex].forgetTake(takeID)
    sessions[sessionIndex].mimicAttemptStyles?.removeValue(forKey: takeID)
    let remainingCount = sessions[sessionIndex].takes.count
    let removesSession = !sessions[sessionIndex].isMimic && remainingCount == 0
    sessions[sessionIndex].updatedAt = Date()

    if selectedSessionID == sessionID, selectedTakeID == takeID {
      let remaining = sessions[sessionIndex].takes
      selectedTakeID =
        remaining.indices.contains(takeIndex) ? remaining[takeIndex].id : remaining.last?.id
      if case .take = destination {
        if let selectedTakeID {
          destination = .take(sessionID, selectedTakeID)
        } else {
          selectedSessionID = nil
          destination = .library
        }
      }
    }
    if removesSession {
      sessions.remove(at: sessionIndex)
      if selectedSessionID == sessionID {
        selectedSessionID = nil
        selectedTakeID = nil
        if case .take = destination { destination = .library }
      }
    }

    sortSessions()
    guard persist() else {
      sessions = previousSessions
      selectedSessionID = previousSessionID
      selectedTakeID = previousTakeID
      destination = previousDestination
      return
    }

    forgetRetryCardState(for: [takeID])
    removeSessionChats(sessionID: sessionID, takeID: takeID)
    if removesSession {
      removeSessionChats(sessionID: sessionID)
      try? store.deleteSessionData(sessionID: sessionID)
    } else {
      try? store.deleteTakeAnalysis(sessionID: sessionID, takeID: takeID)
    }
    try? FileManager.default.removeItem(at: removed.audioURL)
    if reportCache?.takeID == takeID { reportCache = nil }
    if remainingCount == 0 { mimicWorkspaceMode = .practice }
    toastMessage = "Take deleted"
  }
}
