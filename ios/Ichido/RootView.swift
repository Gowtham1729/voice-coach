import SwiftUI
import UIKit

/// One stack with Library at the bottom. No tabs and no player that follows the person around.
struct RootView: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    @Bindable var app = app
    NavigationStack(path: $app.path) {
      LibraryScreen()
        .navigationDestination(for: Route.self) { screen($0) }
    }
    .modifier(ErrorAlert())
    .alert("Playback unavailable", isPresented: Binding(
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
    .onChange(of: app.recorder.savedTakeID) { _, saved in
      if saved != nil { app.takeSaved() }
    }
    .onChange(of: scenePhase) { _, phase in
      switch phase {
      case .active: app.recorder.refreshAccess()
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
    case .takes: TakesScreen()
    case .takeDetails(let id): TakeDetailsScreen(id: id)
    case .measurements(let id): MeasurementsScreen(id: id)
    case .charts(let metric, let word): ChartsScreen(metric: metric, word: word)
    case .playback(let id): PlaybackScreen(id: id)
    case .wordComparison(let word): ChartsScreen(metric: nil, word: word, showsWords: true)
    case .transcripts: TranscriptsScreen()
    case .newPractice: NewPracticeScreen()
    case .writeLine: WriteLineScreen()
    case .deviceAudioIntro: DeviceAudioIntroScreen()
    case .deviceAudio: DeviceAudioScreen()
    case .clip: ChoosePhrasesScreen()
    case .settings: SettingsScreen()
    case .howItWorks: HowItWorksScreen()
    case .sampleLicense: SampleLicenseScreen()
    }
  }

  /// iOS closes the microphone when the app leaves the screen. What was said is kept.
  private func finishForBackground() {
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
        get: { model.errorMessage != nil }, set: { if !$0 { model.clearError() } })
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
