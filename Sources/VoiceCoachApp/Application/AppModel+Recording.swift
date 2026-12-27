import AVFoundation
import Foundation
import VoiceCoachCore
import VoiceCoachSession

extension AppModel {
  func requestPermissionAndRecord() {
    guard !isRecording, !isAnalyzing, !isRequestingPermission, !isCapturingMimicReference,
      !mimicIsPreparing, !hasMenuBarReference, requireWritableLibrary()
    else { return }
    if selectedSessionID == nil {
      prepareStandaloneCapture()
    }
    guard selectedSessionID != nil else { return }
    switch AVCaptureDevice.authorizationStatus(for: .audio) {
    case .authorized: beginRecording()
    case .notDetermined:
      isRequestingPermission = true
      AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
        Task { @MainActor in
          guard let self else { return }
          self.isRequestingPermission = false
          if granted {
            self.beginRecording()
          } else {
            self.discardPendingStandaloneIfEmpty()
            self.presentError(
              title: "Microphone Access Needed",
              message: RecorderError.microphoneDenied.errorDescription
                ?? "Turn on Ichido in System Settings → Privacy & Security → Microphone.")
          }
        }
      }
    default:
      discardPendingStandaloneIfEmpty()
      presentError(
        title: "Microphone Access Needed",
        message: RecorderError.microphoneDenied.errorDescription
          ?? "Turn on Ichido in System Settings → Privacy & Security → Microphone.")
    }
  }

  func prepareStandaloneCapture() {
    discardPendingStandaloneIfEmpty()
    let id = UUID()
    pendingCaptureIsNewSession = true
    selectedSessionID = id
    do {
      _ = try store.takeDirectory(sessionID: id)
    } catch {
      pendingCaptureIsNewSession = false
      selectedSessionID = nil
      presentError(
        title: "Recording failed",
        message: "Couldn’t create a local file for this recording.")
    }
  }

  func discardPendingStandaloneIfEmpty() {
    guard pendingCaptureIsNewSession, let id = selectedSessionID,
      !sessions.contains(where: { $0.id == id })
    else {
      pendingCaptureIsNewSession = false
      pendingImportSourceURL = nil
      pendingPrompt = nil
      return
    }
    try? store.deleteSessionData(sessionID: id)
    pendingCaptureIsNewSession = false
    pendingImportSourceURL = nil
    pendingPrompt = nil
    if selectedSessionID == id { selectedSessionID = nil }
  }

  func beginRecording() {
    guard let sessionID = selectedSessionID else { return }
    guard !isRecording, !isCapturingMimicReference, !hasMenuBarReference else { return }
    if !mimicAlong {
      recorder.stopPlayback()
      isPlaying = false
    }
    do {
      let takeID = UUID()
      let url = try store.recordingURL(sessionID: sessionID, takeID: takeID)
      try recorder.start(url: url, alongPlayback: mimicAlong)
      recordingURL = url
      recordingTakeID = takeID
      startedAt = Date()
      elapsed = 0
      liveLevel = -80
      isRecording = true
      if sessions.first(where: { $0.id == sessionID })?.mode == .mimic {
        mimicPhase = .recording
      }
      isAnalyzing = false
      clearError()
      toastMessage = nil
      transcriptionNotice = nil
      startTimer()
      if mimicAlong, let reference = selectedSession?.mimicReference {
        do {
          recorder.playbackVolume = Float(mimicReferenceVolume)
          try recorder.play(url: reference.take.audioURL)
          mimicPlaybackEnd = nil
          mimicPlaybackSource = .reference
          isPlaying = true
          startPlaybackTimer()
        } catch {
          recorder.stop()
          timer?.invalidate()
          timer = nil
          isRecording = false
          mimicPhase = .ready
          presentError(
            title: "Playback failed",
            message: "Couldn’t play the reference while recording.")
          if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
          recordingURL = nil
          recordingTakeID = nil
        }
      }
    } catch {
      discardPendingStandaloneIfEmpty()
      presentError(
        title: "Recording failed",
        error: error,
        fallback: "Couldn’t start recording. Check that a microphone is connected.")
    }
  }

  func stopRecording() {
    guard isRecording else { return }
    mimicCountInTask?.cancel()
    let wasMimic = selectedSession?.mode == .mimic
    if wasMimic {
      recorder.stopPlayback()
      stopPlaybackTimer()
      isPlaying = false
      mimicAlong = false
    }
    recorder.stop()
    timer?.invalidate()
    timer = nil
    isRecording = false
    if wasMimic { mimicPhase = .analyzing }
    guard elapsed >= Self.minimumCaptureDuration, let url = recordingURL,
      let takeID = recordingTakeID
    else {
      presentError(
        title: "Recording too short",
        message: "Record a little longer and try again.")
      if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
      recordingURL = nil
      recordingTakeID = nil
      mimicPhase = .ready
      discardPendingStandaloneIfEmpty()
      return
    }
    analyze(url: url, takeID: takeID)
  }

  /// Stops and throws the recording away. Nothing is saved and earlier takes stay.
  func discardRecording() {
    guard isRecording else { return }
    mimicCountInTask?.cancel()
    recorder.stopPlayback()
    stopPlaybackTimer()
    isPlaying = false
    playbackTime = 0
    mimicAlong = false
    recorder.stop()
    timer?.invalidate()
    timer = nil
    isRecording = false
    mimicPhase = .ready
    if let recordingURL { try? FileManager.default.removeItem(at: recordingURL) }
    recordingURL = nil
    recordingTakeID = nil
    discardPendingStandaloneIfEmpty()
  }

  // MARK: - Recording analysis

  @discardableResult
  func analyze(url: URL, takeID: UUID, source: TakeSource = .recorded) -> Task<Void, Never> {
    isAnalyzing = true
    let preferredEngine = transcriptionEngine
    let captureSessionID = selectedSessionID
    let locale =
      sessions.first(where: { $0.id == captureSessionID })?.transcriptionLocaleIdentifier
      .map(Locale.init(identifier:))
      ?? newSessionTranscriptionLocale
    let captureIsNewSession = pendingCaptureIsNewSession
    let captureImportURL = pendingImportSourceURL
    return Task {
      do {
        let acoustic = try await Task.detached(priority: .userInitiated) {
          // A recording that can't be trimmed is still worth keeping whole.
          if source == .recorded { try? AudioImportService.trimSilentEdges(of: url) }
          return try AudioAnalyzer().analyze(url: url)
        }.value
        try RecordingValidation.validateAudio(acoustic)

        let (transcription, notice) = try await transcribeForAnalysis(
          url: url, engine: preferredEngine, locale: locale)
        let words =
          transcription.map {
            WordAcousticAnalyzer().analyze(transcription: $0, result: acoustic)
          } ?? []

        let take = PracticeSession(
          id: takeID,
          audioURL: url,
          source: source,
          result: acoustic,
          transcription: transcription,
          words: words
        )

        finishAnalyzeCleanup()
        if let captureSessionID {
          append(take, toSessionID: captureSessionID, localeIdentifier: locale?.identifier)
        }
        transcriptionNotice = notice
        #if os(macOS)
          // The iPhone app shows the notice on the page, so a take never ends in an alert.
          if transcription == nil, let notice,
            sessions.contains(where: { session in session.takes.contains { $0.id == takeID } })
          {
            presentError(
              title: "Transcription failed",
              message: "Your audio was saved. \(notice)")
          }
        #endif
        maybeScheduleSmartTitleAfterStandaloneSave(
          captureIsNewSession: captureIsNewSession,
          captureImportURL: captureImportURL,
          captureSessionID: captureSessionID,
          source: source,
          take: take,
          transcript: transcription?.text
        )
      } catch AnalysisError.emptyRecording, AnalysisError.silentRecording {
        rejectRecording(
          url: url, takeID: takeID, sessionID: captureSessionID,
          title: "No Audio Detected",
          message: "No audio detected. Check your microphone or audio source and try again.")
      } catch TranscriptionError.noSpeechRecognized {
        rejectRecording(
          url: url, takeID: takeID, sessionID: captureSessionID,
          title: "No Speech Recognized",
          message: "No speech recognized. Try recording again.")
      } catch {
        presentError(
          title: "Analysis failed",
          error: error,
          fallback: "Couldn’t analyze this recording. Try again.")
        if sessions.first(where: { $0.id == captureSessionID })?.mode == .mimic {
          pendingMimicAudio = (url, takeID)
          pendingMimicSessionID = captureSessionID
        } else {
          // Rejected captures leave no library entry and no temporary audio.
          try? FileManager.default.removeItem(at: url)
          if selectedSessionID == captureSessionID { discardPendingStandaloneIfEmpty() }
        }
        finishAnalyzeCleanup()
      }
    }
  }

  /// Empty recognition rejects the take; technical failures keep its audio usable.
  func transcribeForAnalysis(
    url: URL, engine: TranscriptionEnginePreference, locale: Locale? = nil
  ) async throws -> (transcription: TranscriptionResult?, notice: String?) {
    let outcome: TranscriptionOutcome
    do {
      outcome = try await transcribe(url, engine, locale)
    } catch TranscriptionError.noSpeechRecognized {
      throw TranscriptionError.noSpeechRecognized
    } catch {
      return (nil, Self.userFacingMessage(error, fallback: "Transcription failed."))
    }
    try RecordingValidation.validateTranscription(outcome.result)
    return (outcome.result, outcome.notice)
  }

  private func rejectRecording(
    url: URL, takeID: UUID, sessionID: UUID?, title: String, message: String
  ) {
    try? FileManager.default.removeItem(at: url)
    if pendingMimicAudio?.id == takeID {
      pendingMimicAudio = nil
      pendingMimicSessionID = nil
    }
    if selectedSessionID == sessionID { discardPendingStandaloneIfEmpty() }
    finishAnalyzeCleanup()
    toastMessage = nil
    transcriptionNotice = nil
    presentError(title: title, message: message)
  }

  private func finishAnalyzeCleanup() {
    isAnalyzing = false
    mimicPhase = .ready
    recordingURL = nil
    recordingTakeID = nil
  }

  private func maybeScheduleSmartTitleAfterStandaloneSave(
    captureIsNewSession: Bool,
    captureImportURL: URL?,
    captureSessionID: UUID?,
    source: TakeSource,
    take: PracticeSession,
    transcript: String?
  ) {
    let isMicStandalone = captureIsNewSession && captureImportURL == nil && source == .recorded
    guard isMicStandalone,
      let sessionID = captureSessionID,
      let text = transcript
    else { return }

    let fallbackName = RecordingTitle.make(date: take.createdAt)
    guard sessions.first(where: { $0.id == sessionID })?.name == fallbackName else { return }
    scheduleDeferredSmartTitle(
      sessionID: sessionID,
      fallbackName: fallbackName,
      transcript: text
    )
  }

  /// Fire-and-forget naming after the take/Mimic UI is already interactive.
  func scheduleDeferredSmartTitle(
    sessionID: UUID,
    fallbackName: String,
    transcript: String
  ) {
    guard AutoTitlePreference.isEnabled else { return }
    guard SmartTitleRules.transcriptPassesGates(transcript) else { return }

    isSuggestingTitle = true
    Task.detached(priority: .utility) { [weak self] in
      try? await Task.sleep(for: .milliseconds(150))
      let suggested = await SmartTitleGenerator.suggestTitle(from: transcript)
      await self?.finishDeferredSmartTitle(
        sessionID: sessionID,
        fallbackName: fallbackName,
        suggested: suggested
      )
    }
  }

  private func finishDeferredSmartTitle(
    sessionID: UUID,
    fallbackName: String,
    suggested: String?
  ) {
    defer { isSuggestingTitle = false }
    #if os(iOS)
      guard AutoTitlePreference.isEnabled else { return }
    #endif
    guard let suggested,
      let index = sessions.firstIndex(where: { $0.id == sessionID }),
      sessions[index].name == fallbackName
    else { return }
    renameSession(sessionID, to: suggested)
  }

  func append(
    _ take: PracticeSession, toSessionID sessionID: UUID, localeIdentifier: String? = nil
  ) {
    if pendingCaptureIsNewSession, !sessions.contains(where: { $0.id == sessionID }) {
      appendStandalone(take, sessionID: sessionID, localeIdentifier: localeIdentifier)
      return
    }

    guard let index = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
    let isMimicSession = sessions[index].mode == .mimic
    let target = pendingRetryTarget.flatMap { pending -> TargetFocus? in
      guard pending.sessionID == sessionID,
        pending.style == (sessions[index].mimicStyle ?? .listenAndRepeat)
      else { return nil }
      return pending.target
    }
    let take = target.map {
      PracticeSession(
        id: take.id, createdAt: take.createdAt, audioURL: take.audioURL,
        source: take.source, result: take.result, transcription: take.transcription,
        words: take.words, savedTarget: $0)
    } ?? take
    let previousSessions = sessions
    if sessions[index].transcriptionLocaleIdentifier == nil {
      sessions[index].transcriptionLocaleIdentifier = localeIdentifier
    }
    var recordingsToReplace: [URL] = []
    if sessions[index].keepsRecordings || sessions[index].mode == .mimic {
      sessions[index].takes.append(take)
      if sessions[index].mode == .mimic {
        if sessions[index].mimicAttemptStyles == nil { sessions[index].mimicAttemptStyles = [:] }
        sessions[index].mimicAttemptStyles?[take.id] =
          sessions[index].mimicStyle ?? .listenAndRepeat
      }
    } else {
      recordingsToReplace = sessions[index].takes.map(\.audioURL)
      sessions[index].takes = [take]
    }
    sessions[index].updatedAt = Date()
    let previousSelectedSessionID = selectedSessionID
    let previousSelectedTakeID = selectedTakeID
    selectedSessionID = sessionID
    selectedTakeID = take.id
    sortSessions()
    guard persist(analysisTakeIDs: [take.id]) else {
      sessions = previousSessions
      selectedSessionID = previousSelectedSessionID
      selectedTakeID = previousSelectedTakeID
      if sessions.first(where: { $0.id == sessionID })?.mode == .mimic {
        pendingMimicTake = take
        pendingMimicSessionID = sessionID
        presentError(
          title: "Save failed",
          message: "The recording is still on this \(HostDevice.name). Try saving again.")
      }
      return
    }
    if target != nil { pendingRetryTarget = nil }
    if pendingMimicSessionID == sessionID {
      pendingMimicTake = nil
      pendingMimicAudio = nil
      pendingMimicSessionID = nil
    }
    for url in recordingsToReplace where url != take.audioURL {
      try? FileManager.default.removeItem(at: url)
    }
    toastMessage = saveToast(for: take.takeSource)
    if isMimicSession {
      lastUsedMimicID = sessionID
      mimicWorkspaceMode = .compare
      destination = .practice(sessionID)
    } else {
      destination = .take(sessionID, take.id)
    }
  }

  private func appendStandalone(
    _ take: PracticeSession, sessionID: UUID, localeIdentifier: String?
  ) {
    let name: String
    if let source = pendingImportSourceURL {
      name = PracticeNaming.cleaned(fileName: source.deletingPathExtension().lastPathComponent)
    } else if let line = pendingPrompt {
      name = String(line.prefix(80))
    } else {
      name = RecordingTitle.make(date: take.createdAt)
    }
    let session = CoachingSession(
      id: sessionID,
      name: name,
      mode: .general,
      prompt: pendingPrompt ?? "",
      keepsRecordings: true,
      takes: [take],
      transcriptionLocaleIdentifier: localeIdentifier
    )
    sessions.insert(session, at: 0)
    selectedTakeID = take.id
    pendingCaptureIsNewSession = false
    pendingImportSourceURL = nil
    pendingPrompt = nil
    sortSessions()
    guard persist(analysisTakeIDs: [take.id]) else {
      sessions.removeAll { $0.id == sessionID }
      selectedTakeID = nil
      presentError(
        title: "Save failed",
        message: "The recording is still on this \(HostDevice.name) but wasn’t added to the library.")
      return
    }
    toastMessage = saveToast(for: take.takeSource)
    destination = .take(sessionID, take.id)
  }

  func sortSessions() { sessions.sort { $0.updatedAt > $1.updatedAt } }

  private func saveToast(for source: TakeSource) -> String {
    switch source {
    case .recorded: "Recording saved"
    case .importedAudio, .importedVideo: "Import saved"
    case .systemAudio: "\(HostDevice.name) audio saved"
    }
  }

  /// Persists the thin session index. Pass take IDs whose analysis blobs changed;
  /// omit (default empty) for metadata-only updates such as rename or Mimic style.
  @discardableResult
  func persist(analysisTakeIDs: Set<UUID> = []) -> Bool {
    guard requireWritableLibrary() else { return false }
    do {
      try store.save(sessions, analysisTakeIDs: analysisTakeIDs)
      return true
    } catch {
      presentError(title: "Save failed", message: "Couldn’t update the library.")
      return false
    }
  }

  private func startTimer() {
    timer?.invalidate()
    let recordingTimer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
      Task { @MainActor in
        guard let self, self.isRecording else { return }
        self.elapsed = Date().timeIntervalSince(self.startedAt ?? Date())
        self.liveLevel = Double(self.recorder.peakLevel())
        if self.isRecording, self.elapsed >= 90 { self.stopRecording() }
      }
    }
    timer = recordingTimer
    RunLoop.main.add(recordingTimer, forMode: .common)
  }

  func startPlaybackTimer() {
    playbackTimer?.invalidate()
    let timer = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in
      Task { @MainActor [weak self] in
        guard let self, self.isPlaying else { return }
        self.playbackTime = self.recorder.currentTime
        if let end = self.mimicPlaybackEnd, self.playbackTime >= end {
          self.recorder.stopPlayback()
          self.finishMimicPlayback()
        }
      }
    }
    playbackTimer = timer
    // `.common` keeps the playhead moving while someone scrolls.
    RunLoop.main.add(timer, forMode: .common)
  }

  func stopPlaybackTimer() {
    playbackTimer?.invalidate()
    playbackTimer = nil
  }
}
