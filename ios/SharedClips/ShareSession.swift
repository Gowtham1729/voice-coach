import AVFoundation
import Foundation
import Observation
import UniformTypeIdentifiers

enum ShareProblem: Error, Equatable {
  case unsupported, notDelivered, unreadable, noAudio, noSpace, inboxFull, unavailable
}

/// One use of Ichido in the share sheet: copies one audio or video file to the inbox. Only the
/// extension runs it. The app has it too, so that its tests can follow a file all the way.
@MainActor
@Observable
final class ShareSession {
  enum Phase: Equatable {
    case copying, saved
    case failed(ShareProblem)
  }

  private(set) var phase = Phase.copying
  private(set) var progress = Progress(totalUnitCount: 1)

  @ObservationIgnored private let items: [NSExtensionItem]
  @ObservationIgnored private let inbox: SharedInbox?
  /// Stays the same when trying again, so a share that did arrive isn't added twice.
  @ObservationIgnored private let id = UUID()
  @ObservationIgnored private var task: Task<Void, Never>?

  init(items: [NSExtensionItem], inbox: SharedInbox?) {
    self.items = items
    self.inbox = inbox
  }

  /// Also tries again after a problem.
  @discardableResult
  func start() -> Task<Void, Never>? {
    guard task == nil, phase != .saved else { return nil }
    phase = .copying
    progress = Progress(totalUnitCount: 1)
    let task = Task {
      do {
        try await copy()
        phase = .saved
      } catch {
        inbox?.discard(id)
        if !Task.isCancelled { phase = .failed(Self.problem(error)) }
      }
      self.task = nil
    }
    self.task = task
    return task
  }

  /// Nothing reaches the app after this, however late the file arrives.
  func cancel() {
    task?.cancel()
    progress.cancel()
  }

  private func copy() async throws {
    guard let inbox else { throw ShareProblem.unavailable }
    guard let (provider, type) = Self.media(in: items) else { throw ShareProblem.unsupported }
    let file = try await Self.stage(provider, type, in: inbox, as: id, progress: progress)
    try await Self.requireSound(in: file)
    try Task.checkCancellation()
    try inbox.publish(id)
  }

  /// The only file of the share, or nil when there are several or it is something else, like a link.
  static func media(in items: [NSExtensionItem]) -> (NSItemProvider, UTType)? {
    let providers = items.flatMap { $0.attachments ?? [] }
    guard providers.count == 1, let provider = providers.first else { return nil }
    let type = provider.registeredTypeIdentifiers.lazy.compactMap { UTType($0) }
      .first { $0.conforms(to: .audio) || $0.conforms(to: .movie) }
    return type.map { (provider, $0) }
  }

  /// The system deletes the file it hands over as soon as the handler returns, so it is copied
  /// inside. A file from iCloud is downloaded first, which `progress` follows.
  private static func stage(
    _ provider: NSItemProvider, _ type: UTType, in inbox: SharedInbox, as id: UUID,
    progress: Progress
  ) async throws -> URL {
    let name = await name(of: provider)
    return try await withCheckedThrowingContinuation { continuation in
      let loading = provider.loadFileRepresentation(forTypeIdentifier: type.identifier) {
        file, _ in
        continuation.resume(
          with: Result {
            guard !progress.isCancelled else { throw CancellationError() }
            guard let file else { throw ShareProblem.notDelivered }
            return try inbox.stage(
              file, as: id, name: name ?? ownName(of: file, type: type) ?? "",
              fileExtension: fileExtension(of: file, type: type))
          })
      }
      progress.addChild(loading, withPendingUnitCount: 1)
    }
  }

  /// The file that is handed over may be named after its type, so its own name is asked for.
  private static func name(of provider: NSItemProvider) async -> String? {
    if let suggested = provider.suggestedName, !suggested.isEmpty {
      let name = suggested as NSString
      let isExtension = UTType(filenameExtension: name.pathExtension)?.isDeclared == true
      return isExtension ? name.deletingPathExtension : suggested
    }
    guard provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) else { return nil }
    return await withCheckedContinuation { continuation in
      _ = provider.loadObject(ofClass: URL.self) { url, _ in
        continuation.resume(returning: url?.deletingPathExtension().lastPathComponent)
      }
    }
  }

  /// Nil when the system made it up from the type, like “QuickTime movie”.
  private nonisolated static func ownName(of file: URL, type: UTType) -> String? {
    let name = file.deletingPathExtension().lastPathComponent
    return name == type.localizedDescription ? nil : name
  }

  /// Ichido tells sound from video by the extension, so a missing or unrelated one is replaced.
  private nonisolated static func fileExtension(of file: URL, type: UTType) -> String {
    if let own = UTType(filenameExtension: file.pathExtension),
      own.conforms(to: .audio) || own.conforms(to: .movie)
    {
      return file.pathExtension.lowercased()
    }
    return type.preferredFilenameExtension ?? (type.conforms(to: .movie) ? "mov" : "m4a")
  }

  /// Reads only what the file says about itself. Whether anything can be heard is for the app.
  private nonisolated static func requireSound(in file: URL) async throws {
    if let audio = try? AVAudioFile(forReading: file), audio.length > 0 { return }
    let asset = AVURLAsset(url: file)
    guard let (tracks, isProtected) = try? await asset.load(.tracks, .hasProtectedContent),
      !tracks.isEmpty, !isProtected
    else { throw ShareProblem.unreadable }
    guard tracks.contains(where: { $0.mediaType == .audio }) else { throw ShareProblem.noAudio }
  }

  private static func problem(_ error: any Error) -> ShareProblem {
    if let problem = error as? ShareProblem { return problem }
    return (error as? CocoaError)?.code == .fileWriteOutOfSpace ? .noSpace : .notDelivered
  }
}
