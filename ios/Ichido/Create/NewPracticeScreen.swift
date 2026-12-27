import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VoiceCoachCore

/// Choose what to practice. Nothing plays, records or asks for access from here by itself.
struct NewPracticeScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @AppStorage(DeviceAudioIntro.key) private var audioPromptExplained = false
  @State private var choosesFile = false
  @State private var video: PhotosPickerItem?
  @State private var isOpening = false
  @State private var opening: Task<Void, Never>?

  var body: some View {
    StudioList {
      Section {
        LinkRow(
          title: "Choose a file", detail: "Audio or video from Files", symbol: "folder",
          showsChevron: false
        ) { choosesFile = true }
        PhotosPicker(selection: $video, matching: .videos) {
          RowLabel(
            title: "Choose a video", detail: "Use the sound from Photos",
            symbol: "photo.on.rectangle")
        }
        if DeviceAudio.isAvailable {
          LinkRow(
            title: "Record iPhone audio",
            detail: "Another app’s sound only. iOS will ask to share your screen.",
            symbol: "speaker.wave.2", showsChevron: false, action: recordAudio)
        }
        LinkRow(
          title: "Try the sample", detail: "Short English sentence · Synthetic voice",
          symbol: "waveform", action: app.openSample)
      } header: {
        Eyebrow("Use a reference")
      }
      Section {
        LinkRow(
          title: "Write a line", detail: "Read a sentence aloud", symbol: "square.and.pencil"
        ) { app.path.append(.writeLine) }
        LinkRow(title: "Free speech", detail: "Speak without a script", symbol: "mic") {
          app.start(.freeSpeech)
        }
      } header: {
        Eyebrow("Use your own words")
      }
      Section {
        LanguageRow(symbol: "globe")
        if !model.systemTranscriptionStatus.isReady { SpeechModelRow() }
      } header: {
        Eyebrow("Spoken language")
      } footer: {
        Footnote("You can listen and record even if transcription is unavailable.")
      }
    }
    .disabled(!model.canRecordTake || isOpening)
    .overlay { if isOpening { ProgressView("Opening the clip…").padding(24).studioCard() } }
    .onDisappear { opening?.cancel() }
    .navigationTitle("New practice")
    .navigationBarTitleDisplayMode(.inline)
    .fileImporter(
      isPresented: $choosesFile, allowedContentTypes: AudioImportService.allowedContentTypes
    ) { result in
      switch result {
      case .success(let url): open { try await PickedMovie.copy(url) }
      case .failure: showOpenError()
      }
    }
    .onChange(of: video) { _, item in
      guard let item else { return }
      video = nil
      open { try await item.loadTransferable(type: PickedMovie.self)?.url }
    }
  }

  private func recordAudio() {
    if audioPromptExplained {
      model.captureMimicReferencePressed()
    } else {
      app.path.append(.deviceAudioIntro)
    }
  }

  /// Copies the clip first, because Files and Photos grant access only for a moment.
  private func open(_ copy: @escaping @Sendable () async throws -> URL?) {
    guard model.requireWritableLibrary() else { return }
    isOpening = true
    opening = Task {
      let url = try? await copy()
      // The person may have gone back while a long video was copied.
      guard !Task.isCancelled else { return }
      isOpening = false
      guard let url else { return showOpenError() }
      model.startMimic()
      model.prepareMimicReference(from: url)
    }
  }

  private func showOpenError() {
    model.presentError(
      title: "Couldn’t open the clip", message: "Try another audio or video file.")
  }
}

/// A picked clip, copied into one temporary folder that the next pick replaces.
struct PickedMovie: Transferable {
  let url: URL

  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(importedContentType: .movie) { PickedMovie(url: try stage($0.file)) }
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

struct WriteLineScreen: View {
  @Environment(AppState.self) private var app
  /// Kept until the first take of this line is saved, also when the app closes.
  @AppStorage(LineDraft.key) private var line = ""
  @FocusState private var isFocused: Bool

