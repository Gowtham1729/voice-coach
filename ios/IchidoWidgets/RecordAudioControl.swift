import SwiftUI
import WidgetKit

/// Opens Ichido at Apple's sharing prompt, from Control Center, the Lock Screen or the Action
/// button. iOS 26 can't record other apps, so the control isn't offered there.
@available(iOS 27, *)
struct RecordAudioControl: ControlWidget {
  var body: some ControlWidgetConfiguration {
    StaticControlConfiguration(kind: "com.gowtham1729.ichido.record-audio") {
      ControlWidgetButton(action: RecordAudioIntent()) {
        Label("Record iPhone audio", systemImage: "speaker.wave.2")
      }
    }
    .displayName("Record iPhone audio")
    .description("Record sound from another app. Your microphone stays off.")
  }
}
