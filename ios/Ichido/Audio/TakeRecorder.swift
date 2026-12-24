import AVFoundation
import Foundation
import Observation
import UIKit
import VoiceCoachCore
import VoiceCoachSession

/// What Record take is asked to do. Fixed when the button is tapped.
struct TakeRequest {
  var sessionID: UUID
  var newPractice: NewPractice?
  var start: PracticeStart = .direct
  var reference: SoundClip?
  var target: TargetFocus?
  var lineRevision: String?
}

/// How asking for the microphone went. Tests replace it.
struct MicrophoneAccess {
  enum Status { case granted, denied, undetermined }
  var status: @MainActor () -> Status
  var request: @MainActor () async -> Bool

  static let system = MicrophoneAccess(
    status: {
      switch AVAudioApplication.shared.recordPermission {
      case .granted: .granted
      case .undetermined: .undetermined
      default: .denied
      }
    },
    request: { await AVAudioApplication.requestRecordPermission() })
}

/// Takes one recording from the tap on Record take to a saved take: lead-in, countdown, microphone,
/// Stop and saving. Every way out returns to `.ready`, and nothing starts again by itself.
@MainActor
@Observable
final class TakeRecorder {
  enum Phase: Equatable {
    case ready
    /// Listen & Repeat plays the whole reference first.
    case listening
    case countdown(Int)
    /// The microphone was asked for and hasn't delivered sound yet.
    case starting
    case recording
    case saving
  }

  static let maximumDuration: TimeInterval = 90
  static let minimumDuration = AppModel.minimumCaptureDuration

  private(set) var phase = Phase.ready
  private(set) var request: TakeRequest?
  private(set) var elapsed: TimeInterval = 0
  /// One loudness value from 0 to 1 for each twentieth of a second.
  private(set) var levels: [Float] = []
  private(set) var isTooLoud = false
  private(set) var inputName = ""
  /// Recordings that still need saving, oldest first.
  private(set) var drafts: [TakeDraft] = []
  private(set) var needsRecoveryRetry = false
  /// Set when saving failed, so the app can show the draft.
  var failedDraftID: UUID?
  /// Set when Retry saving failed too.
  private(set) var retriedDraftID: UUID?
  private(set) var microphoneIsDenied = false
  private(set) var usesHeadphones = false
  /// A short explanation in Practice after an attempt that saved nothing.
  var message: String? { didSet { if let message { announce(message) } } }
  /// The take that was just saved, once.
  var savedTakeID: UUID?

  @ObservationIgnored private let model: AppModel
  @ObservationIgnored private let player: SoundPlayer
  @ObservationIgnored private let store: TakeDrafts
  @ObservationIgnored private let access: MicrophoneAccess
  @ObservationIgnored private let second: Duration
  @ObservationIgnored private var draft: TakeDraft?
  @ObservationIgnored private var run: Task<Void, Never>?
  @ObservationIgnored private var timer: Timer?
  @ObservationIgnored private var loudUntil: TimeInterval = 0
  @ObservationIgnored private var isRequestingAccess = false

