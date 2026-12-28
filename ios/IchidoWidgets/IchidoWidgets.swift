import SwiftUI
import WidgetKit

/// Everything Ichido shows outside the app. Types the app needs too live in `ios/WidgetShared/`,
/// which both targets compile.
@main
struct IchidoWidgets: WidgetBundle {
  var body: some Widget {
    CaptureActivityWidget()
    if #available(iOS 27, *) { RecordAudioControl() }
  }
}
