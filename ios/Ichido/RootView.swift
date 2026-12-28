import SwiftUI
import UIKit

/// One stack with Library at the bottom. No tabs and no player that follows the person around.
struct RootView: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Environment(\.scenePhase) private var scenePhase
  #if ICHIDO_SCENARIOS
    @Environment(ScenarioHost.self) private var scenarioHost: ScenarioHost?
  #endif

  /// Files from the share sheet. They are the person's own, so a test scenario never gets them.
  private var inbox: SharedInbox? {
    #if ICHIDO_SCENARIOS
      if scenarioHost?.active != nil { return nil }
    #endif
    return .live
  }

  var body: some View {
    @Bindable var app = app
    NavigationStack(path: $app.path) {
      LibraryScreen()
        .navigationDestination(for: Route.self) { screen($0) }
    }
    .background(TapSequence.Watcher())
    .opensSharedClips(from: inbox, model: model, app: app)
    .modifier(ErrorAlert())
    .answersAudioControl(app)
    .alert(
      "Playback unavailable",
      isPresented: Binding(
        get: { app.player.playbackError != nil },
        set: { if !$0 { app.player.playbackError = nil } })
    ) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(app.player.playbackError ?? "")
    }
    .onChange(of: model.destination) { _, destination in app.follow(destination) }
    .onChange(of: model.isCapturingMimicReference) { _, isCapturing in
      app.deviceAudioChanged(isCapturing: isCapturing)
    }
    .onChange(of: model.isRequestingPermission) { _, isRequesting in
      if !isRequesting { app.sharingRequestEnded() }
    }
    .onChange(of: app.recorder.savedTakeID) { _, saved in
      if saved != nil { app.takeSaved() }
    }
    .onChange(of: scenePhase) { _, phase in
      switch phase {
      case .active:
        app.recorder.refreshAccess()
        app.clearExpiredClips()
      case .background: finishForBackground()
      default: break
      }
    }
    // Sharing can be stopped from another app, or end by itself at 90 seconds.
    .onChange(of: model.mimicIsPreparing) { _, isPreparing in
      if isPreparing, scenePhase == .background { keepRunning() }
    }
  }

  @ViewBuilder
  private func screen(_ route: Route) -> some View {
    switch route {
    case .practice: PracticeScreen()
    case .details(let id): RecordingDetailsScreen(id: id)
    case .measurements(let id): MeasurementsScreen(id: id)
    case .compare(let id, let word): CompareScreen(id: id, word: word)
    case .playback(let id, let recording): PlaybackScreen(id: id, recordingID: recording)
    case .referenceTranscript: ReferenceTranscriptScreen()
    case .writeLine: WriteLineScreen()
    case .deviceAudioIntro: DeviceAudioIntroScreen()
    case .deviceAudio: DeviceAudioScreen()
    case .noDeviceAudio: NoDeviceAudioScreen()
    case .clip: ChoosePhrasesScreen()
    case .resumeClip(let id): ResumeClipScreen(id: id)
    case .settings: SettingsScreen()
    case .language: LanguageScreen()
    }
  }

  /// iOS closes the microphone when the app leaves the screen. What was said is kept, and so is a
  /// clip that phrases are being chosen from.
  private func finishForBackground() {
    model.keepClips()
    app.recorder.systemStopped()
    if app.recorder.isBusy || model.isAnalyzing { keepRunning() }
  }

  private func keepRunning() {
    let application = UIApplication.shared
    let task = application.beginBackgroundTask()
    Task {
      while app.recorder.isBusy || model.isAnalyzing || model.mimicIsPreparing,
        application.backgroundTimeRemaining > 2
      {
        try? await Task.sleep(for: .milliseconds(200))
      }
      application.endBackgroundTask(task)
    }
  }
}

private struct ErrorAlert: ViewModifier {
  @EnvironmentObject private var model: AppModel

  func body(content: Content) -> some View {
    content.alert(
      model.errorTitle,
      isPresented: Binding(
        // A capture without sound has its own screen.
        get: { model.errorMessage != nil && !model.captureWasSilent },
        set: { if !$0 { model.clearError() } })
    ) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(
        [
          model.errorMessage,
          model.errorIsFromCapture ? "You can also use a file or a video." : nil,
        ]
        .compactMap { $0 }.joined(separator: " "))
    }
  }
}