  var body: some View {
    let draft = LineDraft(line)
    CardPage {
      VStack(alignment: .leading, spacing: 10) {
        Eyebrow("Your line")
        TextField("I’d like a table for two, please.", text: $line, axis: .vertical)
          .font(.title2.weight(.semibold))
          .lineLimit(3...10)
          .focused($isFocused)
      }
      .card()
    }
    .navigationTitle("Write a line")
    .onChange(of: line) { UserDefaults.standard.removeObject(forKey: LineDraft.revisionKey) }
    .onAppear { isFocused = line.isEmpty }
    .bottomAction {
      VStack(spacing: 8) {
        // Here and not in a keyboard toolbar: with a pinned button below the text, that toolbar
        // sends SwiftUI's layout into an endless loop on iOS 27.
        HStack {
          Text(draft.message)
            .font(.subheadline)
            .foregroundStyle(draft.isTooLong ? Phone.recordText : Studio.secondary)
          Spacer()
          if isFocused { TextButton(title: "Done") { isFocused = false } }
        }
        .frame(minHeight: 44)
        Button {
          isFocused = false
          let revision = UUID().uuidString
          UserDefaults.standard.set(revision, forKey: LineDraft.revisionKey)
          app.start(.line(draft.text), lineRevision: revision)
        } label: {
          Text("Continue").fontWeight(.semibold).frame(maxWidth: .infinity)
        }
        .mainAction()
        .disabled(!draft.isReady)
      }
    }
  }
}

/// A sentence to read, from 1 to 30 words.
struct LineDraft {
  static let key = "ichido.lineDraft"
  static let revisionKey = "ichido.lineRevision"

  static func clearIfSaved(_ draft: TakeDraft, defaults: UserDefaults = .standard) {
    guard let line = draft.newPractice?.line, let revision = draft.lineRevision,
      defaults.string(forKey: revisionKey) == revision,
      LineDraft(defaults.string(forKey: key) ?? "").text == line
    else { return }
    defaults.removeObject(forKey: key)
    defaults.removeObject(forKey: revisionKey)
  }

  static let limit = 30
  let text: String
  let words: Int

  init(_ line: String) {
    text = line.trimmingCharacters(in: .whitespacesAndNewlines)
    words = PracticeWords.count(text)
  }

  var isTooLong: Bool { words > Self.limit }
  var isReady: Bool { words > 0 && !isTooLong }

  var message: String {
    let extra = words - Self.limit
    if extra > 0 { return "Remove \(extra) \(extra == 1 ? "word" : "words") to continue" }
    return "\(words) of \(Self.limit) words"
  }
}

/// The language of new practices, picked from a list of its own.
struct LanguageRow: View {
  var symbol: String?
  @ScaledMetric(relativeTo: .title3) private var symbolWidth: CGFloat = 28

  var body: some View {
    HStack(spacing: 12) {
      if let symbol {
        Image(systemName: symbol).font(.title3).foregroundStyle(Studio.accent)
          .frame(width: symbolWidth)
          .accessibilityHidden(true)
      }
      SpeechLanguagePicker(title: "Language").pickerStyle(.navigationLink)
    }
  }
}

/// Shown when transcripts need attention: a download, or a language Apple doesn't cover.
struct SpeechModelRow: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    switch model.systemTranscriptionStatus {
    case .ready:
      LabeledContent("Speech model", value: "Ready")
    case .needsDownload(let locale):
      let language = TranscriptionLanguagePreference.displayName(for: locale)
      LinkRow(
        title: "Download \(language)",
        detail: "Needed once, to turn speech into text on this iPhone.",
        symbol: "arrow.down.circle", showsChevron: false,
        action: model.ensureSystemTranscriptionAssets)
    case .downloading:
      HStack(spacing: 12) {
        ProgressView()
        Text(model.systemTranscriptionStatus.settingsFooter).foregroundStyle(Studio.secondary)
      }
    case .unavailable(let message):
      if !model.isCheckingSpeechLanguages {
        Text(message).font(.subheadline).foregroundStyle(Studio.secondary)
      }
    }
  }
}
