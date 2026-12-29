import Combine
import Foundation
import VoiceCoachCore
import VoiceCoachSession

@MainActor
final class AppModel: ObservableObject {
  @Published var destination: AppDestination = .home {
    didSet {
      if destination == .mimicStart, oldValue != .mimicStart {
        destinationBeforeCreate = oldValue
      }
      switch destination {
      case .mimics: listFilter = .withReference
      case .library: if listFilter == .withReference { listFilter = .all }
      default: break
      }
    }
  }
  /// Which practices the list column shows. The list stays beside whatever is open.
  @Published var listFilter: PracticeListFilter = .all
  /// Where the New practice sheet was opened from, so Cancel can go back there.
  var destinationBeforeCreate: AppDestination = .home
  @Published var sessions: [CoachingSession] = []
  @Published var selectedSessionID: UUID? {
    didSet {
      if oldValue != selectedSessionID {
        pendingRetryTarget = nil
        scheduleSoundComparison()
      }
    }
  }
  @Published var selectedTakeID: UUID? {
    didSet {
      if oldValue != selectedTakeID {
        pendingRetryTarget = nil
        scheduleSoundComparison()
      }
    }
  }
  @Published var dismissedRetryCardTakeIDs: Set<UUID> = []
  @Published var skippedRetryCardTakeIDs: Set<UUID> = []
  @Published var pendingReplaceOnly: ReplaceOnlyPrompt?
  @Published var lastUsedMimicID: UUID?
  @Published var isRecording = false
  @Published var isCapturingMimicReference = false
  /// Tracks a pending reference started from the menu bar.
  @Published var hasMenuBarReference = false
  @Published var isAnalyzing = false
  @Published var isSuggestingTitle = false
  #if os(iOS)
    let suggestTitle: @Sendable (String) async -> String?
    var pendingTitles: [UUID: Task<Void, Never>] = [:]
  #endif
  @Published var isRequestingPermission = false
  /// The last capture of other apps' sound heard nothing, so there is no clip to open.
  @Published var captureWasSilent = false
  #if os(iOS)
    /// Full clips without a practice yet, oldest first. The one being clipped is among them.
    @Published var workingClips: [WorkingClip] = []
    /// The clip on screen in Choose a phrase. Not `mimicPreparationID`, which is new each time a
    /// clip is opened, so a cancelled run can't act on the next one.
    @Published var openClipID: UUID?
    /// Files from the share sheet. Nil for a library that must not take any, like test data.
    var sharedInbox: SharedInbox?
  #endif
  @Published var isPlaying = false
  @Published var playbackTime: TimeInterval = 0
  @Published var elapsed: TimeInterval = 0
  @Published var liveLevel: Double = -80
  @Published var mimicReferenceCaptureElapsed: TimeInterval = 0
  @Published var mimicReferenceCaptureLevel: Double = -80
  @Published var errorTitle = "Ichido"
  @Published var errorMessage: String?
  /// True when the current error came from the reference capture flow, so the menu bar can show it.
  @Published private(set) var errorIsFromCapture = false
  @Published var toastMessage: String?
  @Published var transcriptionNotice: String?
  @Published var transcriptionSetupStatus: TranscriptionSetupStatus = .missing
  @Published var systemTranscriptionStatus: SystemTranscriptionStatus = .unavailable(
    "Checking speech…")
  @Published var transcriptionEngine: TranscriptionEnginePreference = .load()
  @Published var transcriptionLocaleIdentifier = TranscriptionLanguagePreference.load()
  @Published var supportedSpeechLocales: [String] = []
  @Published var isCheckingSpeechLanguages = false
  @Published var mimicDraft: MimicReferenceDraft?
  @Published var mimicIsPreparing = false
  @Published var mimicIsFindingPhrases = false
  @Published var mimicPhase: MimicPhase = .ready
  @Published var mimicWorkspaceMode: MimicWorkspaceMode = .practice
  @Published var mimicPlaybackSource: MimicPlaybackSource = .reference
  @Published var mimicSelectedWord: Int?
  @Published var mimicReferenceVolume: Double = 0.75 {
    didSet {
      if mimicPlaybackSource == .reference {
        recorder.playbackVolume = Float(mimicReferenceVolume)
      }
    }
  }
  @Published var pendingMimicTake: PracticeSession?
  @Published var pendingMimicAudio: (url: URL, id: UUID)?
  @Published var pendingMimicSessionID: UUID?
  @Published var practiceClipCreationProgress: (completed: Int, total: Int)?
  /// Installed Sound comparison engines, of every tier.
  @Published var soundEngines: [SoundEngineInstall] = []
  /// Takes being compared now, and takes whose comparison failed this launch.
  @Published var soundComparisonRunning: Set<UUID> = []
  @Published var soundComparisonFailed: Set<UUID> = []
  /// Takes that failed this launch for a reason a retry cannot fix (an unreadable audio file).
  @Published var soundComparisonUnavailable: [UUID: SoundComparisonSkipReason] = [:]
  /// Settings → Experiments: lists the experimental-tier engines and lets them run (D5, FR-26).
  @Published var showsExperimentalSoundEngines = SoundEngineVisibilityPreference.isEnabled
  /// The Reference word whose Listen sequence is playing (FR-17).
  @Published var soundListenWordIndex: Int?
  var soundListenQueue: [SoundListenSegment] = []
  var soundListenTask: Task<Void, Never>?

