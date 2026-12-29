import Combine
import Foundation
import Observation
import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

enum Route: Hashable {
  case practice
  /// The recording screens carry the recording they are about, so none of them can drift to
  /// another one.
  case details(UUID)
  case measurements(UUID)
  case referencePlayer
  case referenceTranscript
  /// Only for a line left unfinished in an earlier version.
  case writeLine
  case deviceAudioIntro
  case deviceAudio
  case noDeviceAudio
  case clip
  case resumeClip(UUID)
  case settings
  case language
}

/// What a person can skip on one recording.
enum Skippable: Hashable { case check, suggestion }

/// Where the person is and what is open. The library, the player and the recorder each own their
/// part; this only connects them.
@MainActor
@Observable
final class AppState {
  let model: AppModel
  let player: SoundPlayer
  let recorder: TakeRecorder

  var path: [Route] = [] { didSet { pathChanged(from: oldValue) } }
  private(set) var practiceID: UUID?
  /// The voice, word and view of the recording that was opened last.
  private(set) var listening: RecordingListening?
  /// Set while the open practice has no library entry yet.
  private(set) var newPractice: NewPractice?
  private var lineRevision: String?
  /// The recording whose suggestion was on screen last. Only advice that was seen becomes the aim
  /// of the next recording.
  private var advisedID: UUID?
  private var skipped: [SkipKey: Set<Skippable>] = [:]
  /// The last skip of each kind, while it can still be undone.
  private var undo: [Skippable: SkipKey] = [:]
  /// The practice archived last, while the Library offers Undo.
  var archivedID: UUID?
  /// `AppModel` isn't `@Observable`, so a view reading it through here would miss its changes.
  private var modelChanges = 0
  @ObservationIgnored private var modelObserver: AnyCancellable?
  @ObservationIgnored private var lastMatch: (key: MatchKey, value: MimicComparison)?
  @ObservationIgnored private var lastData: (key: MatchKey, value: ComparisonData?)?

  init(model: AppModel, access: MicrophoneAccess = .system) {
    self.model = model
    player = SoundPlayer(output: model.recorder)
    recorder = TakeRecorder(model: model, player: player, access: access)
    modelObserver = model.objectWillChange.sink { [weak self] in self?.modelChanges += 1 }
  }

  var session: CoachingSession? {
    _ = modelChanges
    return model.sessions.first { $0.id == practiceID }
  }
  var draft: TakeDraft? { practiceID.flatMap(recorder.draft(for:)) }

  // MARK: - Moving around

  func open(_ id: UUID) {
    leavePractice()
    practiceID = id
    model.open(id)
    path = [.practice]
  }

  /// The practice is kept only once its first take is saved.
  func start(_ practice: NewPractice, lineRevision: String? = nil) {
    leavePractice()
    self.lineRevision = lineRevision
    practiceID = UUID()
    newPractice = practice
    model.close()
    path.append(.practice)
  }

  func resume(_ draft: TakeDraft) {
    if model.sessions.contains(where: { $0.id == draft.sessionID }) {
      open(draft.sessionID)
    } else {
      leavePractice()
      practiceID = draft.sessionID
      newPractice = draft.newPractice
      lineRevision = draft.lineRevision
      path = [.practice]
    }
  }

  private func leavePractice() {
    player.stop()
    // The screen allows no way out while recording. If one appears, the microphone still closes.
    if recorder.isLive { recorder.systemStopped() } else { recorder.cancel() }
    recorder.clearMessages()
    endUndo()
    advisedID = nil
    practiceID = nil
    listening = nil
    lineRevision = nil
    newPractice = nil
  }

  private func pathChanged(from old: [Route]) {
    player.restsAtEnd = path.last?.recording != nil || path.last == .referencePlayer
    if staysOnSound(from: old) { player.endPreview() } else { player.stop() }
    if let id = path.last?.recording, old.last?.recording != id {
      listening = RecordingListening(id: id, app: self)
    }
    if old.contains(.practice), !path.contains(.practice) {
      leavePractice()
      model.close()
    }
    if old.contains(.clip), !path.contains(.clip), model.destination == .mimicStart {
      model.leaveClip()
      model.destination = .home
    }
  }

  /// A full clip plays on, or stays paused, while the next screen shows it too: Practice shows
  /// them all, and the screens of a recording show it and the reference. A single word never does.
  private func staysOnSound(from old: [Route]) -> Bool {
    guard let clip = player.openClip, let screen = path.last else { return false }
    if screen == .practice { return old.contains(.practice) }
    if let recording = screen.recording { return clip.isReference || clip.id == recording }
    return screen == .referencePlayer && clip.isReference
  }

  /// Shared code moves to a new clip or a finished practice by setting its destination.
  func follow(_ destination: AppDestination) {
    switch destination {
    case .mimicStart where path.last != .clip:
      // In one step. Popping first and then pushing leaves an empty screen.
      path = [.clip]
    case .practice(let id) where path.last == .clip: open(id)
    case .mimics where path.last == .clip:
      if let first = model.lastUsedMimicID { open(first) }
    default: break
    }
  }

