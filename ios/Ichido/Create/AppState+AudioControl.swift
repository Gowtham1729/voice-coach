import SwiftUI
import UIKit

extension AppState {
  /// The control goes straight to Apple's prompt, or to the explanation the first time. It never
  /// interrupts anything that is running, so a second tap can't stop a capture.
  func recordAppAudioFromControl(isAvailable: Bool = DeviceAudio.isAvailable) {
    if model.isAnalyzing {
      model.presentError(
        title: "Ichido is still working", message: "Try again when the recording is ready.")
      return
    }
    // The screen already shows what is running, with its own way to end it.
    guard !recorder.isBusy, model.canRecordTake, model.requireWritableLibrary() else { return }
    guard isAvailable else {
      model.presentCaptureError(
        title: "Can’t record iPhone audio", message: "Screen sharing isn’t available right now.")
      return
    }
    closePresented()
    // Leaves the open screen before a capture starts. An open clip and an unsaved recording stay.
    path = [.deviceAudioIntro]
    if UserDefaults.standard.bool(forKey: DeviceAudioIntro.key) { continueToSharing() }
  }

  /// A picker, a share sheet or a question would otherwise hide the screen with Stop.
  private func closePresented() {
    for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
      scene.keyWindow?.rootViewController?.dismiss(animated: false)
    }
  }
}

extension View {
  /// Answers the control once the app is on screen, however it was opened.
  func answersAudioControl(_ app: AppState) -> some View { modifier(AudioControlAnswer(app: app)) }
}

private struct AudioControlAnswer: ViewModifier {
  let app: AppState
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    let request = AudioControlRequest.shared
    content
      .onChange(of: scenePhase == .active && request.isWaiting, initial: true) { _, isReady in
        guard isReady else { return }
        request.isWaiting = false
        app.recordAppAudioFromControl()
      }
      // A request nobody saw answered must not open a prompt later.
      .onChange(of: scenePhase) { _, phase in
        if phase == .background { request.isWaiting = false }
      }
  }
}
