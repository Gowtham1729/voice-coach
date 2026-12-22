import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers
import VoiceCoachCore
import VoiceCoachSession

/// The open practice. The model picks it and its take, so every way in lands here.
struct WorkspaceScreen: View {
  @EnvironmentObject private var model: AppModel
  @AppStorage("voiceCoach.confirmBeforeDelete") private var confirmBeforeDelete = true
  @State private var renaming: CoachingSession?
  @State private var deleting: CoachingSession?
  @State private var deletingTake: UUID?

  var body: some View {
    Group {
      if let session = model.selectedSession {
        if let reference = session.mimicReference {
          ReferencePracticeScreen(session: session, reference: reference)
        } else {
          TakeView()
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Studio.background)
    .navigationTitle(model.selectedSession.map(PracticeCatalog.title(of:)) ?? "")
    .navigationBarTitleDisplayMode(.inline)
    .navigationBarBackButtonHidden(!model.canNavigate)
    .toolbar(.hidden, for: .tabBar)
    .toolbar {
      if let session = model.selectedSession {
        ToolbarItem(placement: .topBarTrailing) {
          Menu("More", systemImage: "ellipsis") { menu(session) }
            .disabled(!model.canNavigate)
        }
      }
    }
    .choosesClip(when: model.destinationBeforeCreate.isWorkspace, model: model)
    .modifier(PracticeDialogs(renaming: $renaming, deleting: $deleting))
    .modifier(
      DeleteTakeDialog(
        takeID: $deletingTake,
        message: deleteTakeMessage
      ) { deleteTake($0) })
  }

  private var deleteTakeMessage: String {
    guard let session = model.selectedSession, session.takeCount == 1 else {
      return "The other takes stay. You can’t undo this."
    }
    return session.isMimic
      ? "The practice and its reference stay. You can’t undo this."
      : "This is the only take, so the practice is deleted too."
  }

  @ViewBuilder
  private func menu(_ session: CoachingSession) -> some View {
    Button("Rename…", systemImage: "pencil") { renaming = session }
    // In Practice nothing on screen says which take these would act on.
    if let take = model.selectedTake, !session.isMimic || model.mimicWorkspaceMode != .practice {
      let number = (session.takes.firstIndex { $0.id == take.id } ?? 0) + 1
      Section("Take \(number)") {
        ShareLink(
          item: SharedTake(url: take.audioURL, name: "Ichido take \(number)"),
          preview: SharePreview("Take \(number)")
        ) { Label("Share audio…", systemImage: "square.and.arrow.up") }
        ShareLink(
          item: SharedReport(text: model.report, name: "Ichido take \(number) report"),
          preview: SharePreview("Take \(number) report")
        ) { Label("Share report…", systemImage: "doc.text") }
        Button("Use as reference…", systemImage: "waveform.path") {
          model.useCurrentRecordingAsMimicReference()
        }
        Button("Delete take…", systemImage: "trash", role: .destructive) {
          if confirmBeforeDelete { deletingTake = take.id } else { deleteTake(take.id) }
        }
      }
    }
    if session.isMimic {
      Button("Re-transcribe reference", systemImage: "text.bubble") {
        model.retranscribeMimicReference()
      }
      .disabled(!model.canRetranscribe)
    }
    #if DEBUG
      if ProcessInfo.processInfo.environment["VOICECOACH_INJECT_TAKE"] != nil {
        Button("Inject QA take") { model.injectTakeFromEnvironment() }
      }
    #endif
    Section {
      ArchiveButton(session: session)
      Button("Delete practice…", systemImage: "trash", role: .destructive) {
        if confirmBeforeDelete { deleting = session } else { model.deleteSession(session.id) }
      }
    }
  }

  private func deleteTake(_ id: UUID) {
    guard let session = model.selectedSession else { return }
    model.deleteTake(sessionID: session.id, takeID: id)
  }
}

private struct SharedTake: Transferable {
  let url: URL
  let name: String

  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(exportedContentType: .wav) { SentTransferredFile($0.url) }
      .suggestedFileName { "\($0.name).wav" }
  }
}

/// The same JSON report the Mac app exports.
private struct SharedReport: Transferable {
  let text: String
  let name: String

  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .json) { Data($0.text.utf8) }
      .suggestedFileName { "\($0.name).json" }
  }
}

/// Listen, repeat, then review against the reference.
private struct ReferencePracticeScreen: View {
  @EnvironmentObject private var model: AppModel
  let session: CoachingSession
  let reference: MimicReference
  @State private var hidesWords = false

  private var referenceAvailable: Bool {
    FileManager.default.fileExists(atPath: reference.take.audioURL.path)
  }

  var body: some View {
    VStack(spacing: 0) {
      if !session.takes.isEmpty { header }
      if model.mimicWorkspaceMode != .practice, let take = model.selectedTake {
        if model.mimicWorkspaceMode == .compare { compare(take) } else { TakeView(embedded: true) }
      } else {
        practice
      }
    }
  }

  private var header: some View {
    VStack(spacing: 10) {
      Picker(
        "View",
        selection: Binding(
          get: { model.mimicWorkspaceMode }, set: { model.setMimicWorkspaceMode($0) })
      ) {
        Text("Practice").tag(MimicWorkspaceMode.practice)
        Text("Compare").tag(MimicWorkspaceMode.compare)
        Text("This take").tag(MimicWorkspaceMode.analysis)
      }
      .pickerStyle(.segmented)
      .disabled(!model.canNavigate)
      if model.mimicWorkspaceMode != .practice { TakeStrip(session: session) }
    }
    .padding(.horizontal, Studio.pagePadding)
    .padding(.vertical, 8)
  }

