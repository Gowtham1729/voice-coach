import AVFoundation
import Foundation
import VoiceCoachCore
import VoiceCoachSession

extension AppModel {
  func captureMimicReferencePressed(fromMenuBar: Bool = false) {
    guard !mimicIsPreparing, !isRecording, !isAnalyzing, !isRequestingPermission,
      mimicPhase == .ready, !hasPendingMimicWork
    else { return }
    if isCapturingMimicReference {
      finishMimicReferenceCapture()
      return
    }
    beginMimicReferenceCapture(fromMenuBar: fromMenuBar)
  }

  private func beginMimicReferenceCapture(fromMenuBar: Bool) {
    guard requireWritableLibrary() else { return }
    cancelMimicPreparation()

    let id = UUID()
    captureWasSilent = false
    guard
      let staged = try? stageClip(
        id, source: .systemAudio, name: "\(HostDevice.name) Audio",
        fileName: "voice-coach-mimic-system-\(id).wav")
    else {
      presentCaptureError(
        title: "Capture failed", message: "Check the space left on this \(HostDevice.name).")
      return
    }
    mimicPreparationID = id
    mimicReferenceCaptureURL = staged
    hasMenuBarReference = fromMenuBar
    isRequestingPermission = true
    clearError()
    toastMessage = nil
    systemAudioCapture.requestStart(url: staged) {
      [weak self, capture = systemAudioCapture] result in
      // A cancelled request no longer owns `mimicPreparationID`. Tear its tap down
      // unless a newer capture has since taken over the shared service.
      guard let self, self.mimicPreparationID == id else {
        if self?.mimicReferenceCaptureURL == nil { capture.stop() }
        self?.removeStagedClip(at: staged)
        return
      }
      self.isRequestingPermission = false
      switch result {
      case .success:
        self.mimicReferenceCaptureStartedAt = Date()
        self.mimicReferenceCaptureElapsed = 0
        self.mimicReferenceCaptureLevel = -80
        self.isCapturingMimicReference = true
        self.startMimicReferenceCaptureTimer()
        self.captureStatus.begin(id) { [weak self] in self?.stopCapture(id) }
      case .failure(let error):
        self.removeStagedClip(at: staged)
        self.mimicReferenceCaptureURL = nil
        self.hasMenuBarReference = false
        self.mimicPreparationID = nil
        if case SystemAudioCaptureError.cancelled = error { return }
        self.presentCaptureError(
          title: "Capture failed", error: error,
          fallback: "Couldn’t capture \(HostDevice.name) audio.")
      }
    }
  }

  /// Ends this recording and keeps its sound. Does nothing once it ended, so a second tap or an old
  /// button can't start or end another one.
  func stopCapture(_ id: UUID?) {
    guard isCapturingMimicReference, id == mimicPreparationID else { return }
    finishMimicReferenceCapture()
  }

  func finishMimicReferenceCapture() {
    let elapsedCapture = systemAudioCapture.capturedDuration ?? mimicReferenceCaptureElapsed
    let heardAudio = systemAudioCapture.heardAudio
    let url = mimicReferenceCaptureURL
    let id = mimicPreparationID

    systemAudioCapture.stop()
    captureStatus.end()
    stopMimicReferenceCaptureTimer()
    isCapturingMimicReference = false
    mimicReferenceCaptureURL = nil
    mimicReferenceCaptureStartedAt = nil

    guard let url, let id else {
      hasMenuBarReference = false
      clearMimicReferenceCaptureMeters()
      return
    }

    if !heardAudio {
      captureWasSilent = true
      failMimicReferenceCapture(
        url: url,
        message: SystemAudioCaptureError.permissionOrSilent.errorDescription
          ?? "Play audio on this \(HostDevice.name), then capture again."
      )
      return
    }
    if elapsedCapture < Self.minimumCaptureDuration {
      failMimicReferenceCapture(
        url: url,
        message: "Capture a little longer and try again."
      )
      return
    }

    noteClipIsReady(at: url)
    presentMimicDraft(
      id: id, url: url, sourceName: "\(HostDevice.name) Audio", source: .systemAudio)
    #if os(iOS)
      navigate(to: .mimicStart)
    #endif
  }

  private func failMimicReferenceCapture(url: URL, message: String) {
    hasMenuBarReference = false
    removeStagedClip(at: url)
    presentCaptureError(title: "Capture failed", message: message)
    clearMimicReferenceCaptureMeters()
    mimicPreparationID = nil
  }

  func clearMimicReferenceCaptureMeters() {
    mimicReferenceCaptureElapsed = 0
    mimicReferenceCaptureLevel = -80
  }

