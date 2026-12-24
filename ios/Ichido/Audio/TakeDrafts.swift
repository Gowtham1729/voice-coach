import AVFoundation
import Foundation
import VoiceCoachCore
import VoiceCoachSession

/// A recording that isn't in the library yet, with everything needed to save it later.
struct TakeDraft: Codable, Identifiable, Equatable {
  /// The take keeps this identity through every retry, so saving twice can't make two takes.
  let id: UUID
  let sessionID: UUID
  let createdAt: Date
  /// Set when the first take also creates its practice.
  var newPractice: NewPractice?
  var lineRevision: String?
  var style: MimicStyle
  /// The suggestion that was on screen when recording started.
  var target: TargetFocus?
  var localeIdentifier: String?
  /// True until the person taps Stop, so a recording cut short by anything counts as partial.
  /// On disk this is `TakeDrafts`' marker file, not this value.
  var isPartial = true
}

/// A practice that has no library entry until its first take is saved.
enum NewPractice: Codable, Equatable, Hashable {
  case line(String)
  case freeSpeech

  var line: String? {
    if case .line(let text) = self { return text }
    return nil
  }
}

/// Keeps each recording and its record in its own folder until the library has the take.
/// The microphone writes here first, so the original audio survives a failed save or a relaunch.
@MainActor
struct TakeDrafts {
  let root: URL

  init(storageRoot: URL) {
    root = storageRoot.appendingPathComponent("Drafts", isDirectory: true)
  }

  func audioURL(_ id: UUID) -> URL { folder(id).appendingPathComponent("recording.wav") }
  private func recordURL(_ id: UUID) -> URL { folder(id).appendingPathComponent("draft.json") }
  /// Exists until the person taps Stop. Removing a file still works when the iPhone is full.
  private func openMarker(_ id: UUID) -> URL { folder(id).appendingPathComponent("open") }
  private func folder(_ id: UUID) -> URL {
    root.appendingPathComponent(id.uuidString, isDirectory: true)
  }

  func write(_ draft: TakeDraft) throws {
    try FileManager.default.createDirectory(
      at: folder(draft.id), withIntermediateDirectories: true)
    if draft.isPartial {
      try Data().write(to: openMarker(draft.id))
    } else {
      try? FileManager.default.removeItem(at: openMarker(draft.id))
    }
    try JSONEncoder().encode(draft).write(to: recordURL(draft.id), options: .atomic)
  }

  func remove(_ id: UUID) { try? FileManager.default.removeItem(at: folder(id)) }

  /// True only when both files can really be opened again after a relaunch.
  func canRecover(_ id: UUID) -> Bool { read(id) != nil && hasAudio(id) }

  func hasAudio(_ id: UUID) -> Bool {
    guard let file = try? AVAudioFile(forReading: audioURL(id)) else { return false }
    return file.length > 0
  }

  private func read(_ id: UUID) -> TakeDraft? {
    guard let data = try? Data(contentsOf: recordURL(id)) else { return nil }
    var draft = try? JSONDecoder().decode(TakeDraft.self, from: data)
    draft?.isPartial = FileManager.default.fileExists(atPath: openMarker(id).path)
    return draft?.id == id ? draft : nil
  }

  struct Recovery {
    var drafts: [TakeDraft] = []
    var needsRetry = false
  }

  /// Only an absent or verified empty file is disposable. Permission errors, damaged headers
  /// and missing metadata can all leave useful audio behind.
  func recoverAll() -> Recovery {
    var result = Recovery()
    let manager = FileManager.default
    let names: [String]
    do {
      names = try manager.contentsOfDirectory(atPath: root.path)
    } catch CocoaError.fileReadNoSuchFile {
      return result
    } catch {
      result.needsRetry = true
      return result
    }
    for id in names.compactMap(UUID.init(uuidString:)) {
      let url = audioURL(id)
      do {
        let info = try manager.attributesOfItem(atPath: url.path)
        if info[.type] as? FileAttributeType == .typeRegular, info[.size] as? Int == 0 {
          remove(id)
          continue
        }
      } catch CocoaError.fileReadNoSuchFile {
        remove(id)
        continue
      } catch {
        result.needsRetry = true
        continue
      }
      guard let draft = read(id), hasAudio(id) || repair(url) else {
        result.needsRetry = true
        continue
      }
      result.drafts.append(draft)
    }
    result.drafts.sort { $0.createdAt < $1.createdAt }
    return result
  }

  /// A crash can leave length fields unset. Verify a separate copy before replacing the original.
  private func repair(_ original: URL) -> Bool {
    let copy = original.deletingLastPathComponent().appendingPathComponent("repair.wav")
    let manager = FileManager.default
    defer { try? manager.removeItem(at: copy) }
    do {
      try Data(contentsOf: original).write(to: copy, options: .atomic)
      guard WaveFile.closeAfterCrash(copy), try AVAudioFile(forReading: copy).length > 0
      else { return false }
      try Data(contentsOf: copy).write(to: original, options: .atomic)
      return true
    } catch {
      return false
    }
  }
}

/// A WAV file learns its length only when it is closed. After a crash it says it is empty, although
/// the sound is there.
enum WaveFile {
  /// Writes the real length into the file. A failure does not tell us whether the audio is empty.
  static func closeAfterCrash(_ url: URL) -> Bool {
    guard let file = try? FileHandle(forUpdating: url) else { return false }
    defer { try? file.close() }
    guard let end = try? file.seekToEnd(), let riff = read(file, at: 0),
      riff.id == "RIFF"
    else { return false }
    var position: UInt64 = 12
    while let chunk = read(file, at: position) {
      let start = position + 8
      if chunk.id == "data" {
        guard end > start, end <= UInt64(UInt32.max) else { return false }
        return write(UInt32(end - start), to: file, at: position + 4)
          && write(UInt32(end - 8), to: file, at: 4)
      }
      position = start + UInt64(chunk.size) + UInt64(chunk.size % 2)
    }
    return false
  }

  private static func read(_ file: FileHandle, at offset: UInt64) -> (id: String, size: UInt32)? {
    guard (try? file.seek(toOffset: offset)) != nil,
      let data = try? file.read(upToCount: 8), data.count == 8
    else { return nil }
    let size = data.suffix(4).reversed().reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
    return (String(decoding: data.prefix(4), as: UTF8.self), size)
  }

  private static func write(_ value: UInt32, to file: FileHandle, at offset: UInt64) -> Bool {
    let bytes = withUnsafeBytes(of: value.littleEndian) { Data($0) }
    return (try? file.seek(toOffset: offset)) != nil && (try? file.write(contentsOf: bytes)) != nil
  }
}
