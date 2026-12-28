import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VoiceCoachCore

enum ImportSource { case files, photos }

extension View {
  /// Opens a picker, copies what was picked and moves on to Choose a phrase. Closing the picker
  /// changes nothing.
  func clipImporter(_ source: Binding<ImportSource?>) -> some View {
    modifier(ClipImporter(source: source))
  }
}

private struct ClipImporter: ViewModifier {
  @EnvironmentObject private var model: AppModel
  @Binding var source: ImportSource?
  @State private var video: PhotosPickerItem?
  @State private var opening: Task<Void, Never>?

  func body(content: Content) -> some View {
    content
      .disabled(opening != nil)
      .overlay {
        if opening != nil { ProgressView("Opening the clip…").padding(24).studioCard() }
      }
      .fileImporter(
        isPresented: isPresented(.files),
        allowedContentTypes: AudioImportService.allowedContentTypes
      ) { result in
        switch result {
        case .success(let url): open { try await PickedClip.copy(url) }
        case .failure: showError()
        }
      }
      .photosPicker(isPresented: isPresented(.photos), selection: $video, matching: .videos)
      .onChange(of: video) { _, item in
        guard let item else { return }
        video = nil
        open { try await item.loadTransferable(type: PickedClip.self)?.url }
      }
      .onDisappear {
        opening?.cancel()
        opening = nil
      }
  }

  private func isPresented(_ picker: ImportSource) -> Binding<Bool> {
    Binding(get: { source == picker }, set: { if !$0, source == picker { source = nil } })
  }

  /// Copies the clip first, because Files and Photos grant access only for a moment.
  private func open(_ copy: @escaping @Sendable () async throws -> URL?) {
    guard model.requireWritableLibrary() else { return }
    opening = Task {
      let url = try? await copy()
      // The person may have gone elsewhere while a long video was copied.
      guard !Task.isCancelled else { return }
      opening = nil
      guard let url else { return showError() }
      model.startMimic()
      model.prepareMimicReference(from: url)
    }
  }

  private func showError() {
    model.presentError(
      title: "Couldn’t open the clip", message: "Try another audio or video file.")
  }
}

/// A picked clip, copied into one temporary folder that is emptied at the next launch.
struct PickedClip: Transferable {
  let url: URL

  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(importedContentType: .movie) { PickedClip(url: try stage($0.file)) }
  }

  /// Off the main thread, because a file on a server or a drive can take a while.
  static func copy(_ source: URL) async throws -> URL {
    try await Task.detached(priority: .userInitiated) {
      let granted = source.startAccessingSecurityScopedResource()
      defer { if granted { source.stopAccessingSecurityScopedResource() } }
      return try stage(source)
    }.value
  }

  private static let folder = FileManager.default.temporaryDirectory
    .appendingPathComponent("picked-clips")

  /// At launch, when no clip is being read any more.
  static func removeCopies() { try? FileManager.default.removeItem(at: folder) }

  /// A folder for each, so choosing another clip can't take away one that is still being read.
  private static func stage(_ source: URL) throws -> URL {
    let folder = folder.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let copy = folder.appendingPathComponent(source.lastPathComponent)
    try FileManager.default.copyItem(at: source, to: copy)
    return copy
  }
}