  let recorder: any AudioRecording
  let systemAudioCapture: any SystemAudioCapturing
  let captureStatus: any CaptureStatusShowing
  let store: any SessionStoring
  let transcribe:
    @Sendable (URL, TranscriptionEnginePreference, Locale?) async throws -> TranscriptionOutcome
  let sessionChatResponder: any SessionChatResponding
  let preparePracticeClip:
    @Sendable (URL, URL, Double, Double) async throws -> AnalysisResult
  let soundComparison: any SoundComparing
  var practiceClipCreationTask: Task<Void, Never>?
  var practiceClipCreationID: UUID?
  var mimicPreparationTask: Task<Void, Never>?
  var timer: Timer?
  var playbackTimer: Timer?
  var mimicReferenceCaptureTimer: Timer?
  var recordingURL: URL?
  var recordingTakeID: UUID?
  var startedAt: Date?
  var mimicReferenceCaptureURL: URL?
  var mimicReferenceCaptureStartedAt: Date?
  var transcriptionSetupTask: Task<Void, Never>?
  var systemTranscriptionStatusTask: Task<Void, Never>?
  var systemAssetInstallTask: Task<Void, Never>?
  var mimicPreparationID: UUID?
  var mimicCountInTask: Task<Void, Never>?
  var mimicPlaybackEnd: Double?
  var replayBothPendingAttempt = false
  var pendingRetryTarget: (sessionID: UUID, style: MimicStyle?, target: TargetFocus)?
  var mimicShouldRecordAfterPlayback = false
  var mimicAlong = false
  var pendingCaptureIsNewSession = false
  var pendingImportSourceURL: URL?
  /// The written line a new practice is being recorded for.
  var pendingPrompt: String?
  /// Set when the library index could not be read. Saving then would overwrite it.
  var libraryLoadFailed = false
  /// Shortest take the save gate keeps. Shorter captures are discarded.
  static let minimumCaptureDuration: TimeInterval = 0.6

  @Published var insightActionOverrides: [String: String] = [:]
  var insightAttemptedKeys: Set<String> = []
  var sessionChats: [SessionChatContext.Scope: SessionChatConversation] = [:]
  @Published var askInspectorNonce = 0
  @Published private(set) var experimentsRevision = 0

  /// Reads `experimentsRevision` so the Practice menu refreshes after the Settings toggle.
  var showsExperimentalAsk: Bool {
    experimentsRevision >= 0 && ExperimentalFeaturesPreference.isEnabled
  }

