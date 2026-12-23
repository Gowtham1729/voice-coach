import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VoiceCoachCore

struct NewPracticeScreen: View {
  @EnvironmentObject private var model: AppModel
  @State private var choosesFile = false
  @State private var video: PhotosPickerItem?
  @State private var writes = false
  @State private var explainsAudio = false
  @AppStorage("ichido.audioPromptExplained") private var audioPromptExplained = false
  @State private var opening = false

  var body: some View {
    NavigationStack {
      StudioList {
        Section {
          Button {
            choosesFile = true
          } label: {
            RowLabel(
              title: "Choose a file", detail: "Audio or video from Files.", symbol: "folder")
          }
          PhotosPicker(selection: $video, matching: .videos) {
            RowLabel(
              title: "Choose a video", detail: "Ichido uses only its sound.",
              symbol: "photo.on.rectangle")
          }
          if DeviceAudio.isAvailable {
            Button {
              if audioPromptExplained {
                model.captureMimicReferencePressed()
              } else {
                explainsAudio = true
              }
            } label: {
              RowLabel(
                title: "Record iPhone audio", detail: "The sound of a clip in another app.",
                symbol: "speaker.wave.2")
            }
          }
          Button(action: openSample) {
            RowLabel(
              title: "Try the sample", detail: "One short English sentence.", symbol: "sparkles")
          }
        } header: {
          Text("Sound like a clip")
        } footer: {
          Text("Ichido finds the phrases in the clip. You pick the ones to practice.")
        }

        Section("Use your own words") {
          Button {
            model.startHomeRecording()
          } label: {
            RowLabel(
              title: "Record yourself", detail: "Speak freely and see how you sound.",
              symbol: "mic")
          }
          Button {
            writes = true
          } label: {
            RowLabel(
              title: "Write a line", detail: "Write a sentence, then read it out loud.",
              symbol: "square.and.pencil")
          }
        }

        Section {
          SpeechLanguagePicker()
          SpeechModelRow()
        } footer: {
          Text("The language spoken in new clips and recordings.")
        }
      }
      .disabled(!model.canStartQuickPractice || opening)
      .overlay { if opening { ProgressView("Opening the video…").padding(24).studioCard() } }
      .navigationTitle("New practice")
      // The clip screen closes here as the new practice opens in Library, and would bring the
      // tabs back on top of it.
      .toolbar(model.destination.isWorkspace ? .hidden : .automatic, for: .tabBar)
      .navigationDestination(isPresented: $writes) { WriteLineScreen() }
      .navigationDestination(isPresented: $explainsAudio) { DeviceAudioIntroScreen() }
      .choosesClip(when: !model.destinationBeforeCreate.isWorkspace, model: model)
      .onChange(of: model.destination) { _, new in if new.isWorkspace { writes = false } }
      .onChange(of: model.isCapturingMimicReference) { _, capturing in
        guard capturing else { return }
        audioPromptExplained = true
        explainsAudio = false
      }
    }
    .fileImporter(
      isPresented: $choosesFile, allowedContentTypes: AudioImportService.allowedContentTypes
    ) { result in
      switch result {
      case .success(let url): openFile(url)
      case .failure: showOpenError()
      }
    }
    .onChange(of: video) { _, item in
      guard let item else { return }
      video = nil
      opening = true
      Task {
        let movie = try? await item.loadTransferable(type: PickedMovie.self)
        opening = false
        if let movie { open(movie.url) } else { showOpenError() }
      }
    }
  }

  private func openSample() {
    guard let url = Bundle.main.url(forResource: "Sample sentence", withExtension: "caf") else {
      return
    }
    open(url)
  }

  /// Files grants access only for a moment, so take a copy first.
  private func openFile(_ url: URL) {
    let granted = url.startAccessingSecurityScopedResource()
    defer { if granted { url.stopAccessingSecurityScopedResource() } }
    do { open(try PickedMovie.stage(url)) } catch { showOpenError() }
  }

  private func open(_ url: URL) {
    model.startMimic()
    model.prepareMimicReference(from: url)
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

  static func stage(_ source: URL) throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("picked-clip")
    try? FileManager.default.removeItem(at: folder)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let copy = folder.appendingPathComponent(source.lastPathComponent)
    try FileManager.default.copyItem(at: source, to: copy)
    return copy
  }
}

/// Shown only when transcripts need attention: a download, or a language Apple doesn't cover.
struct SpeechModelRow: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    switch model.systemTranscriptionStatus {
    case .ready:
      EmptyView()
    case .needsDownload(let locale):
      let language = TranscriptionLanguagePreference.displayName(for: locale)
      Button(action: model.ensureSystemTranscriptionAssets) {
        RowLabel(
          title: "Download \(language)",
          detail: "Needed once, to turn speech into text on this iPhone.",
          symbol: "arrow.down.circle")
      }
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

private struct WriteLineScreen: View {
  @EnvironmentObject private var model: AppModel
  @State private var line = ""
  @FocusState private var focused: Bool

  private var clean: String { line.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var wordCount: Int { clean.split(whereSeparator: \.isWhitespace).count }
  private let limit = 30

  var body: some View {
    StudioList {
      Section {
        TextField("I’d like a table for two, please.", text: $line, axis: .vertical)
          .font(.title3)
          .lineLimit(3...8)
          .focused($focused)
      } footer: {
        Text(
          wordCount > limit
            ? "That’s \(wordCount) words. Use \(limit) or fewer."
            : "One or two sentences work best. The practice is saved after your first take."
        )
        .foregroundStyle(wordCount > limit ? Color.red : Studio.secondary)
      }
    }
    .toolbar(.hidden, for: .tabBar)
    .navigationTitle("Write a line")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear { focused = true }
    .safeAreaInset(edge: .bottom) {
      Button {
        focused = false
        model.startHomeRecording(line: clean)
      } label: {
        Label("Record this line", systemImage: "mic.fill").fontWeight(.semibold)
          .frame(maxWidth: .infinity)
      }
      .mainAction()
      .disabled(clean.isEmpty || wordCount > limit || !model.canStartQuickPractice)
      .padding()
      .background(Studio.background)
    }
  }
}
