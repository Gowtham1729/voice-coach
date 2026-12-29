import AVFoundation
import Foundation
import OSLog
import VoiceCoachCore
import VoiceCoachSession

extension AppModel {
  func chooseMimicReference() {
    guard !mimicIsPreparing, !isRecording, !isAnalyzing, !isCapturingMimicReference,
      !isRequestingPermission, !hasMenuBarReference || destination == .mimicStart,
      requireWritableLibrary()
    else { return }
    #if os(macOS)
      guard
        let sourceURL = Platform.chooseMedia(
          title: "Choose a practice reference",
          message: "Import audio and choose phrases to practice.", prompt: "Use Clip")
      else { return }
      prepareMimicReference(from: sourceURL)
    #endif
  }

  /// Copies the clip, then looks for phrases in it. Shared by the Mac panel and the iPhone pickers.
  /// The task ends once `sourceURL` is no longer needed. There is none when nothing was started.
  /// `clipID` names the iPhone's working clip.
  @discardableResult
  func prepareMimicReference(from sourceURL: URL, clipID: UUID = UUID()) -> Task<Void, Never>? {
    guard !mimicIsPreparing, !isRecording, !isAnalyzing, !isRequestingPermission,
      requireWritableLibrary()
    else { return nil }
    cancelMimicPreparation()
    let id = UUID()
    mimicPreparationID = id
    mimicIsPreparing = true
    clearError()
    let name = PracticeNaming.cleaned(
      fileName: sourceURL.deletingPathExtension().lastPathComponent)
    let source = AudioImportService.source(for: sourceURL)
    let task = Task {
      var staged: URL?
      do {
        let url = try stageClip(
          clipID, source: source, name: name, fileName: "voice-coach-mimic-\(id).wav")
        staged = url
        try await AudioImportService.prepareAudio(from: sourceURL, to: url)
        guard mimicPreparationID == id else {
          removeStagedClip(at: url)
          return
        }
        presentMimicDraft(id: id, url: url, sourceName: name, source: source)
      } catch {
        if let staged { removeStagedClip(at: staged) }
        if mimicPreparationID == id {
          mimicIsPreparing = false
          mimicPreparationID = nil
          presentError(
            title: "Couldn’t set up the reference",
            error: error,
            fallback: "Ichido couldn’t read the audio. Try another clip.")
        }
      }
    }
    // Leaving stops reading a long video. Looking for phrases takes this place afterwards.
    mimicPreparationTask = task
    return task
  }

  func cancelMimicPreparation() {
    hasMenuBarReference = false
    mimicPreparationTask?.cancel()
    mimicPreparationTask = nil
    mimicIsFindingPhrases = false
    cancelSuggestedPracticeCreation()
    if let url = mimicReferenceCaptureURL {
      if isCapturingMimicReference { systemAudioCapture.stop() }
      // A capture still waiting on the system permission dialog returns to idle now.
      // Its late completion no longer matches `mimicPreparationID` and tears itself down.
      if !isCapturingMimicReference { isRequestingPermission = false }
      captureStatus.end()
      stopMimicReferenceCaptureTimer()
      removeStagedClip(at: url)
      isCapturingMimicReference = false
      mimicReferenceCaptureURL = nil
      mimicReferenceCaptureStartedAt = nil
      clearMimicReferenceCaptureMeters()
    }
    mimicPreparationID = nil
    mimicIsPreparing = false
    stopPlayback()
    if let url = mimicDraft?.url { removeStagedClip(at: url) }
    mimicDraft = nil
  }

  #if !os(iOS)
    // The Mac app keeps a clip only while its phrases are chosen. The iPhone app has its own
    // versions of these in `ios/Ichido/Create/AppModel+Clips.swift`.
    func stageClip(
      _ id: UUID, source: TakeSource, name: String, fileName: String
    ) throws -> URL {
      FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
    }

    func removeStagedClip(at url: URL) { try? FileManager.default.removeItem(at: url) }
    func abandonStagedClip(at url: URL) { removeStagedClip(at: url) }
    func noteClipIsReady(at url: URL) {}
    func noteClipTranscription(_ transcription: TranscriptionResult?, at url: URL) {}
    func noteClipIsBeingSaved(as practice: UUID, reference: UUID, at url: URL) throws {}
    func finishClip() { cancelMimicPreparation() }
  #endif

  func updateMimicStyle(_ style: MimicStyle) {
    guard !isRecording, !isAnalyzing, mimicPhase == .ready,
      let id = selectedSessionID, let index = sessions.firstIndex(where: { $0.id == id }),
      sessions[index].mode == .mimic
    else { return }
    let prior = sessions[index].mimicStyle
    sessions[index].mimicStyle = style
    if !persist() { sessions[index].mimicStyle = prior }
  }

