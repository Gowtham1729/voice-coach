import Combine
import Foundation
import Observation
import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

enum Route: Hashable {
  case practice
  case takes
  case takeDetails(UUID)
  case measurements(UUID)
  /// Opens at a word of the reference and a metric, or where the person last was.
  case charts(ChartMetric?, word: Int?)
  case playback(UUID)
  case wordComparison(Int?)
  case transcripts
  case newPractice
  case writeLine
  case deviceAudioIntro
  case deviceAudio
  case clip
  case settings
  case howItWorks
  case sampleLicense
}

enum ChartMetric: String, CaseIterable, Identifiable {
  case pitch = "Pitch"
  case timing = "Timing"
  case emphasis = "Emphasis"
  var id: Self { self }
}

/// What a person can skip on one take.
enum Skippable: Hashable { case check, suggestion }

/// Where the person is and what is open. The library, the player and the recorder each own their
/// part; this only connects them.
@MainActor
@Observable
final class AppState {
  let model: AppModel
  let player: SoundPlayer
  var listeningSource = ListenTo.recording
  let recorder: TakeRecorder

  var path: [Route] = [] { didSet { pathChanged(from: oldValue) } }
  private(set) var practiceID: UUID?
  /// Set while the open practice has no library entry yet.
  private(set) var newPractice: NewPractice?
  private var lineRevision: String?
  var lastMetric = ChartMetric.pitch
  /// A word tapped to explore it. Never the word a retry is checked on.
  var exploredWord: Int?
  private var skipped: [SkipKey: Set<Skippable>] = [:]
  /// The last skip of each kind, while it can still be undone.
  private var undo: [Skippable: SkipKey] = [:]
  /// The practice archived last, while the Library offers Undo.
  var archivedID: UUID?
  /// `AppModel` isn't `@Observable`, so a view reading it through here would miss its changes.
  private var modelChanges = 0
  @ObservationIgnored private var modelObserver: AnyCancellable?
  @ObservationIgnored private var lastMatch: (key: MatchKey, value: MimicComparison?)?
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
  var take: PracticeSession? { session.flatMap(model.currentTake(in:)) }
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

  func openSample() {
    let start = path
    Task {
      // Someone who went elsewhere while it was prepared stays there.
      if let id = await model.openSample(), path == start { open(id) }
    }
  }

  func use(_ take: PracticeSession) {
    player.stop()
    if let partial = pendingPartial,
      session?.completeTakes.contains(where: { $0.id == take.id }) == true
    {
      acknowledgedPartial = partial.id
    }
    if take.id != model.selectedTakeID { endUndo() }
    exploredWord = nil
    listeningSource = .recording
    model.selectedTakeID = take.id
    if let index = path.firstIndex(of: .practice) { path.removeSubrange((index + 1)...) }
  }

  private func leavePractice() {
    player.stop()
    // The screen allows no way out while recording. If one appears, the microphone still closes.
    if recorder.isLive { recorder.systemStopped() } else { recorder.cancel() }
    recorder.message = nil
    endUndo()
    exploredWord = nil
    acknowledgedPartial = nil
    listeningSource = .recording
    practiceID = nil
    lineRevision = nil
    newPractice = nil
  }

  private func pathChanged(from old: [Route]) {
    // Compare and Practice share the same full recording. Never carry over a word preview.
    let comparing = (old.last == .practice && isCompare(path.last))
      || (path.last == .practice && isCompare(old.last))
    let staysOnSound = isPlayback(path.last) || (isPlayback(old.last) && path.count < old.count)
      || (comparing && player.matches(listeningSource.clips(in: pair.compactMap { clip($0.id) }))
        && (comparisonData != nil || player.current?.clip.id == take?.id && !player.isSequence))
    if !staysOnSound || path.isEmpty { player.stop() }
    if old.contains(.practice), !path.contains(.practice) {
      leavePractice()
      model.close()
    }
    if old.contains(.clip), !path.contains(.clip), model.destination == .mimicStart {
      model.cancelMimicPreparation()
      model.destination = .home
    }
  }

  private func isCompare(_ route: Route?) -> Bool {
    switch route {
    case .wordComparison, .charts: true
    default: false
    }
  }

  private func isPlayback(_ route: Route?) -> Bool {
    if case .playback = route { return true }
    return false
  }

  /// Shared code moves to a new clip or a finished practice by setting its destination.
  func follow(_ destination: AppDestination) {
    switch destination {
    case .mimicStart where path.last != .clip:
      path.removeAll { $0 == .deviceAudio }
      path.append(.clip)
    case .practice(let id) where path.last == .clip: open(id)
    case .mimics where path.last == .clip:
      if let first = model.lastUsedMimicID { open(first) }
    default: break
    }
  }

  /// Opens where the suggestion or the last look at the charts was.
  func openCharts() {
    let target: TargetFocus?
    switch insight {
    case .suggestion(let suggestion): target = suggestion.target
    case .result: target = take?.savedTarget
    default: target = nil
    }
    let metric = target.map { $0.kind == .pitch ? ChartMetric.pitch : .emphasis }
    path.append(.charts(metric, word: target?.referenceWordIndex ?? exploredWord))
  }

  func setHidesWords(_ hides: Bool) {
    guard let practiceID else { return }
    player.stop()
    endUndo()
    exploredWord = nil
    model.setHidesWords(hides, for: practiceID)
  }

  /// The current take against its reference, word by word.
  var comparison: MimicComparison? {
    take.flatMap(comparison(with:))
  }

