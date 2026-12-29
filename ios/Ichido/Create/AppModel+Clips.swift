import Foundation
import VoiceCoachCore
import VoiceCoachSession

/// The iPhone's side of choosing a phrase: the full clip stays until a practice is saved from it,
/// the person deletes it, or 24 hours after they left it.
extension AppModel {
  var clipStore: WorkingClips { WorkingClips(storageRoot: storageLocation) }

  /// The clip on screen in Choose a phrase.
  var openClip: WorkingClip? { workingClips.first { $0.id == openClipID } }

  // MARK: - Hooks for the shared code

  func stageClip(
    _ id: UUID, source: TakeSource, name: String, fileName: String
  ) throws -> URL {
    try clipStore.write(WorkingClip(id: id, source: source, sourceName: name, lastUsed: Date()))
    return clipStore.audioURL(id)
  }

  func removeStagedClip(at url: URL) {
    guard let id = clipStore.id(of: url) else {
      try? FileManager.default.removeItem(at: url)
      return
    }
    clipStore.remove(id)
    forgetClip(id)
  }

  private func forgetClip(_ id: UUID) {
    workingClips.removeAll { $0.id == id }
    if openClipID == id { openClipID = nil }
  }

  /// Preparing stopped or failed. Once a clip was found usable, only the person deletes it.
  func abandonStagedClip(at url: URL) {
    if let id = clipStore.id(of: url), workingClips.contains(where: { $0.id == id }) { return }
    removeStagedClip(at: url)
  }

  func noteClipIsReady(at url: URL) {
    guard let id = clipStore.id(of: url) else { return }
    openClipID = id
    guard !workingClips.contains(where: { $0.id == id }), var clip = clipStore.read(id) else {
      return
    }
    clip.isReady = true
    clip.lastUsed = Date()
    workingClips.append(clip)
    try? clipStore.write(clip)
  }

  /// Looks for phrases in the open clip, which can be cut and saved in the meantime. What it finds
  /// is only added to the draft. Saving, leaving and opening another clip cancel it, and then
  /// nothing it finds counts.
  func findPhrases(in id: UUID) async {
    guard !Task.isCancelled, let draft = mimicDraft, draft.id == id, draft.transcription == nil
    else { return }
    mimicIsFindingPhrases = true
    // The clip can be cut by ear when recognition fails or finds no words.
    let outcome = try? await transcribeForAnalysis(
      url: draft.url, engine: transcriptionEngine,
      locale: draft.transcriptionLocaleIdentifier.map(Locale.init(identifier:)))
    guard !Task.isCancelled, mimicDraft?.id == id else { return }
    mimicIsFindingPhrases = false
    if let notice = outcome?.notice { transcriptionNotice = notice }
    guard let transcription = outcome?.transcription else { return }
    mimicDraft?.transcription = transcription
    noteClipTranscription(transcription, at: draft.url)
  }

  /// Kept with the clip, so its phrases are there at once when it is opened again.
  func noteClipTranscription(_ transcription: TranscriptionResult?, at url: URL) {
    guard let transcription, let id = clipStore.id(of: url) else { return }
    updateClip(id) { $0.transcription = transcription }
  }

  /// Fails when it can't be written down, so nothing is saved that a crash would leave unexplained.
  func noteClipIsBeingSaved(as practice: UUID, reference: UUID, at url: URL) throws {
    guard let id = clipStore.id(of: url),
      let index = workingClips.firstIndex(where: { $0.id == id })
    else { return }
    var clip = workingClips[index]
    clip.pending =
      (clip.pending ?? []) + [PendingPractice(id: practice, referenceID: reference)]
    try clipStore.write(clip)
    workingClips[index] = clip
  }

  /// The practice is in the library with its own copy of the phrase, so the full clip goes.
  func finishClip() {
    guard let draft = mimicDraft,
      let clip = workingClips.first(where: { $0.id == clipStore.id(of: draft.url) })
    else { return cancelMimicPreparation() }
    cancelMimicPreparation()
    removeFinished(clip)
  }

  /// Marked first. If deleting fails, the mark keeps the clip from being offered again, even after
  /// its practice was deleted, and it is tried again later.
  private func removeFinished(_ clip: WorkingClip) {
    if clip.isFinished != true {
      var clip = clip
      clip.isFinished = true
      try? clipStore.write(clip)
    }
    clipStore.remove(clip.id)
    forgetClip(clip.id)
  }