  func startMimicPractice(skipReference: Bool = false) {
    guard !isRecording, !isPlaying, !isAnalyzing, !isRequestingPermission,
      !isCapturingMimicReference, !mimicIsPreparing, !hasMenuBarReference,
      mimicPhase == .ready, !hasPendingMimicWork,
      let reference = selectedSession?.mimicReference
    else { return }
    guard FileManager.default.fileExists(atPath: reference.take.audioURL.path) else {
      presentError(
        title: "Reference Missing",
        message: "Previous takes are still available in Analysis.")
      return
    }
    let begin: @MainActor () -> Void = { [weak self] in
      guard let self else { return }
      self.mimicWorkspaceMode = .practice
      if self.selectedSession?.mimicStyle == .speakAlong || skipReference {
        self.startMimicCountIn()
      } else {
        self.mimicShouldRecordAfterPlayback = true
        self.mimicPhase = .playingReference
        self.playMimicReference()
      }
    }
    switch AVCaptureDevice.authorizationStatus(for: .audio) {
    case .authorized: begin()
    case .notDetermined:
      isRequestingPermission = true
      AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
        Task { @MainActor in
          guard let self else { return }
          self.isRequestingPermission = false
          if granted {
            begin()
          } else {
            self.pendingRetryTarget = nil
            self.presentError(
              title: "Microphone Access Needed",
              message: RecorderError.microphoneDenied.errorDescription
                ?? "Turn on Ichido in System Settings → Privacy & Security → Microphone.")
          }
        }
      }
    default:
      pendingRetryTarget = nil
      presentError(
        title: "Microphone Access Needed",
        message: RecorderError.microphoneDenied.errorDescription
          ?? "Turn on Ichido in System Settings → Privacy & Security → Microphone.")
    }
  }

  func cancelMimicCountIn() {
    guard case .countIn = mimicPhase else { return }
    mimicCountInTask?.cancel()
    mimicPhase = .ready
    pendingRetryTarget = nil
  }

  private func startMimicCountIn() {
    mimicPhase = .countIn(2)
    mimicCountInTask?.cancel()
    mimicCountInTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(1))
      guard let self, !Task.isCancelled else { return }
      self.mimicPhase = .countIn(1)
      try? await Task.sleep(for: .seconds(1))
      guard !Task.isCancelled else { return }
      self.mimicAlong = self.selectedSession?.mimicStyle == .speakAlong
      self.beginRecording()
      if !self.isRecording { self.mimicPhase = .ready }
    }
  }

  func playMimicReference(range: ClosedRange<Double>? = nil) {
    guard let reference = selectedSession?.mimicReference, !isRecording else { return }
    let bounds = range ?? 0...reference.take.result.metrics.duration
    playMimicSegment(
      url: reference.take.audioURL, source: .reference, start: bounds.lowerBound,
      end: bounds.upperBound)
  }

  func playMimicDraft(start: Double, end: Double) {
    guard let mimicDraft, !mimicIsPreparing else { return }
    playMimicSegment(url: mimicDraft.url, source: .reference, start: start, end: end)
  }

  func playMimicAttempt(range: ClosedRange<Double>? = nil) {
    guard let take = selectedTake, !isRecording else { return }
    let bounds = range ?? 0...take.result.metrics.duration
    playMimicSegment(
      url: take.audioURL, source: .attempt, start: bounds.lowerBound, end: bounds.upperBound)
  }

  func replayBoth() {
    guard selectedSession?.mimicReference != nil, selectedTake != nil else { return }
    replayBothPendingAttempt = true
    playMimicReference()
  }

  func playFocusSegment(
    source: MimicPlaybackSource, range: ClosedRange<Double>,
    focusWordRange: ClosedRange<Double>
  ) {
    let take = source == .reference ? selectedSession?.mimicReference?.take : selectedTake
    guard let take else { return }
    let duration = take.result.metrics.duration
    let start = max(0, range.lowerBound - 0.150)
    let end = min(duration, range.upperBound + 0.150)
    guard end > start else { return }
    #if DEBUG
    if ProcessInfo.processInfo.environment["VOICECOACH_REPLAY_LOG"] == "1" {
      Logger(subsystem: "com.gowtham.voicecoach", category: "Replay").debug(
        "VOICECOACH_REPLAY source=\(String(describing: source), privacy: .public) played=\(start, privacy: .public)...\(end, privacy: .public) focus=\(focusWordRange.lowerBound, privacy: .public)...\(focusWordRange.upperBound, privacy: .public)")
    }
    #endif
    if source == .reference {
      playMimicReference(range: start...end)
    } else {
      playMimicAttempt(range: start...end)
    }
  }

  func playPreviousFocusSegment(takeID: UUID, range: ClosedRange<Double>) {
    guard let take = selectedSession?.takes.first(where: { $0.id == takeID }) else { return }
    let start = max(0, range.lowerBound - 0.150)
    let end = min(take.result.metrics.duration, range.upperBound + 0.150)
    guard end > start else { return }
    #if DEBUG
    if ProcessInfo.processInfo.environment["VOICECOACH_REPLAY_LOG"] == "1" {
      Logger(subsystem: "com.gowtham.voicecoach", category: "Replay").debug(
        "VOICECOACH_REPLAY source=previous played=\(start, privacy: .public)...\(end, privacy: .public) focus=\(range.lowerBound, privacy: .public)...\(range.upperBound, privacy: .public)")
    }
    #endif
    playMimicSegment(url: take.audioURL, source: .attempt, start: start, end: end)
  }

  func seekMimic(source: MimicPlaybackSource, to time: Double) {
    guard !isRecording, !isAnalyzing, mimicPhase == .ready else { return }
    let take = source == .reference ? selectedSession?.mimicReference?.take : selectedTake
    guard let take else { return }
    let duration = take.result.metrics.duration
    guard duration > 0 else { return }
    let start = min(max(0, time), max(0, duration - 0.05))
    playMimicSegment(url: take.audioURL, source: source, start: start, end: duration)
  }

  /// Plays the other recording from the same place in the sentence.
  func switchMimicPlayback(to source: MimicPlaybackSource, comparison: MimicComparison) {
    if isPlaying, source == mimicPlaybackSource { return }
    replayBothPendingAttempt = false
    let time =
      source == mimicPlaybackSource
      ? playbackTime
      : comparison.matchingTime(playbackTime, fromReference: source == .attempt)
    seekMimic(source: source, to: time)
  }

  func retryPendingMimicWork() {
    guard hasPendingMimicWork, !isAnalyzing, let sessionID = selectedSessionID else { return }
    if let pendingMimicTake {
      append(pendingMimicTake, toSessionID: sessionID)
    } else if let pendingMimicAudio {
      analyze(url: pendingMimicAudio.url, takeID: pendingMimicAudio.id)
    }
  }

  func revealPendingMimicAudio() {
    let url = pendingMimicTake?.audioURL ?? pendingMimicAudio?.url
    if let url { Platform.reveal(url) }
  }

  func stepMimicTake(by delta: Int) {
    guard let session = selectedSession, session.mode == .mimic,
      !isRecording, mimicPhase == .ready,
      let currentID = selectedTakeID ?? session.latestTake?.id,
      let current = session.takes.firstIndex(where: { $0.id == currentID }),
      session.takes.indices.contains(current + delta)
    else { return }
    selectTake(session.takes[current + delta].id)
  }

  func toggleMimicPlayback() {
    guard isMimicWorkspace, !isRecording else { return }
    if mimicPhase == .playingReference {
      stopPlayback()
      return
    }
    guard mimicPhase == .ready else { return }
    if mimicWorkspaceMode == .analysis {
      playCurrent()
      return
    }
    if isPlaying {
      pausePlayback()
      return
    }
    let source: MimicPlaybackSource =
      mimicWorkspaceMode == .compare ? mimicPlaybackSource : .reference
    let take = source == .reference ? selectedSession?.mimicReference?.take : selectedTake
    guard let take else { return }
    let start = source == mimicPlaybackSource ? playbackTime : 0
    if start <= 0 || start >= take.result.metrics.duration - 0.05 {
      seekMimic(source: source, to: 0)
      return
    }
    do {
      recorder.playbackVolume = source == .reference ? Float(mimicReferenceVolume) : 1
      try recorder.play(url: take.audioURL, from: start)
      mimicPlaybackSource = source
      mimicPlaybackEnd = mimicPlaybackEnd ?? take.result.metrics.duration
      isPlaying = true
      startPlaybackTimer()
    } catch {
      presentError(
        title: "Playback failed",
        message: "This clip couldn’t be played.")
    }
  }

  func playMimicSegment(
    url: URL, source: MimicPlaybackSource, start: Double, end: Double,
    continuesSoundListen: Bool = false
  ) {
    guard !isRecording, end > start else { return }
    if !continuesSoundListen { cancelSoundListen() }
    recorder.stopPlayback()
    stopPlaybackTimer()
    do {
      recorder.playbackVolume = source == .reference ? Float(mimicReferenceVolume) : 1
      try recorder.play(url: url, from: start)
      mimicPlaybackSource = source
      mimicPlaybackEnd = end
      isPlaying = true
      playbackTime = start
      startPlaybackTimer()
    } catch {
      mimicShouldRecordAfterPlayback = false
      mimicPhase = .ready
      presentError(
        title: "Playback failed",
        message: "This clip couldn’t be played.")
    }
  }

  func finishMimicPlayback() {
    stopPlaybackTimer()
    isPlaying = false
    playbackTime = 0
    mimicPlaybackEnd = nil
    if continueSoundListen() { return }
    if replayBothPendingAttempt {
      replayBothPendingAttempt = false
      playMimicAttempt()
      return
    }
    if mimicShouldRecordAfterPlayback {
      mimicShouldRecordAfterPlayback = false
      startMimicCountIn()
    } else if mimicAlong && isRecording {
      mimicCountInTask?.cancel()
      mimicCountInTask = Task { [weak self] in
        try? await Task.sleep(for: .seconds(1.5))
        guard let self, !Task.isCancelled, self.isRecording else { return }
        self.stopRecording()
      }
    } else if mimicPhase == .playingReference {
      mimicPhase = .ready
    }
  }
}
