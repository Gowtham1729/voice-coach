import SwiftUI
import UIKit
import VoiceCoachCore
import VoiceCoachSession

/// The reference, every recording made with it, and the microphone.
struct PracticeScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @Environment(\.scenePhase) private var scenePhase
  @State private var waitingReference: UUID?
  @State private var confirmsLeaving = false
  @State private var confirmsDiscard = false

  var body: some View {
    let recorder = app.recorder
    Group {
      if let draft = app.draft, !recorder.isBusy {
        SaveTakeScreen(draft: draft, confirmsLeaving: $confirmsLeaving)
      } else {
        practice
      }
    }
    .background(Studio.background)
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
    // While a recording is being made, Stop and Discard are the only ways out.
    .navigationBarBackButtonHidden(recorder.isBusy || leavingLosesDraft)
    .toolbar { toolbar }
    // The 90-second limit or a call can end the recording while the question is open.
    .onChange(of: recorder.isLive) { confirmsDiscard = false }
    .alert("Discard this recording?", isPresented: $confirmsDiscard) {
      Button("Cancel", role: .cancel) {}
      Button("Discard", role: .destructive) { app.discardRecording() }
    } message: {
      Text(
        app.session == nil
          ? "The recording will be deleted. You can’t undo this."
          : app.session?.isMimic == true
            ? "Your reference and earlier recordings stay in Library."
            : "Your earlier recordings stay in Library.")
    }
  }

  @ToolbarContentBuilder
  private var toolbar: some ToolbarContent {
    switch app.recorder.phase {
    case .starting:
      ToolbarItem(placement: .topBarLeading) {
        Button("Cancel", action: app.recorder.cancel)
      }
    case .recording:
      ToolbarItem(placement: .topBarLeading) {
        Button("Discard…") { confirmsDiscard = true }.tint(Phone.recordText)
      }
    case .saving: ToolbarItemGroup {}
    case .ready:
      if leavingLosesDraft {
        ToolbarItem(placement: .topBarLeading) {
          Button("Back", systemImage: "chevron.left") { confirmsLeaving = true }
        }
      }
      if let session = app.session, app.draft == nil {
        if scenePhase == .active, !reduceMotion, !voiceOver,
          let reveal = PracticeTitleReveal(
            app: app, title: title, waitingReference: waitingReference)
        {
          ToolbarItem(placement: .principal) {
            TypingPracticeTitle(title: title, pending: reveal.pending)
              .id(reveal.referenceID)
              .onAppear { waitingReference = reveal.referenceID }
              .onDisappear {
                if waitingReference == reveal.referenceID { waitingReference = nil }
              }
          }
          .sharedBackgroundVisibility(.hidden)
        }
        ToolbarItem(placement: .topBarTrailing) { PracticeMenu(session: session) }
      }
    }
  }

  private var leavingLosesDraft: Bool {
    app.draft.map { app.recorder.hasAudio($0) && !app.recorder.canRecover($0) } ?? false
  }

  private var title: String {
    switch app.recorder.phase {
    case .starting, .recording: return "Recording"
    case .ready where app.draft != nil: return "Save recording"
    case .ready, .saving: break
    }
    // Without a reference or a line, the name is the heading of the page.
    guard let session = app.session, session.isMimic || !session.prompt.isEmpty,
      !session.hidesWords
    else { return "Practice" }
    let name = model.safeTitle(of: session)
    let sentence = session.mimicReference?.take.transcription?.text ?? session.prompt
    return name == sentence || name == String(sentence.prefix(80)) ? "Practice" : name
  }

  private var hasRecordings: Bool { app.session?.takes.isEmpty == false }

  private var practice: some View {
    ScrollViewReader { reader in
      CardPage {
        PracticeHeader(isLive: app.recorder.phase == .recording)
        if app.recorder.phase == .recording {
          RecordingCard()
        } else {
          notice
          // “No recordings yet” would be wrong while the first one is being started or saved.
          if hasRecordings || !app.recorder.isBusy { RecordingsList(session: app.session) }
        }
      }
      .onChange(of: app.recorder.savedTakeID) { _, saved in
        guard let saved, let session = app.session else { return }
        let name = session.name(of: saved)
        UIAccessibility.post(
          notification: .announcement,
          argument: session.isPartial(saved)
            ? "\(name) stopped early. Audio saved." : "\(name) saved")
        reader.scrollTo(saved)
      }
    }
    .bottomAction { PracticeDock() }
  }

  @ViewBuilder
  private var notice: some View {
    if let message = app.recorder.message {
      NoticeCard(symbol: "info.circle", title: nil, text: message)
    } else if let reference = app.session?.mimicReference,
      !SoundClip(reference: reference).isAvailable
    {
      NoticeCard(
        symbol: "speaker.slash", title: "The reference audio is missing",
        text: hasRecordings
          ? "You can still record. Your recordings are still here." : "You can still record.")
    }
  }
}