  func setHidesWords(_ hides: Bool) {
    guard let practiceID else { return }
    player.stop()
    endUndo()
    advisedID = nil
    model.setHidesWords(hides, for: practiceID)
  }

  /// Nil when the words don't line up for certain.
  func comparison(with take: PracticeSession) -> MimicComparison? {
    match(with: take).flatMap { $0.correspondenceReliable ? $0 : nil }
  }

  /// Matching two recordings takes too long to repeat at every step of a playhead or a finger, so
  /// the last match is kept until the library changes.
  private func match(with take: PracticeSession) -> MimicComparison? {
    guard let reference = session?.mimicReference?.take else { return nil }
    let key = MatchKey(reference: reference.id, take: take.id, changes: modelChanges)
    if let lastMatch, lastMatch.key == key { return lastMatch.value }
    let match = MimicComparison.compare(reference: reference, attempt: take)
    lastMatch = (key, match)
    return match
  }

  /// What keeps this recording from being compared, or nil when it can be.
  func compareProblem(for id: UUID) -> CompareProblem? {
    guard let session, let reference = session.mimicReference?.take, let take = recording(id)
    else { return nil }
    if session.isPartial(id) { return .stoppedEarly }
    if session.hidesWords { return .hiddenWords }
    return match(with: take).flatMap {
      CompareProblem($0.status, reference: reference, take: take, name: session.name(of: id))
    }
  }

  /// One recording and its reference, ready to draw. Nil while the words are hidden or when they
  /// don't line up for certain.
  func comparisonData(for id: UUID) -> ComparisonData? {
    guard let session, !session.hidesWords, !session.isPartial(id),
      let reference = session.mimicReference?.take,
      let take = session.takes.first(where: { $0.id == id }),
      let comparison = comparison(with: take)
    else { return nil }
    let key = MatchKey(reference: reference.id, take: take.id, changes: modelChanges)
    if let lastData, lastData.key == key { return lastData.value }
    let value = ComparisonData(reference: reference, take: take, comparison: comparison)
    lastData = (key, value)
    return value
  }

  private struct MatchKey: Equatable {
    let reference: UUID
    let take: UUID
    let changes: Int
  }

  // MARK: - Recording

  /// Record in the Library. The practice appears there once this recording is saved.
  func recordNew() {
    guard model.canRecordTake, model.requireWritableLibrary() else { return }
    start(.freeSpeech)
    recordTake()
  }

  func recordTake() {
    guard let practiceID else { return }
    recorder.record(
      TakeRequest(
        sessionID: practiceID, newPractice: session == nil ? newPractice : nil, target: aim,
        lineRevision: lineRevision))
    if recorder.isBusy {
      endUndo()
      advisedID = nil
    }
  }

  private var aim: TargetFocus? {
    guard let take = session?.takes.first(where: { $0.id == advisedID }),
      case .suggestion(let suggestion) = insight(for: take)
    else { return nil }
    return suggestion.target
  }

  func discardRecording() {
    recorder.discard()
    // Nothing is left of a practice that was only this recording.
    if session == nil, newPractice == .freeSpeech { path = [] }
  }

  // MARK: - Other apps' sound

  func recordAppAudio() {
    guard model.canRecordTake else { return }
    if UserDefaults.standard.bool(forKey: DeviceAudioIntro.key) {
      model.captureMimicReferencePressed()
    } else {
      path.append(.deviceAudioIntro)
    }
  }

  func continueToSharing() {
    UserDefaults.standard.set(true, forKey: DeviceAudioIntro.key)
    model.captureMimicReferencePressed()
  }

  func deviceAudioChanged(isCapturing: Bool) {
    guard !isCapturing else {
      path = [.deviceAudio]
      return
    }
    path.removeAll { $0 == .deviceAudio }
    if model.captureWasSilent {
      model.clearError()
      model.captureWasSilent = false
      path = [.noDeviceAudio]
    }
  }

  /// Leaves the screen of a clip whose time ran out while the app was away.
  func clearExpiredClips() {
    let wasOpen = model.openClip != nil
    model.clearExpiredClips()
    path.removeAll { route in
      switch route {
      case .clip: wasOpen && model.openClip == nil
      case .resumeClip(let id): !model.workingClips.contains { $0.id == id }
      default: false
      }
    }
  }

  /// Apple's picker closed without sharing.
  func sharingRequestEnded() {
    if !model.isCapturingMimicReference,
      path.last == .deviceAudioIntro || path.last == .noDeviceAudio
    {
      path = []
    }
  }

  /// The first take turned a line or free speech into a practice, so Back leads to Library.
  func takeSaved() {
    guard newPractice != nil, session != nil else { return }
    lineRevision = nil
    newPractice = nil
    // The screen stays the same, so nothing should slide in.
    var still = Transaction()
    still.disablesAnimations = true
    withTransaction(still) { path = [.practice] }
  }