  func noteExperimentalFeaturesChanged() {
    experimentsRevision += 1
  }

  init(
    storageRoot: URL? = nil,
    loadPersistedData: Bool = true,
    dependencies: AppDependencies? = nil
  ) {
    do {
      #if DEBUG
      let qaRoot = ProcessInfo.processInfo.environment["VOICECOACH_SUPPORT_DIR"]
        .flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
      #else
      let qaRoot: URL? = nil
      #endif
      let dependencies = try dependencies ?? AppDependencies.live(storageRoot: storageRoot ?? qaRoot)
      recorder = dependencies.recorder
      systemAudioCapture = dependencies.systemAudioCapture
      captureStatus = dependencies.captureStatus
      store = dependencies.sessionStore
      transcribe = dependencies.transcribe
      #if os(iOS)
        suggestTitle = dependencies.suggestTitle
      #endif
      sessionChatResponder = dependencies.sessionChatResponder
      preparePracticeClip = dependencies.preparePracticeClip
      soundComparison = dependencies.soundComparison
    } catch {
      fatalError("Ichido could not open local storage: \(error.localizedDescription)")
    }

    recorder.onPlaybackFinished = { [weak self] in
      guard let self else { return }
      self.finishMimicPlayback()
    }
    recorder.onRecordingInterrupted = { [weak self] in
      guard let self, self.isRecording else { return }
      self.toastMessage = "Recording interrupted. Saving…"
      self.stopRecording()
    }
    #if os(iOS)
      (recorder as? AudioRecorder)?.onPlaybackInterrupted = { [weak self] in self?.stopPlayback() }
    #endif
    systemAudioCapture.onCaptureInterrupted = { [weak self] in
      Task { @MainActor in
        guard let self, self.isCapturingMimicReference else { return }
        #if os(macOS)
          self.toastMessage = "Capture interrupted. Using what was recorded."
        #endif
        self.finishMimicReferenceCapture()
      }
    }
    systemAudioCapture.onCaptureProgress = { [weak self] in self?.tickMimicReferenceCapture() }

    refreshTranscriptionSetupStatus()
    refreshSystemTranscriptionStatus()
    refreshSoundEngines()

    guard loadPersistedData else { return }
    do {
      sessions = try store.load()
      if store.lastLoadSkippedTakeCount > 0 {
        toastMessage = "Some recordings couldn’t be read and were left on disk."
      }
      // Clears staging folders left by a crash mid-batch. Never blocks launch.
      _ = try? store.removeOrphanedSessionDirectories(knownSessionIDs: Set(sessions.map(\.id)))
      lastUsedMimicID = sessions.first(where: { $0.isMimic && !$0.archived })?.id
      #if os(iOS)
        recoverClips()
      #endif
    } catch {
      libraryLoadFailed = true
      presentError(
        title: "Practices couldn’t be loaded",
        message: "Existing files were left untouched. Try quitting and reopening Ichido.")
    }
  }

  /// False, with an error, while the library failed to load: nothing may be captured or
  /// saved until the index is readable again.
  func requireWritableLibrary() -> Bool {
    guard libraryLoadFailed else { return true }
    presentError(
      title: "Practices couldn’t be loaded",
      message:
        "Nothing was saved, so your existing library stays as it is. Quit and reopen Ichido.")
    return false
  }

  func presentError(title: String, message: String) {
    errorTitle = title
    errorMessage = message
    errorIsFromCapture = false
  }

  func presentCaptureError(title: String, message: String) {
    presentError(title: title, message: message)
    errorIsFromCapture = true
  }

  func presentCaptureError(title: String, error: Error, fallback: String) {
    presentCaptureError(title: title, message: Self.userFacingMessage(error, fallback: fallback))
  }

  func presentError(title: String, error: Error, fallback: String) {
    presentError(title: title, message: Self.userFacingMessage(error, fallback: fallback))
  }