  private func compare(_ take: PracticeSession) -> some View {
    let comparison = MimicComparison.compare(reference: reference.take, attempt: take)
    return VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          MimicComparisonView(
            reference: reference.take, attempt: take, comparison: comparison,
            localeIdentifier: session.transcriptionLocaleIdentifier)
          MimicSoundsSection(session: session, reference: reference.take, take: take)
          TakeInsightsView(
            takeID: take.id, metrics: take.result.metrics,
            plan: model.coachingPlan(for: take, in: session))
        }
        .padding(.horizontal, Studio.pagePadding)
        .padding(.top, 8)
        .padding(.bottom, 20)
      }
      .id(take.id)
      MimicComparePlaybackRow(reference: reference.take, attempt: take, comparison: comparison)
        .padding(.horizontal, Studio.pagePadding)
        .padding(.vertical, 12)
        .transportBarBackground()
    }
  }

  private var practice: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          referenceCard
          if let notice = model.transcriptionNotice {
            Label(notice, systemImage: "info.circle")
              .font(.subheadline)
              .foregroundStyle(Studio.secondary)
          }
          if !referenceAvailable {
            Label(
              "The reference audio is missing. Earlier takes are still in Compare.",
              systemImage: "exclamationmark.triangle"
            )
            .font(.subheadline)
          }
          stylePicker
        }
        .padding(.horizontal, Studio.pagePadding)
        .padding(.vertical, 8)
      }
      bottomBar
    }
  }

  private var referenceCard: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        SectionEyebrow(text: "Reference")
        Spacer()
        if reference.take.transcription != nil {
          Button(
            hidesWords ? "Show words" : "Hide words",
            systemImage: hidesWords ? "eye" : "eye.slash"
          ) { hidesWords.toggle() }
          .font(.subheadline)
          .frame(minHeight: 44)
        }
      }
      .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      if hidesWords {
        Text("Say it from memory.")
          .font(.title.weight(.medium))
          .foregroundStyle(Studio.secondary)
      } else if let transcription = reference.take.transcription {
        MimicTranscriptText(
          transcription: transcription, activeIndex: activeWord(in: transcription),
          activeColor: Studio.accent
        ) { _, word in model.seekMimic(source: .reference, to: word.start) }
        .font(.title.weight(.medium))
        .lineSpacing(5)
        .fixedSize(horizontal: false, vertical: true)
      } else {
        Text("No transcript. You can still listen and record.")
          .foregroundStyle(Studio.secondary)
      }
      TakePlaybackRow(
        take: reference.take, large: true, waveformColor: Studio.referenceSeries,
        onPlay: { model.toggleMimicPlayback() },
        onSeek: { model.seekMimic(source: .reference, to: $0) },
        onScrub: { model.playbackTime = $0 }
      )
      .disabled(!referenceAvailable || model.mimicPhase != .ready)
    }
    .padding(18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .studioCard()
  }

  private func activeWord(in transcription: TranscriptionResult) -> Int? {
    guard model.isPlaying || model.playbackTime > 0, model.mimicPlaybackSource == .reference
    else { return nil }
    return transcription.words.firstIndex {
      model.playbackTime >= $0.start && model.playbackTime < $0.end
    }
  }

  private var stylePicker: some View {
    VStack(alignment: .leading, spacing: 10) {
      Picker(
        "Practice style",
        selection: Binding(
          get: { session.mimicStyle ?? .listenAndRepeat }, set: { model.updateMimicStyle($0) })
      ) {
        ForEach(MimicStyle.allCases) { Text($0.title).tag($0) }
      }
      .pickerStyle(.segmented)
      .disabled(model.mimicPhase != .ready)
      Text(
        session.mimicStyle == .speakAlong
          ? "Speak with the reference. Use headphones to keep it out of your recording."
          : "Listen to the reference, then record your version."
      )
      .font(.subheadline)
      .foregroundStyle(Studio.secondary)
    }
  }

  @ViewBuilder
  private var bottomBar: some View {
    if model.isRecording || model.isAnalyzing || model.mimicPhase == .analyzing {
      RecordingBar()
    } else {
      VStack(spacing: 8) {
        switch model.mimicPhase {
        case .playingReference:
          waiting("Listen…", detail: "Then a 2-second count before recording.") {
            model.stopPlayback()
          }
        case .countIn(let number):
          waiting("\(number)", detail: "Get ready to speak.") { model.cancelMimicCountIn() }
        default:
          if model.hasPendingMimicWork {
            Text("This take isn’t saved yet.").font(.headline)
            Button("Retry saving") { model.retryPendingMimicWork() }.mainAction()
          } else {
            readyActions
          }
        }
      }
      .padding(.horizontal, 20)
      .padding(.top, 14)
      .padding(.bottom, 8)
      .frame(maxWidth: .infinity, minHeight: 150)
      .transportBarBackground()
    }
  }

  private var readyActions: some View {
    VStack(spacing: 4) {
      RoundAction(title: "Record take", symbol: "mic.fill", color: Color("BrandFill")) {
        record(skipReference: false)
      }
      if session.mimicStyle != .speakAlong {
        Button("Record without listening") { record(skipReference: true) }
          .font(.subheadline)
          .frame(minHeight: 44)
      }
    }
    .disabled(!referenceAvailable || model.isRequestingPermission)
  }

  private func waiting(
    _ title: String, detail: String, cancel: @escaping () -> Void
  ) -> some View {
    VStack(spacing: 6) {
      Text(title).font(.largeTitle.weight(.semibold).monospacedDigit())
        .contentTransition(.numericText())
      Text(detail).font(.subheadline).foregroundStyle(Studio.secondary)
      Button("Cancel", action: cancel).frame(minHeight: 44)
    }
  }

  private func record(skipReference: Bool) {
    model.stopPlayback()
    model.startMimicPractice(skipReference: skipReference)
  }
}
