import Foundation
import VoiceCoachCore
import VoiceCoachSession

extension AppModel {
  func recordButtonPressed() {
    if selectedSession?.isMimic == true, destination.isWorkspace {
      if isRecording { stopRecording() } else { startMimicPractice() }
      return
    }
    guard !isAnalyzing, !isRequestingPermission, !isCapturingMimicReference else { return }
    if isRecording {
      stopRecording()
      return
    }
    switch destination {
    case .home, .library, .mimics, .mimicStart:
      startHomeRecording()
    case .practice:
      startMimicPractice()
    case .take:
      recordAnother()
    }
  }

  func recordAnother() {
    guard let session = selectedSession, !session.isMimic else {
      startHomeRecording()
      return
    }
    if !session.keepsRecordings {
      pendingReplaceOnly = ReplaceOnlyPrompt(sessionID: session.id, kind: .record)
      return
    }
    requestPermissionAndRecord()
  }

  func confirmKeepAllFromNowOn() {
    guard let prompt = pendingReplaceOnly,
      let index = sessions.firstIndex(where: { $0.id == prompt.sessionID })
    else { return }
    sessions[index].keepsRecordings = true
    persist()
    continuePendingReplaceOnly(prompt)
  }

  func confirmReplaceOldest() {
    guard let prompt = pendingReplaceOnly else { return }
    continuePendingReplaceOnly(prompt)
  }

  private func continuePendingReplaceOnly(_ prompt: ReplaceOnlyPrompt) {
    let kind = prompt.kind
    let sessionID = prompt.sessionID
    pendingReplaceOnly = nil
    switch kind {
    case .record: requestPermissionAndRecord()
    case .importClip: presentImportPanel(sessionID: sessionID)
    }
  }

  func importClip() {
    guard !isRecording, !isAnalyzing, !isRequestingPermission, !isCapturingMimicReference,
      !mimicIsPreparing, !hasMenuBarReference, mimicPhase == .ready, requireWritableLibrary()
    else { return }
    if selectedSession?.isMimic == true, destination.isWorkspace { return }
    guard let session = selectedSession,
      !session.isMimic,
      destination.isWorkspace
    else {
      presentImportPanel(sessionID: nil)
      return
    }
    if !session.keepsRecordings {
      pendingReplaceOnly = ReplaceOnlyPrompt(sessionID: session.id, kind: .importClip)
      return
    }
    presentImportPanel(sessionID: session.id)
  }

  func startMimic() {
    guard !isRecording, !isAnalyzing, !isRequestingPermission,
      !isCapturingMimicReference, !mimicIsPreparing, !hasMenuBarReference
    else { return }
    navigate(to: .mimicStart)
  }

  func useCurrentRecordingAsMimicReference() {
    guard let selectedTake else { return }
    useAsMimicReference(selectedTake)
  }

  func useAsMimicReference(_ take: PracticeSession) {
    guard !isRecording, !isAnalyzing, !isRequestingPermission,
      !isCapturingMimicReference, !mimicIsPreparing, !hasMenuBarReference,
      mimicPhase == .ready, !hasPendingMimicWork
    else { return }
    cancelMimicPreparation()
    let id = UUID()
    mimicPreparationID = id
    mimicIsPreparing = true
    clearError()
    let sourceName: String
    if let sessionName = selectedSession?.name, !sessionName.isEmpty {
      sourceName = sessionName
    } else {
      sourceName = PracticeNaming.cleaned(
        fileName: take.audioURL.deletingPathExtension().lastPathComponent)
    }
    let staged = FileManager.default.temporaryDirectory.appendingPathComponent(
      "voice-coach-mimic-\(id).wav")
    Task {
      do {
        if FileManager.default.fileExists(atPath: staged.path) {
          try FileManager.default.removeItem(at: staged)
        }
        try FileManager.default.copyItem(at: take.audioURL, to: staged)
        guard mimicPreparationID == id else {
          try? FileManager.default.removeItem(at: staged)
          return
        }
        presentMimicDraft(
          id: id, url: staged, sourceName: sourceName, source: take.takeSource,
          transcription: take.transcription)
        destination = .mimicStart
      } catch {
        try? FileManager.default.removeItem(at: staged)
        if mimicPreparationID == id {
          mimicIsPreparing = false
          mimicPreparationID = nil
          presentError(
            title: "Couldn’t set up the reference",
            error: error,
            fallback: "Couldn’t use this recording as a practice reference.")
        }
      }
    }
  }

  private func presentImportPanel(sessionID: UUID?) {
    #if os(macOS)
      guard
        let sourceURL = Platform.chooseMedia(
          title: "Import Audio or Video", message: "Imports as a local audio file.",
          prompt: "Import")
      else { return }
      importTake(from: sourceURL, sessionID: sessionID)
    #endif
  }

  private func importTake(from sourceURL: URL, sessionID: UUID?) {
    let targetID: UUID
    if let sessionID {
      targetID = sessionID
      selectedSessionID = sessionID
      pendingCaptureIsNewSession = false
    } else {
      prepareStandaloneCapture()
      guard let pending = selectedSessionID else { return }
      targetID = pending
      pendingImportSourceURL = sourceURL
    }

    let takeID = UUID()
    let source = AudioImportService.source(for: sourceURL)
    do {
      let destinationURL = try store.importedAudioURL(
        sessionID: targetID,
        takeID: takeID,
        fileExtension: "wav"
      )
      isAnalyzing = true
      clearError()
      toastMessage = nil
      transcriptionNotice = nil

      Task {
        do {
          try await AudioImportService.prepareAudio(from: sourceURL, to: destinationURL)
          analyze(url: destinationURL, takeID: takeID, source: source)
        } catch {
          try? FileManager.default.removeItem(at: destinationURL)
          discardPendingStandaloneIfEmpty()
          presentError(
            title: "Import failed",
            error: error,
            fallback: "Couldn’t prepare this clip. Try another audio or video file.")
          isAnalyzing = false
        }
      }
    } catch {
      discardPendingStandaloneIfEmpty()
      presentError(
        title: "Import failed",
        message: "Couldn’t create a local file for this import.")
    }
  }
}