/// Only a visible reference that showed “Practice” while waiting can type its new name.
struct PracticeTitleReveal {
  let referenceID: UUID
  let pending: Bool

  @MainActor
  init?(app: AppState, title: String, waitingReference: UUID?) {
    guard app.path.last == .practice, !app.recorder.isBusy, !app.model.isRequestingPermission,
      let session = app.session,
      let reference = session.mimicReference, !session.hidesWords,
      session.state?.isNamedByHand != true, AutoTitlePreference.isEnabled, !LibraryWords.areHidden
    else { return nil }
    referenceID = reference.take.id
    pending = app.model.pendingTitles[session.id] != nil
    if pending {
      guard title == "Practice" else { return nil }
    } else {
      guard waitingReference == referenceID, title != "Practice", title == session.name else {
        return nil
      }
    }
  }
}

/// The full title always occupies its final position. Only the ink changes, in reading order.
struct TypingPracticeTitle: View {
  let title: String
  let pending: Bool
  @State private var visible = 0

  var body: some View {
    Text(pending ? AttributedString(title) : Self.frame(title, showing: visible))
      .font(.headline)
      .lineLimit(1)
      .frame(maxWidth: .infinity)
      .accessibilityLabel(title)
      .accessibilityAddTraits(.isHeader)
      .task(id: pending) {
        guard !pending, !title.isEmpty else { return }
        let count = title.count
        let step = Self.interval(for: count)
        let start = ContinuousClock.now
        for position in 1...count {
          do { try await Task.sleep(until: start + step * position, clock: .continuous) } catch {
            return
          }
          visible = position
        }
      }
  }

  static func interval(for count: Int) -> Duration {
    min(.milliseconds(32), Duration.milliseconds(560) / max(1, count))
  }

  static func frame(_ title: String, showing count: Int) -> AttributedString {
    var text = AttributedString(title)
    guard count < title.count else { return text }
    let end = text.characters.index(text.startIndex, offsetBy: count)
    text[end...].foregroundColor = .clear
    return text
  }
}

/// Record and Stop take turns in one place. A line above them says what the button can't.
private struct PracticeDock: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  /// VoiceOver stays on the main button while that button changes.
  @AccessibilityFocusState private var isFocused: Bool

  var body: some View {
    let recorder = app.recorder
    VStack(spacing: 10) {
      switch recorder.phase {
      case .ready where recorder.microphoneIsDenied:
        DockCue("Microphone access is off.")
        DockButton(title: "Open iPhone Settings", symbol: "gearshape") {
          if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
          }
        }
      case .ready:
        if recorder.wasJustAllowed { DockCue(TakeRecorder.readyCue) }
        RecordButton(action: app.recordTake)
          .disabled(!model.canRecordTake)
          .accessibilityFocused($isFocused)
      case .starting:
        DockCue("Speak when you see the clock.")
        DockButton(title: "Starting…") {}.disabled(true)
      case .recording:
        DockCue("Stop saves a usable recording.")
        DockButton(title: "Stop", symbol: "stop.fill", style: .stop, action: recorder.stop)
          .accessibilityFocused($isFocused)
      case .saving:
        DockButton(title: "Saving…") {}.disabled(true)
      }
    }
    .onChange(of: recorder.phase) { _, phase in
      if phase == .recording || phase == .ready { isFocused = true }
    }
  }
}

/// The voice as it arrives.
private struct RecordingCard: View {
  @Environment(AppState.self) private var app

  var body: some View {
    let recorder = app.recorder
    LiveCard(
      title: "Recording voice", elapsed: recorder.elapsed, levels: recorder.levels,
      note: "Microphone on · Stops at 1:30",
      warning: recorder.isTooLoud ? "Too loud. Move back a little." : nil)
  }
}

struct NoticeCard: View {
  let symbol: String
  let title: String?
  let text: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Image(systemName: symbol).foregroundStyle(Studio.accent).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        if let title { Text(title).font(.title3.weight(.semibold)) }
        Text(text).foregroundStyle(title == nil ? Studio.ink : Studio.secondary)
      }
    }
    .card()
    .accessibilityElement(children: .combine)
  }
}
