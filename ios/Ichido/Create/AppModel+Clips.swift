import Foundation
import VoiceCoachCore
import VoiceCoachSession

/// The iPhone's side of choosing phrases: the full clip stays until the person finishes with it,
/// or 24 hours after they left it.
extension AppModel {
  var clipStore: WorkingClips { WorkingClips(storageRoot: storageLocation) }

  /// The clip on screen in Choose a phrase.
  var openClip: WorkingClip? { workingClips.first { $0.id == openClipID } }

  /// The clip a practice was cut from, while it is still here.
  func workingClip(of practice: UUID) -> WorkingClip? {
    workingClips.last { $0.practiceIDs.contains(practice) }
  }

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

  func noteClipTranscription(_ transcription: TranscriptionResult?, at url: URL) {
    guard let transcription, let id = clipStore.id(of: url) else { return }
    updateClip(id) { $0.transcription = transcription }
  }

  /// The phrase is in the library. The full clip stays for another one.
  func finishClip(savedIn practices: [UUID]) {
    if let id = mimicDraft.flatMap({ clipStore.id(of: $0.url) }) {
      updateClip(id) {
        $0.practiceIDs += practices
        $0.lastUsed = Date()
      }
      mimicDraft = nil
    }
    openClipID = nil
    cancelMimicPreparation()
  }

  /// The record on disk is best effort. Without it, `lastUsed` still dates the clip.
  private func updateClip(_ id: UUID, _ change: (inout WorkingClip) -> Void) {
    guard let index = workingClips.firstIndex(where: { $0.id == id }) else { return }
    change(&workingClips[index])
    try? clipStore.write(workingClips[index])
  }

  // MARK: - Leaving, returning and finishing

  /// Closes Choose a phrase without deleting a clip that can still be used.
  func leaveClip() {
    if openClip != nil {
      keepClips()
      mimicDraft = nil
    }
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
    guard practiceClipCreationProgress == nil else { return }
    for clip in workingClips where clip.expires <= now { deleteClip(clip.id) }
  }

  func deleteClip(_ id: UUID) {
    if openClipID == id {
      mimicDraft = nil
      cancelMimicPreparation()
    }
    if clipStore.remove(id) {
      forgetClip(id)
    } else {
      presentError(
        title: "Couldn’t delete the clip", message: "It is still on this iPhone. Try again.")
    }
  }
}
