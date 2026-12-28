import AVFoundation
import Foundation
import VoiceCoachCore

/// The full clip a phrase is cut from. It goes once a practice is saved from it.
struct WorkingClip: Codable, Identifiable, Equatable {
  static let retention: TimeInterval = 24 * 3600

  let id: UUID
  var source: TakeSource
  var sourceName: String
  /// The last time a person did something with the clip. Dates one that a crash cut off.
  var lastUsed: Date
  /// Set when the clip was left. Opening the app again never moves it.
  var keptUntil: Date?
  /// False until the sound was read and found usable.
  var isReady = false
  var transcription: TranscriptionResult?
  /// Practices an earlier version saved from this clip while it kept the clip for more.
  var practiceIDs: [UUID] = []
  /// Practices that were being saved, written down before the library changes. If the app is ended
  /// in between, the library tells at the next launch whether they were.
  var pending: [PendingPractice]?
  /// Set once a practice was saved. The clip is only still here because it couldn't be deleted.
  var isFinished: Bool?

  var expires: Date { keptUntil ?? lastUsed.addingTimeInterval(Self.retention) }
}

/// A practice on its way into the library, and the only take it can have by then.
struct PendingPractice: Codable, Equatable {
  let id: UUID
  let referenceID: UUID
}

/// Keeps each working clip and its record in its own folder, next to the library and never in it.
/// Files and Photos originals, saved phrases and voice drafts don't depend on anything here.
struct WorkingClips {
  let root: URL

  init(storageRoot: URL) {
    root = storageRoot.appendingPathComponent("WorkingClips", isDirectory: true)
  }

  func audioURL(_ id: UUID) -> URL { folder(id).appendingPathComponent("source.wav") }
  private func recordURL(_ id: UUID) -> URL { folder(id).appendingPathComponent("clip.json") }
  private func folder(_ id: UUID) -> URL {
    root.appendingPathComponent(id.uuidString, isDirectory: true)
  }

  /// The clip a staged file belongs to, or nil for a file kept somewhere else.
  func id(of audio: URL) -> UUID? {
    let folder = audio.deletingLastPathComponent()
    guard
      folder.deletingLastPathComponent().standardizedFileURL.path
        == root.standardizedFileURL.path
    else { return nil }
    return UUID(uuidString: folder.lastPathComponent)
  }

  func write(_ clip: WorkingClip) throws {
    try FileManager.default.createDirectory(
      at: folder(clip.id), withIntermediateDirectories: true)
    try JSONEncoder().encode(clip).write(to: recordURL(clip.id), options: .atomic)
  }

  func read(_ id: UUID) -> WorkingClip? {
    guard let data = try? Data(contentsOf: recordURL(id)),
      let clip = try? JSONDecoder().decode(WorkingClip.self, from: data), clip.id == id
    else { return nil }
    return clip
  }

  /// Every clip whose record can be read, usable or not.
  func records() -> [WorkingClip] { ids().compactMap(read) }

  private func ids() -> [UUID] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
    return names.compactMap(UUID.init(uuidString:))
  }

  /// True when nothing is left of it. The record goes last, so a clip that couldn't be deleted can
  /// still be told apart at the next try.
  @discardableResult
  func remove(_ id: UUID) -> Bool {
    try? FileManager.default.removeItem(at: audioURL(id))
    guard !FileManager.default.fileExists(atPath: audioURL(id).path) else { return false }
    try? FileManager.default.removeItem(at: folder(id))
    return !FileManager.default.fileExists(atPath: folder(id).path)
  }

  /// Every usable clip, oldest first. Call only once the library was read: clears expired clips,
  /// imports that were never finished and clips without sound. One that can't be read right now
  /// isn't offered, and is tried again at the next launch until its time is up.
  func recover(now: Date = Date()) -> [WorkingClip] {
    ids().compactMap { id -> WorkingClip? in
      guard var clip = read(id) else {
        // The sound may still be good, so an unreadable record waits its day out too.
        let changed =
          (try? FileManager.default.attributesOfItem(atPath: folder(id).path))?[
            .modificationDate] as? Date
        if let changed, now > changed.addingTimeInterval(WorkingClip.retention) { remove(id) }
        return nil
      }
      guard now < clip.expires else {
        remove(id)
        return nil
      }
      // An import still has its original. Only sound from another app exists nowhere else.
      guard clip.isReady || clip.source == .systemAudio else {
        remove(id)
        return nil
      }
      switch sound(of: clip) {
      case .none:
        remove(id)
        return nil
      case .unreadable: return nil
      case .usable: break
      }
      if clip.keptUntil == nil || !clip.isReady {
        clip.keptUntil = clip.expires
        clip.isReady = true
        try? write(clip)
      }
      return clip
    }
    .sorted { $0.lastUsed < $1.lastUsed }
  }

  private enum Sound { case usable, none, unreadable }

  /// A crash leaves the sound without its length, so that is put back first. Silence is looked for
  /// only in a clip that was never opened, because it means reading all of it.
  private func sound(of clip: WorkingClip) -> Sound {
    let url = audioURL(clip.id)
    guard FileManager.default.fileExists(atPath: url.path) else { return .none }
    let shortest = PracticeClipSelection.minimumDuration
    if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
      Double(size) < shortest * 48_000 * 2, !clip.isReady
    {
      return .none
    }
    if !Self.hasSound(url) {
      guard WaveFile.closeAfterCrash(url), Self.hasSound(url) else { return .unreadable }
    }
    if clip.isReady { return .usable }
    guard let audio = try? AudioImportService.waveform(from: url) else { return .unreadable }
    return audio.duration >= shortest && audio.peaks.contains { $0 > 1e-4 } ? .usable : .none
  }

  /// False for a file that is missing, empty or damaged.
  static func hasSound(_ url: URL) -> Bool {
    (try? AVAudioFile(forReading: url)).map { $0.length > 0 } ?? false
  }
}
