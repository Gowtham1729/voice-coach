import Foundation

/// Files from the share sheet that wait for Ichido to open. The share extension only adds to it and
/// the app only takes from it. Each file has a folder named after its share, which also becomes the
/// ID of its working clip, so one share can never turn into two clips.
struct SharedInbox: Sendable {
  struct File: Equatable, Sendable {
    let id: UUID
    let url: URL
    let sharedAt: Date
  }

  static let appGroup = "group.com.gowtham1729.ichido"
  static let retentionDays = 7
  static let limit = 10
  /// Room left on the iPhone for reading the sound of a file later.
  static let reserve: Int64 = 300_000_000

  let root: URL
  var freeSpace: @Sendable (URL) -> Int64? = {
    try? $0.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
      .volumeAvailableCapacityForImportantUsage
  }

  /// The one in the App Group. Nil in a build without that entitlement.
  static var live: SharedInbox? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup).map {
      SharedInbox(root: $0.appendingPathComponent("SharedClips", isDirectory: true))
    }
  }

  func hasRoom(for bytes: Int64 = 0) -> Bool {
    guard let free = freeSpace(root.deletingLastPathComponent()) else { return true }
    return free >= bytes + Self.reserve
  }

  // MARK: - Adding, from the extension

  /// Copies a file where the app doesn't look yet. The file it is given is never changed.
  func stage(_ file: URL, as id: UUID, name: String, fileExtension: String) throws -> URL {
    let values = try file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
    guard values.isRegularFile == true, let size = values.fileSize, size > 0 else {
      throw ShareProblem.unreadable
    }
    removeOld()
    guard files().count < Self.limit else { throw ShareProblem.inboxFull }
    guard hasRoom(for: Int64(size)) else { throw ShareProblem.noSpace }
    try? FileManager.default.removeItem(at: hidden(id))
    try FileManager.default.createDirectory(at: hidden(id), withIntermediateDirectories: true)
    var backup = URLResourceValues()
    backup.isExcludedFromBackup = true
    var folder = root
    try folder.setResourceValues(backup)
    let copy = hidden(id).appendingPathComponent(Self.safeName(name) + "." + fileExtension)
    try FileManager.default.copyItem(at: file, to: copy)
    return copy
  }

  /// One rename, so the app sees all of a file or nothing. Publishing a share again changes nothing.
  func publish(_ id: UUID) throws {
    if FileManager.default.fileExists(atPath: folder(id).path) { return discard(id) }
    try FileManager.default.moveItem(at: hidden(id), to: folder(id))
  }

  func discard(_ id: UUID) { try? FileManager.default.removeItem(at: hidden(id)) }

  // MARK: - Taking, from the app

  /// Oldest first.
  func files() -> [File] {
    contents(of: root).compactMap { folder -> File? in
      guard let id = UUID(uuidString: folder.lastPathComponent), let date = date(of: folder),
        let file = contents(of: folder).first(where: {
          (try? $0.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
        })
      else { return nil }
      return File(id: id, url: file, sharedAt: date)
    }
    .sorted { $0.sharedAt < $1.sharedAt }
  }

  /// Hidden first. If deleting is cut off, the file isn't offered again.
  func remove(_ id: UUID) {
    guard FileManager.default.fileExists(atPath: folder(id).path) else { return }
    try? FileManager.default.moveItem(at: folder(id), to: hidden(id))
    try? FileManager.default.removeItem(at: hidden(id))
    try? FileManager.default.removeItem(at: folder(id))
  }

  /// Clears files nobody opened in time and copies that were cut off. An extension is ended long
  /// before a day is over, so none of those is still being written.
  func removeOld(now: Date = Date()) {
    let day: TimeInterval = 24 * 3600
    for folder in contents(of: root) {
      guard let date = date(of: folder) else { continue }
      let isPublished = UUID(uuidString: folder.lastPathComponent) != nil
      let age = isPublished ? Double(Self.retentionDays) * day : day
      if now > date.addingTimeInterval(age) { try? FileManager.default.removeItem(at: folder) }
    }
  }

  // MARK: - Files

  private func folder(_ id: UUID) -> URL {
    root.appendingPathComponent(id.uuidString, isDirectory: true)
  }
  private func hidden(_ id: UUID) -> URL {
    root.appendingPathComponent(".\(id.uuidString)", isDirectory: true)
  }
  private func contents(of folder: URL) -> [URL] {
    (try? FileManager.default.contentsOfDirectory(
      at: folder, includingPropertiesForKeys: nil)) ?? []
  }
  private func date(of folder: URL) -> Date? {
    try? folder.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
  }

  /// The practice may be named after the file, so its name is kept, but never as a path.
  static func safeName(_ name: String) -> String {
    let unsafe = CharacterSet(charactersIn: "/:\\").union(.controlCharacters).union(.newlines)
    let cleaned = name.components(separatedBy: unsafe).joined(separator: " ")
      .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".")))
    return cleaned.isEmpty ? "Shared clip" : String(cleaned.prefix(60))
  }
}
