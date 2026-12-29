import SwiftUI
import WidgetKit

/// Opens Ichido at Apple's sharing prompt, from Control Center, the Lock Screen or the Action
/// button. iOS 26 can't record other apps, so the control isn't offered there.
@available(iOS 27, *)
struct RecordAudioControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "com.gowtham1729.ichido.record-audio") {
      ControlWidgetButton(action: RecordAudioIntent()) {
        Label("Record app audio", image: "AppAudio")
      }
    }
    .displayName("Record app audio")
    .description("Open Ichido to record sound from another app. Your microphone stays off.")
  }
}