  /// Matching two recordings takes too long to repeat at every step of a playhead or a finger, so
  /// the last match is kept until the library changes. Nil when the words don't line up for certain.
  func comparison(with take: PracticeSession) -> MimicComparison? {
    guard let reference = session?.mimicReference?.take else { return nil }
    let key = MatchKey(reference: reference.id, take: take.id, changes: modelChanges)
    if let lastMatch, lastMatch.key == key { return lastMatch.value }
    let match = MimicComparison.compare(reference: reference, attempt: take)
    let value = match.correspondenceReliable ? match : nil
    lastMatch = (key, value)
    return value
  }

  /// The original Playback route survives switching sides, including pushes to Charts or
  /// Transcripts. Never fall back to Current for an inspected take that vanished.
  var inspectedTake: PracticeSession? {
    for case .playback(let id) in path.reversed() {
      guard id != session?.mimicReference?.take.id else { return take }
      return session?.completeTakes.first { $0.id == id }
    }
    return take
  }

  func exploredInComparison(_ index: Int?) {
    if inspectedTake?.id == take?.id { exploredWord = index }
  }

  /// The inspected take and its reference, ready to draw.
  var comparisonData: ComparisonData? {
    guard let reference = session?.mimicReference?.take, let take = inspectedTake,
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

  var startMode: PracticeStart { session?.start ?? .direct }

  /// Both guided modes play the reference. Direct works without it.
  var needsMissingReference: Bool {
    guard startMode != .direct, let url = session?.mimicReference?.take.audioURL else {
      return false
    }
    return !FileManager.default.isReadableFile(atPath: url.path)
  }

  func recordTake() {
    guard let practiceID else { return }
    var target: TargetFocus?
    if case .suggestion(let suggestion) = insight { target = suggestion.target }
    recorder.record(
      TakeRequest(
        sessionID: practiceID, newPractice: session == nil ? newPractice : nil, start: startMode,
        reference: session?.mimicReference.map { SoundClip(reference: $0) }, target: target,
        lineRevision: lineRevision))
    if recorder.isBusy {
      listeningSource = .recording
      endUndo()
      exploredWord = nil
    }
  }

  func deviceAudioChanged(isCapturing: Bool) {
    if isCapturing {
      UserDefaults.standard.set(true, forKey: DeviceAudioIntro.key)
      path = [.newPractice, .deviceAudio]
    } else {
      path.removeAll { $0 == .deviceAudio }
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

  // MARK: - Words

  /// Marks a word to look at. While its recording plays, the sound moves there too.
  func explore(_ index: Int) {
    exploredWord = index
    if let clip = player.current?.clip, player.current?.range == nil {
      if let start = wordStart(index, in: clip) { player.seek(clip, to: start) }
    } else if let items = wordItems(index) {
      let clips = listeningSource.clips(in: pair.compactMap { clip($0.id) })
      let preview = items.filter { item in clips.contains { $0.id == item.clip.id } }
      if !preview.isEmpty { player.play(preview, label: "explored") }
    }
  }

  private func wordStart(_ index: Int, in clip: SoundClip) -> Double? {
    guard let reference = session?.mimicReference?.take else { return nil }
    if clip.id == reference.id {
      guard let words = reference.transcription?.words, words.indices.contains(index) else {
        return nil
      }
      return words[index].start
    }
    guard clip.id == take?.id else { return nil }
    return comparison?.pairs.first { $0.referenceIndex == index }?.attempt.start
  }

  /// The word in the reference, then in the current take when it was matched there.
  func wordItems(_ index: Int) -> [SoundItem]? {
    guard let session, let reference = session.mimicReference,
      let words = reference.take.transcription?.words, words.indices.contains(index)
    else { return nil }
    let word = words[index]
    var items = [
      SoundItem.word(word.start...max(word.start, word.end), in: SoundClip(reference: reference))
    ]
    if let take, let pair = comparison?.pairs.first(where: { $0.referenceIndex == index }) {
      items.append(
        .word(
          pair.attempt.start...max(pair.attempt.start, pair.attempt.end),
          in: SoundClip(take: take, in: session)))
    }
    return items
  }

  // MARK: - The insight

  private var acknowledgedPartial: UUID?

  var pendingPartial: PracticeSession? {
    guard let session, let latest = session.takes.last, session.isPartial(latest.id),
      latest.id != acknowledgedPartial else { return nil }
    return latest
  }

  var insight: PracticeInsight? {
    // Practice explains a take that stopped early first. Advice that isn't on screen must not
    // become the aim of the next take.
    guard let session, let take, pendingPartial == nil
    else { return nil }
    let skips = skipped[skipKey(take)] ?? []
    return InsightPicker.insight(
      for: take, in: session, skipsCheck: skips.contains(.check),
      skipsSuggestion: skips.contains(.suggestion))
  }

  /// Advice that matters more than a tip about headphones.
  var isCoaching: Bool {
    switch insight {
    case .result, .check, .suggestion: true
    default: false
    }
  }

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

  /// Not after a change of mode that hides the advice anyway.
  func canUndo(_ skip: Skippable) -> Bool {
    guard let session, let take, let key = undo[skip] else { return false }
    return key == skipKey(take)
      && InsightPicker.style(of: take, in: session) == session.start.style
  }

  func skip(_ skip: Skippable) {
    guard let take else { return }
    player.stop()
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

  /// The two recordings the player card shows, in the order they play.
  var pair: [PracticeSession] {
    guard let session else { return [] }
    if let reference = session.mimicReference?.take {
      return [reference] + (take.map { [$0] } ?? [])
    }
    guard let take else { return [] }
    let complete = session.completeTakes
    guard let index = complete.firstIndex(where: { $0.id == take.id }), index > 0
    else { return [take] }
    return [complete[index - 1], take]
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
    if !session.takes.contains(where: { $0.id == id }) { path.removeAll { $0 == .takeDetails(id) } }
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