  func clearError() {
    errorTitle = "Ichido"
    errorMessage = nil
    errorIsFromCapture = false
  }

  static func userFacingMessage(_ error: Error, fallback: String) -> String {
    guard let description = appAuthoredDescription(error) else { return fallback }
    return description
  }

  private static func appAuthoredDescription(_ error: Error) -> String? {
    let authored: String?
    switch error {
    case let error as RecorderError: authored = error.errorDescription
    case let error as AudioImportError: authored = error.errorDescription
    case let error as AnalysisError: authored = error.errorDescription
    case let error as TranscriptionError: authored = error.errorDescription
    case let error as TranscriptionSetupError: authored = error.errorDescription
    case let error as SystemAudioCaptureError: authored = error.errorDescription
    default: return nil
    }
    guard let authored, isShortUserFacing(authored) else { return nil }
    return authored
  }

  private static func isShortUserFacing(_ text: String) -> Bool {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, trimmed.count <= 220 else { return false }
    let lower = trimmed.lowercased()
    if lower.contains("error domain") || lower.contains("code=") || lower.contains("nserror")
      || lower.contains("osstatus") || lower.contains("posixerror")
    {
      return false
    }
    return true
  }

  var selectedSession: CoachingSession? {
    guard let selectedSessionID else { return nil }
    return sessions.first { $0.id == selectedSessionID }
  }

  var selectedTake: PracticeSession? {
    guard let selectedSession else { return nil }
    if let selectedTakeID,
      let take = selectedSession.takes.first(where: { $0.id == selectedTakeID })
    {
      return take
    }
    return selectedSession.latestTake
  }

  var reportCache: (takeID: UUID, value: String)?

  var report: String {
    guard let take = selectedTake else { return "" }
    if let reportCache, reportCache.takeID == take.id { return reportCache.value }
    let value = ReportFormatter.makeReport(session: take)
    reportCache = (take.id, value)
    return value
  }
  var storageLocation: URL { store.rootURL }
  var isMimicWorkspace: Bool {
    guard selectedSession?.mode == .mimic else { return false }
    switch destination {
    case .practice: return true
    case .home, .mimicStart, .take, .library, .mimics: return false
    }
  }
  var hasPendingMimicWork: Bool {
    pendingMimicSessionID == selectedSessionID
      && (pendingMimicTake != nil || pendingMimicAudio != nil)
  }
  var showsTakeInspector: Bool {
    if destination.isTake { return true }
    return selectedSession?.mode == .mimic && mimicWorkspaceMode == .analysis
  }
  var libraryRecordings: [LibraryRecording] {
    RecordingCatalog.recordings(from: sessions)
  }
  var listedPractices: [CoachingSession] {
    PracticeCatalog.practices(from: sessions, filter: listFilter)
  }
  var mimicSessions: [CoachingSession] {
    sessions.filter { $0.isMimic && !$0.archived }
  }
  var archivedMimicSessions: [CoachingSession] {
    sessions.filter { $0.isMimic && $0.archived }
  }
  var emptyLegacySessions: [CoachingSession] {
    sessions.filter(\.isEmptyLegacy)
  }
  /// The latest practices with at least one take, newest first, for Home.
  var recentPractices: [CoachingSession] {
    Array(sessions.lazy.filter { !$0.archived && ($0.takeCount > 0 || $0.isMimic) }.prefix(3))
  }
  var userRecordedTakeCount: Int {
    sessions.reduce(0) { $0 + $1.takes.filter { $0.takeSource == .recorded }.count }
  }
  var userRecordedDuration: Double {
    sessions.reduce(0) { $0 + $1.userRecordedDuration() }
  }
  var importedTakeCount: Int {
    sessions.reduce(0) { $0 + $1.takes.filter { $0.takeSource != .recorded }.count }
  }
  var totalTakeCount: Int { sessions.reduce(0) { $0 + $1.takeCount } }
}