  // MARK: - A new practice from a recording

  /// Choosing a phrase shows the words, so this waits until they are shown again.
  func canUseAsReference(_ take: PracticeSession) -> Bool {
    guard let session, !session.hidesWords, model.canRecordTake else { return false }
    return SoundClip(take: take, in: session).isAvailable
  }

  func useAsReference(_ take: PracticeSession) {
    guard canUseAsReference(take) else { return }
    player.stop()
    model.useAsMimicReference(take)
  }

  // MARK: - The insight

  func insight(for take: PracticeSession) -> PracticeInsight? {
    guard let session else { return nil }
    let skips = skipped[skipKey(take)] ?? []
    return InsightPicker.insight(
      for: take, in: session, skipsCheck: skips.contains(.check),
      skipsSuggestion: skips.contains(.suggestion))
  }

  func sawSuggestion(for id: UUID) { advisedID = id }

  /// What was skipped was about these words. A new transcript can bring new advice.
  private struct SkipKey: Hashable {
    let take: UUID
    let text: String?
    let referenceText: String?
  }

  private func skipKey(_ take: PracticeSession) -> SkipKey {
    SkipKey(
      take: take.id, text: take.transcription?.text,
      referenceText: session?.mimicReference?.take.transcription?.text)
  }

  /// The skip that can still be taken back on this recording.
  func undoable(for take: PracticeSession) -> Skippable? {
    [.check, .suggestion].first { undo[$0] == skipKey(take) }
  }

  func skip(_ skip: Skippable, for take: PracticeSession) {
    player.endPreview()
    player.pause()
    let key = skipKey(take)
    skipped[key, default: []].insert(skip)
    undo[skip] = key
  }

  func undoSkip(_ skip: Skippable) {
    guard let key = undo.removeValue(forKey: skip) else { return }
    skipped[key]?.remove(skip)
  }

  private func endUndo() { undo = [:] }

  // MARK: - Clips

  /// The recording that isn't saved yet, opened from its own file.
  private(set) var unsaved: (clip: SoundClip, levels: [Float])?

  func loadUnsaved(reload: Bool = false) async {
    guard let draft, reload || unsaved?.clip.id != draft.id else { return }
    let url = recorder.audioURL(draft)
    guard
      let audio = await Task.detached(operation: { try? AudioImportService.waveform(from: url) })
        .value
    else { return }
    // Saved or discarded while its file was read.
    guard self.draft?.id == draft.id else { return }
    unsaved = (
      SoundClip(id: draft.id, url: url, name: "Unsaved", duration: audio.duration), audio.peaks
    )
  }

  func levels(_ id: UUID) -> [Float] {
    if let take = recording(id) {
      return take.result.waveform.map { Float(max(abs($0.minimum), abs($0.maximum))) }
    }
    return unsaved?.clip.id == id ? unsaved?.levels ?? [] : []
  }

  func clip(_ id: UUID) -> SoundClip? {
    // A saved take keeps the draft's identity, so the library is asked first.
    if let session {
      if let reference = session.mimicReference, reference.take.id == id {
        return SoundClip(reference: reference)
      }
      if let take = session.takes.first(where: { $0.id == id }) {
        return SoundClip(take: take, in: session)
      }
    }
    return unsaved?.clip.id == id ? unsaved?.clip : nil
  }

  func recording(_ id: UUID) -> PracticeSession? {
    if let reference = session?.mimicReference?.take, reference.id == id { return reference }
    return session?.takes.first { $0.id == id }
  }

  // MARK: - Library changes

  func archive(_ id: UUID) {
    guard model.canModifySession(id), model.update(id, { $0.archived = true }) else { return }
    archivedID = id
    path = []
  }

  func restore(_ id: UUID) {
    if model.update(id, { $0.archived = false }), archivedID == id { archivedID = nil }
  }

  func deletePractice(_ id: UUID) {
    player.stop()
    model.deleteSession(id)
    guard !model.sessions.contains(where: { $0.id == id }) else { return }
    recorder.discardDrafts(in: id)
    if practiceID == id { path = [] }
  }

  func deleteTake(_ id: UUID) {
    guard let sessionID = practiceID else { return }
    player.stop()
    model.removeTake(id, from: sessionID)
    guard let session else {
      path = []
      return
    }
    // Still there when it couldn't be deleted.
    if !session.takes.contains(where: { $0.id == id }) { path.removeAll { $0.recording == id } }
  }
}

extension Route {
  /// The recording a screen is about.
  var recording: UUID? {
    switch self {
    case .details(let id), .measurements(let id): id
    default: nil
    }
  }
}

extension SoundClip {
  init(reference: MimicReference) {
    self.init(
      id: reference.take.id, url: reference.take.audioURL, name: "Reference",
      duration: reference.take.result.metrics.duration, isReference: true)
  }

  init(take: PracticeSession, in session: CoachingSession) {
    self.init(
      id: take.id, url: take.audioURL, name: session.name(of: take.id),
      duration: take.result.metrics.duration)
  }
}
