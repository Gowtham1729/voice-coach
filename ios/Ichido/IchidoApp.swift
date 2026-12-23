import SwiftUI

@main
struct IchidoApp: App {
  #if !ICHIDO_SCENARIOS
    @StateObject private var model = AppModel()
  #endif

  var body: some Scene {
    WindowGroup {
      #if ICHIDO_SCENARIOS
        ScenarioContainerView()
      #else
        RootView()
          .environmentObject(model)
      #endif
    }
  }
}
