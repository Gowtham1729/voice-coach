import SwiftUI
import UIKit

enum PhoneTab: Hashable { case library, new, profile }

struct RootView: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage("ichido.welcomeSeen") private var welcomeSeen = false
  @State private var tab = PhoneTab.library

  /// A new practice has no screen of its own until its first take is saved.
  private var showsNewRecording: Bool {
    (model.isRecording || model.isAnalyzing) && !model.destination.isWorkspace
      && model.destination != .mimicStart && model.practiceClipCreationProgress == nil
  }

  var body: some View {
    TabView(selection: $tab) {
      Tab("Library", systemImage: "waveform", value: PhoneTab.library) {
        LibraryScreen { tab = .new }
      }
      Tab("New", systemImage: "plus.circle.fill", value: PhoneTab.new) {
        NewPracticeScreen()
      }
      Tab("Profile", systemImage: "person.crop.circle", value: PhoneTab.profile) {
        ProfileScreen()
      }
    }
    .accessibilityHidden(showsNewRecording || model.isCapturingMimicReference)
    .overlay {
      if showsNewRecording { NewRecordingScreen().transition(.opacity) }
      if model.isCapturingMimicReference { DeviceAudioScreen().transition(.opacity) }
    }
    .overlay(alignment: .top) { ToastView() }
    .animation(StudioMotion.quick(reduceMotion: reduceMotion), value: showsNewRecording)
    .animation(
      StudioMotion.quick(reduceMotion: reduceMotion), value: model.isCapturingMimicReference)
    .modifier(ErrorAlert())
    .fullScreenCover(isPresented: Binding(get: { !welcomeSeen }, set: { welcomeSeen = !$0 })) {
      WelcomeScreen { welcomeSeen = true }
    }
    .onChange(of: model.destination) { _, destination in
      if destination.isWorkspace || destination == .mimics { tab = .library }
    }
    .onChange(of: model.isRecording) { _, recording in
      UIApplication.shared.isIdleTimerDisabled = recording
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .background { finishForBackground() }
    }
    // Sharing can be stopped from another app, or end by itself at 90 seconds.
    .onChange(of: model.mimicIsPreparing) { _, preparing in
      if preparing, scenePhase == .background { keepRunningWhilePreparing() }
    }
  }

  /// iOS stops the microphone when the app leaves the screen, so save what was said.
  private func finishForBackground() {
    if case .countIn = model.mimicPhase { model.cancelMimicCountIn() }
    guard model.isRecording || model.isAnalyzing else {
      if model.isPlaying { model.stopPlayback() }
      return
    }
    if model.isRecording { model.stopRecording() }
    keepRunningWhilePreparing()
  }

  private func keepRunningWhilePreparing() {
    let app = UIApplication.shared
    let task = app.beginBackgroundTask()
    Task {
      while model.isPreparingAudio, app.backgroundTimeRemaining > 2 {
        try? await Task.sleep(for: .milliseconds(200))
      }
      app.endBackgroundTask(task)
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
      Text(model.errorMessage ?? "")
    }
  }
}

private struct ToastView: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Group {
      if let message = model.toastMessage {
        Text(message)
          .font(.subheadline.weight(.medium))
          .multilineTextAlignment(.center)
          .padding(.horizontal, 18)
          .padding(.vertical, 8)
          .frame(maxWidth: .infinity, minHeight: 44)
          .background(Studio.surface, in: RoundedRectangle(cornerRadius: 22))
          .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
          // Covers the screen's title and leaves the buttons on both sides free.
          .padding(.horizontal, 62)
          .transition(.opacity)
          .task(id: message) {
            UIAccessibility.post(notification: .announcement, argument: message)
            try? await Task.sleep(for: .seconds(2.7))
            if !Task.isCancelled, model.toastMessage == message { model.toastMessage = nil }
          }
      }
    }
    .animation(StudioMotion.quick(reduceMotion: reduceMotion), value: model.toastMessage)
  }
}