  func startMimicReferenceCaptureTimer() {
    stopMimicReferenceCaptureTimer()
    let timer = Timer(timeInterval: 0.05, repeats: true) {
      [weak self] _ in
      Task { @MainActor in self?.tickMimicReferenceCapture() }
    }
    mimicReferenceCaptureTimer = timer
    RunLoop.main.add(timer, forMode: .common)
  }

  /// One timer tick: refresh the meters and stop automatically at 90 seconds.
  func tickMimicReferenceCapture() {
    guard isCapturingMimicReference else { return }
    mimicReferenceCaptureElapsed =
      systemAudioCapture.capturedDuration
      ?? Date().timeIntervalSince(mimicReferenceCaptureStartedAt ?? Date())
    mimicReferenceCaptureLevel = Double(systemAudioCapture.peakLevel())
    captureStatus.update(recorded: mimicReferenceCaptureElapsed)
    if mimicReferenceCaptureElapsed >= 90 { finishMimicReferenceCapture() }
  }

  func stopMimicReferenceCaptureTimer() {
    mimicReferenceCaptureTimer?.invalidate()
    mimicReferenceCaptureTimer = nil
  }

  /// Opens a clip before creating any library entry. On iPhone it can be cut right away, and the
  /// task goes on to look for phrases in it. The Mac app looks for them first.
  @discardableResult
  func presentMimicDraft(
    id: UUID, url: URL, sourceName: String, source: TakeSource,
    transcription: TranscriptionResult? = nil
  ) -> Task<Void, Never> {
    mimicIsPreparing = true
    clearError()
    let task = Task {
      await openMimicDraft(
        id: id, url: url, sourceName: sourceName, source: source, transcription: transcription)
      #if os(iOS)
        await findPhrases(in: id)
      #endif
    }
    mimicPreparationTask = task
    return task
  }

  private func openMimicDraft(
    id: UUID, url: URL, sourceName: String, source: TakeSource,
    transcription: TranscriptionResult?
  ) async {
    let locale = newSessionTranscriptionLocale
    defer {
      if mimicPreparationID == id {
        mimicIsPreparing = false
        mimicIsFindingPhrases = false
        clearMimicReferenceCaptureMeters()
      }
    }
    do {
      let overview = try await Task.detached(priority: .userInitiated) {
        try AudioImportService.waveform(from: url)
      }.value
      guard mimicPreparationID == id else {
        abandonStagedClip(at: url)
        return
      }
      guard overview.duration >= PracticeClipSelection.minimumDuration else {
        removeStagedClip(at: url)
        let fromMenuBar = hasMenuBarReference
        hasMenuBarReference = false
        mimicIsPreparing = false
        mimicIsFindingPhrases = false
        mimicPreparationTask = nil
        mimicPreparationID = nil
        clearMimicReferenceCaptureMeters()
        let message = "Use a clip of at least one second."
        if fromMenuBar {
          presentCaptureError(title: "Clip too short", message: message)
        } else {
          presentError(title: "Clip too short", message: message)
        }
        return
      }
      guard overview.peaks.contains(where: { $0 > 1e-4 }) else {
        removeStagedClip(at: url)
        throw AnalysisError.silentRecording
      }
      noteClipIsReady(at: url)
      #if os(iOS)
        let recognized = transcription
        noteClipTranscription(recognized, at: url)
      #else
        var recognized = transcription
        if recognized == nil {
          mimicIsFindingPhrases = true
          // Valid audio remains available for manual selection if speech recognition fails.
          let outcome = try? await transcribeForAnalysis(
            url: url, engine: transcriptionEngine, locale: locale)
          recognized = outcome?.transcription
          try Task.checkCancellation()
          guard mimicPreparationID == id else {
            abandonStagedClip(at: url)
            return
          }
          if let notice = outcome?.notice { transcriptionNotice = notice }
        }
      #endif
      mimicDraft = MimicReferenceDraft(
        id: id,
        url: url,
        sourceName: sourceName,
        duration: overview.duration,
        peaks: overview.peaks,
        source: source, transcription: recognized,
        transcriptionLocaleIdentifier: recognized?.localeIdentifier ?? locale?.identifier
      )
    } catch {
      abandonStagedClip(at: url)
      if mimicPreparationID == id {
        let fromMenuBar = hasMenuBarReference
        hasMenuBarReference = false
        mimicIsPreparing = false
        mimicIsFindingPhrases = false
        mimicPreparationTask = nil
        mimicPreparationID = nil
        clearMimicReferenceCaptureMeters()
        if !(error is CancellationError) {
          let title = "Couldn’t set up the reference"
          let fallback = "Ichido couldn’t read the audio. Try another clip."
          if fromMenuBar {
            presentCaptureError(title: title, error: error, fallback: fallback)
          } else {
            presentError(title: title, error: error, fallback: fallback)
          }
        }
      }
    }
  }
}