  /// The record on disk is best effort. Without it, `lastUsed` still dates the clip.
  private func updateClip(_ id: UUID, _ change: (inout WorkingClip) -> Void) {
    guard let index = workingClips.firstIndex(where: { $0.id == id }) else { return }
    change(&workingClips[index])
    try? clipStore.write(workingClips[index])
  }

  // MARK: - After a launch

  /// Call only once the library was read. Offers every clip that isn't saved yet.
  func recoverClips() {
    let finished = Set(clipStore.records().filter(settle).map(\.id))
    workingClips = clipStore.recover().filter { !finished.contains($0.id) }
  }

  /// Compares a clip with the library: deletes it when its practice is there, or clears what a
  /// cut-off save left behind. True when the person is done with it, even if it can't be deleted.
  private func settle(_ clip: WorkingClip) -> Bool {
    let pending = clip.pending ?? []
    let practices = Set(clip.practiceIDs + pending.map(\.id))
    let saved = sessions.filter { practices.contains($0.id) }
    // Without its reference, a practice still needs the clip.
    guard saved.allSatisfy(\.hasReferenceSound) else { return false }
    // An unreadable practice is missing from `sessions` too.
    let readEverything = store.lastLoadSkippedTakeCount == 0
    if !saved.isEmpty || clip.isFinished == true {
      if !saved.isEmpty || readEverything { removeFinished(clip) }
      return true
    }
    if readEverything, !pending.isEmpty { discardExcerpts(pending, of: clip) }
    return false
  }

  /// Practices that never reached the library leave only the phrase that was cut for them.
  private func discardExcerpts(_ pending: [PendingPractice], of clip: WorkingClip) {
    guard pending.allSatisfy(discardExcerpt) else { return }
    var clip = clip
    clip.pending = nil
    try? clipStore.write(clip)
  }

  /// True when nothing is left of it. A folder that can't be read, or has anything else in it, may
  /// hold a recording the index lost, so all of it stays.
  private func discardExcerpt(_ practice: PendingPractice) -> Bool {
    let analysis = store.analysisURL(sessionID: practice.id, takeID: practice.referenceID)
    let own = ["reference.wav", analysis.lastPathComponent]
    do {
      let files = try FileManager.default.contentsOfDirectory(
        atPath: analysis.deletingLastPathComponent().path)
      guard files.allSatisfy(own.contains) else { return false }
      try store.deleteSessionData(sessionID: practice.id)
      return true
    } catch CocoaError.fileReadNoSuchFile {
      return true
    } catch {
      return false
    }
  }

  // MARK: - Leaving and returning

  /// Closes Choose a phrase without deleting a clip that can still be used.
  func leaveClip() {
    if openClip != nil { keepClips() }
    openClipID = nil
    cancelMimicPreparation()
  }

  /// Starts the 24 hours of every clip that was left without an answer. A clip that already has
  /// its time keeps it, however often the app is opened again.
  func keepClips() {
    for clip in workingClips where clip.keptUntil == nil {
      updateClip(clip.id) { $0.keptUntil = Date().addingTimeInterval(WorkingClip.retention) }
    }
  }

  /// The person asked for 24 hours, so they get all of them.
  func keepOpenClip() {
    guard let id = openClip?.id else { return }
    updateClip(id) { $0.keptUntil = Date().addingTimeInterval(WorkingClip.retention) }
  }

  func resumeClip(_ clip: WorkingClip) {
    guard canRecordTake, requireWritableLibrary() else { return }
    guard clip.expires > Date() else { return clearExpiredClips() }
    leaveClip()
    let run = UUID()
    mimicPreparationID = run
    openClipID = clip.id
    presentMimicDraft(
      id: run, url: clipStore.audioURL(clip.id), sourceName: clip.sourceName,
      source: clip.source, transcription: clip.transcription)
    destination = .mimicStart
  }

  /// When the app comes back after longer than a clip was promised. Not while a phrase is being
  /// saved from one.
  func clearExpiredClips(now: Date = Date()) {
    guard practiceClipCreationProgress == nil, !libraryLoadFailed else { return }
    for clip in clipStore.records() where clip.isFinished == true { _ = settle(clip) }
    for clip in workingClips where clip.expires <= now { deleteClip(clip.id) }
  }

  func deleteClip(_ id: UUID) {
    if openClipID == id { cancelMimicPreparation() }
    if clipStore.remove(id) {
      forgetClip(id)
    } else {
      presentError(
        title: "Couldn’t delete the clip", message: "It is still on this iPhone. Try again.")
    }
  }
}

extension CoachingSession {
  fileprivate var hasReferenceSound: Bool {
    mimicReference.map { WorkingClips.hasSound($0.take.audioURL) } ?? false
  }
}
