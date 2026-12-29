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
  @State private var video: NSItemProvider?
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
      // SwiftUI's photosPicker hands over a video while it is still closing. A screen opened then
      // gets a second back button and no title, so this waits until the picker is gone.
      .sheet(isPresented: isPresented(.photos), onDismiss: openVideo) {
        VideoPicker {
          video = $0
          source = nil
        }
        .ignoresSafeArea()
      }
      .onDisappear {
        opening?.cancel()
        opening = nil
      }
  }

  private func isPresented(_ picker: ImportSource) -> Binding<Bool> {
    Binding(get: { source == picker }, set: { if !$0, source == picker { source = nil } })
  }

  private func openVideo() {
    guard let video else { return }
    self.video = nil
    open { try await PickedClip.copy(video) }
  }

  /// Copies the clip first, because Files and Photos grant access only for a moment.
  private func open(_ copy: @escaping @MainActor () async throws -> PickedClip) {
    guard model.requireWritableLibrary() else { return }
    opening = Task {
      let picked = try? await copy()
      // The person may have gone elsewhere while a long video was copied.
      guard !Task.isCancelled else { return }
      opening = nil
      guard let picked else { return showError() }
      model.startMimic()
      model.importClip(picked)
    }
  }

  private func showError() {
    model.presentError(
      title: "Couldn’t open the clip", message: "Try another audio or video file.")
  }
}

/// Apple's picker for one video. It needs no access to the photo library.
private struct VideoPicker: UIViewControllerRepresentable {
  /// Called without a video when the person closes the picker.
  let onFinish: (NSItemProvider?) -> Void

  func makeUIViewController(context: Context) -> PHPickerViewController {
    var configuration = PHPickerConfiguration()
    configuration.filter = .videos
    let picker = PHPickerViewController(configuration: configuration)
    picker.delegate = context.coordinator
    return picker
  }

  func updateUIViewController(_ picker: PHPickerViewController, context: Context) {}
  func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

  @MainActor
  final class Coordinator: PHPickerViewControllerDelegate {
    private let onFinish: (NSItemProvider?) -> Void
    init(onFinish: @escaping (NSItemProvider?) -> Void) { self.onFinish = onFinish }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
      onFinish(results.first?.itemProvider)
    }
  }
}

extension AppModel {
  /// Holds on to the picked copy only until its sound was read, or couldn't be.
  @discardableResult
  func importClip(_ picked: PickedClip) -> Task<Void, Never>? {
    // The control can start a capture while a long video is still being copied.
    guard canRecordTake, let reading = prepareMimicReference(from: picked.url) else { return nil }
    return Task {
      await reading.value
      withExtendedLifetime(picked) {}
    }
  }
}

/// Ichido's own copy of a picked clip. It holds the whole video and its name, so it is deleted
/// with its last user, however that ends. The picked file itself is never touched.
final class PickedClip: Transferable, Sendable {
  let url: URL
  /// Only this copy is inside, so removing it can't take away another clip that is being read.
  private let folder: URL

  private init(named name: String, in root: URL) {
    folder = root.appendingPathComponent(UUID().uuidString)
    url = folder.appendingPathComponent(name)
  }

  deinit { try? FileManager.default.removeItem(at: folder) }

  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(importedContentType: .movie) { try stage($0.file) }
  }

  /// Off the main thread, because a file on a server or a drive can take a while.
  static func copy(_ source: URL, in root: URL = root) async throws -> PickedClip {
    try await Task.detached(priority: .userInitiated) {
      let granted = source.startAccessingSecurityScopedResource()
      defer { if granted { source.stopAccessingSecurityScopedResource() } }
      return try stage(source, in: root)
    }.value
  }

  @MainActor
  static func copy(_ video: NSItemProvider) async throws -> PickedClip {
    try await withCheckedThrowingContinuation { continuation in
      _ = video.loadTransferable(type: PickedClip.self) { continuation.resume(with: $0) }
    }
  }

  static let root = FileManager.default.temporaryDirectory.appendingPathComponent("picked-clips")

  /// At launch, for copies left by an app that was closed while reading one.
  static func removeCopies() { try? FileManager.default.removeItem(at: root) }

  private static func stage(_ source: URL, in root: URL = root) throws -> PickedClip {
    let picked = PickedClip(named: source.lastPathComponent, in: root)
    try FileManager.default.createDirectory(at: picked.folder, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: source, to: picked.url)
    return picked
  }
}