  init(
    model: AppModel, player: SoundPlayer, access: MicrophoneAccess = .system,
    second: Duration = .seconds(1)
  ) {
    self.model = model
    self.player = player
    self.access = access
    self.second = second
    store = TakeDrafts(storageRoot: model.storageLocation)
    let stop: () -> Void = { [weak self] in self?.systemStopped() }
    model.recorder.onSystemStop = stop
    model.recorder.onRecordingInterrupted = stop
    // Without a readable library a draft can't be matched to it, so nothing is touched.
    recoverDrafts()
    refreshAccess()
    usesHeadphones = model.recorder.usesHeadphones
    NotificationCenter.default.addObserver(
      forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        self.usesHeadphones = self.model.recorder.usesHeadphones
        self.inputName = self.model.recorder.inputName
      }
    }
  }

  func recoverDrafts() {
    guard phase == .ready, !model.libraryLoadFailed else { return }
    let recovery = store.recoverAll()
    needsRecoveryRetry = recovery.needsRetry
    for draft in recovery.drafts {
      if model.sessions.contains(where: { $0.takes.contains { $0.id == draft.id } }) {
        store.remove(draft.id)
      } else if !drafts.contains(where: { $0.id == draft.id }) {
        drafts.append(draft)
      }
    }
    drafts.sort { $0.createdAt < $1.createdAt }
  }

  var isBusy: Bool { phase != .ready }
  /// Leaving now would lose what is being said.
  var isLive: Bool { phase == .recording }
  func draft(for sessionID: UUID) -> TakeDraft? { drafts.first { $0.sessionID == sessionID } }
  func canRecover(_ draft: TakeDraft) -> Bool { store.canRecover(draft.id) }
  func hasAudio(_ draft: TakeDraft) -> Bool { store.hasAudio(draft.id) }
  func audioURL(_ draft: TakeDraft) -> URL { store.audioURL(draft.id) }
  func refreshAccess() { microphoneIsDenied = access.status() == .denied }

  // MARK: - Starting

  func record(_ request: TakeRequest) {
    guard phase == .ready, !isRequestingAccess, model.canRecordTake,
      model.requireWritableLibrary(), draft(for: request.sessionID) == nil
    else { return }
    player.stop()
    message = nil
    switch access.status() {
    case .denied: microphoneIsDenied = true
    case .undetermined:
      // Allowing the microphone doesn't start it. The person taps Record take again when ready.
      isRequestingAccess = true
      Task {
        microphoneIsDenied = !(await access.request())
        isRequestingAccess = false
      }
    case .granted:
      if request.start != .direct, let reference = request.reference,
        !FileManager.default.fileExists(atPath: reference.url.path)
      {
        message = "The reference audio is missing. Your recordings are still here."
        return
      }
      self.request = request
      player.keepsSession = true
      switch request.start {
      case .listenAndRepeat: listen(request)
      case .speakAlong: countDown()
      case .direct: startMicrophone()
      }
    }
  }

  private func listen(_ request: TakeRequest) {
    guard let reference = request.reference else { return startMicrophone() }
    phase = .listening
    player.play([SoundItem(clip: reference)], label: "lead-in") { [weak self] completed in
      guard let self, phase == .listening else { return }
      if completed { return countDown() }
      let failed = player.failed
      cancel()
      if failed { message = "The reference couldn’t be played. Nothing was recorded." }
    }
  }

  /// Skips this playback once. The two seconds to get ready stay.
  func skipToCountdown() {
    guard phase == .listening else { return }
    phase = .countdown(2)
    player.stop()
    countDown()
  }

  private func countDown() {
    phase = .countdown(2)
    run = Task { [weak self, second] in
      for number in [2, 1] {
        guard let self, !Task.isCancelled else { return }
        phase = .countdown(number)
        announce("\(number)")
        try? await Task.sleep(for: second)
      }
      guard let self, !Task.isCancelled else { return }
      startMicrophone()
    }
  }

  private func startMicrophone() {
    guard let request else { return }
    phase = .starting
    let draft = TakeDraft(
      id: UUID(), sessionID: request.sessionID, createdAt: Date(),
      newPractice: request.newPractice, lineRevision: request.lineRevision,
      style: request.start.style, target: request.target,
      localeIdentifier: model.localeForTake(in: request.sessionID)?.identifier)
    self.draft = draft
    run = Task { [weak self] in
      // Lets "Starting…" appear before the audio system blocks for a moment.
      try? await Task.sleep(for: .milliseconds(30))
      guard let self, !Task.isCancelled else { return }
      do {
        try store.write(draft)
        try model.recorder.start(
          url: store.audioURL(draft.id), alongPlayback: request.start == .speakAlong)
        try await waitForSound()
      } catch {
        guard !Task.isCancelled else { return }
        abandon()
        message = AppModel.userFacingMessage(
          error, fallback: "Recording couldn’t start. Check the space left on this iPhone.")
        return
      }
      guard !Task.isCancelled else { return }
      beginLive(request)
    }
  }

  private func waitForSound() async throws {
    let deadline = ContinuousClock.now + .seconds(4)
    while let captured = model.recorder.recordedTime, captured <= 0 {
      if ContinuousClock.now > deadline { throw RecorderError.couldNotStart }
      try await Task.sleep(for: .milliseconds(10))
    }
  }

  private func beginLive(_ request: TakeRequest) {
    elapsed = 0
    levels = []
    isTooLoud = false
    loudUntil = 0
    inputName = model.recorder.inputName
    phase = .recording
    model.isRecording = true
    UIApplication.shared.isIdleTimerDisabled = true
    // Felt, not spoken: a voice now would end up in the take.
    UINotificationFeedbackGenerator().notificationOccurred(.success)
    startTimer()
    if request.start == .speakAlong, let reference = request.reference {
      player.play([SoundItem(clip: reference)], label: SoundPlayer.alongLabel)
      // Speaking along to silence isn't what was asked for.
      if player.failed {
        abandon()
        message = "The reference couldn’t be played. Nothing was recorded."
      }
    }
  }

  private func startTimer() {
    let started = Date()
    let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, self.phase == .recording else { return }
        self.tick(elapsed: self.model.recorder.recordedTime ?? Date().timeIntervalSince(started))
      }
    }
    self.timer = timer
    RunLoop.main.add(timer, forMode: .common)
  }

  func tick(elapsed: TimeInterval) {
    // A recorder that stopped by itself reports 0, before it says that it stopped.
    self.elapsed = max(self.elapsed, elapsed)
    let peak = model.recorder.peakLevel()
    levels.append(max(0, min(1, (peak + 50) / 50)))
    if peak > -1 { loudUntil = elapsed + 2 }
    if isTooLoud != (elapsed < loudUntil) { isTooLoud = elapsed < loudUntil }
    if elapsed >= Self.maximumDuration { stop() }
  }

  // MARK: - Ending

  /// Before the microphone is live. Late callbacks find a cancelled task and do nothing.
  func cancel() {
    switch phase {
    case .listening, .countdown, .starting: abandon()
    default: break
    }
  }

  func discard() {
    guard phase == .recording else { return }
    abandon()
  }

  func stop() { finish(partial: false) }

  /// A call, an unplugged headset or leaving the app. Usable audio is kept as a partial take.
  func systemStopped() {
    switch phase {
    case .recording: finish(partial: true)
    case .listening, .countdown, .starting:
      abandon()
      message = "The recording didn’t start because something interrupted it. Try again."
    case .ready, .saving: player.stop()
    }
  }

  private func finish(partial: Bool) {
    guard phase == .recording, var draft else { return }
    closeMicrophone()
    guard elapsed >= Self.minimumDuration else {
      abandon()
      message =
        partial
        ? "The recording stopped too soon. Nothing was saved."
        : "That was too short. Nothing was saved."
      return
    }
    phase = .saving
    model.isAnalyzing = true
    draft.isPartial = partial
    try? store.write(draft)
    drafts.append(draft)
    announce("Saving")
    Task { await save(draft) }
  }

  private func announce(_ text: String) {
    UIAccessibility.post(notification: .announcement, argument: text)
  }

  private func closeMicrophone() {
    run?.cancel()
    run = nil
    timer?.invalidate()
    timer = nil
    model.recorder.stop()
    player.stop()
    model.isRecording = false
    UIApplication.shared.isIdleTimerDisabled = false
  }

  /// Back to ready with nothing kept from this attempt.
  private func abandon() {
    // First, so the player's stop isn't read as the end of the lead-in.
    phase = .ready
    closeMicrophone()
    if let draft { store.remove(draft.id) }
    reset()
  }

  private func reset() {
    phase = .ready
    draft = nil
    request = nil
    model.isAnalyzing = false
    player.keepsSession = false
    player.releaseSoon()
  }

  // MARK: - Saving

  func retry(_ draft: TakeDraft) async {
    guard phase == .ready, model.canRecordTake, drafts.contains(where: { $0.id == draft.id })
    else { return }
    // The draft's file goes away once it is saved.
    player.stop()
    phase = .saving
    model.isAnalyzing = true
    await save(draft)
    if drafts.contains(where: { $0.id == draft.id }) { retriedDraftID = draft.id }
  }

  func discard(_ draft: TakeDraft) {
    guard phase == .ready else { return }
    player.stop()
    model.removeCopy(of: draft)
    store.remove(draft.id)
    drafts.removeAll { $0.id == draft.id }
  }

  func discardDrafts(in sessionID: UUID) {
    drafts.filter { $0.sessionID == sessionID }.forEach(discard)
  }

  private func save(_ draft: TakeDraft) async {
    let result = await model.saveTake(draft, recording: store.audioURL(draft.id))
    switch result {
    case .saved:
      LineDraft.clearIfSaved(draft)
      store.remove(draft.id)
      drafts.removeAll { $0.id == draft.id }
      savedTakeID = draft.id
      // Another practice may still have a take to save.
      if failedDraftID == draft.id { failedDraftID = nil }
    case .rejected(let reason):
      store.remove(draft.id)
      drafts.removeAll { $0.id == draft.id }
      message = reason
    case .failed:
      failedDraftID = draft.id
      announce("Recording not saved")
    }
    reset()
  }
}
