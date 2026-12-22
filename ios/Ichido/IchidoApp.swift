import SwiftUI

@main
struct IchidoApp: App {
  @StateObject private var model = AppModel()

  var body: some Scene {
    WindowGroup {
      RootView()
        .environmentObject(model)
    }
  }
}
