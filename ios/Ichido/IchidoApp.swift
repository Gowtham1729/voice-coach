import SwiftUI

@main
struct IchidoApp: App {
  #if !ICHIDO_SCENARIOS
    @StateObject private var model: AppModel
    @State private var app: AppState

    init() {
      var model: AppModel?
      var access = MicrophoneAccess.system
      #if DEBUG && targetEnvironment(simulator)
        model = SimulatorRig.makeModel()
        if model != nil { access = SimulatorRig.access }
      #endif
      PickedMovie.removeCopies()
      let opened = model ?? AppModel()
      _model = StateObject(wrappedValue: opened)
      _app = State(initialValue: AppState(model: opened, access: access))
    }
  #else
    init() {
      PickedMovie.removeCopies()
    }
  #endif

  var body: some Scene {
    WindowGroup {
      #if ICHIDO_SCENARIOS
        ScenarioContainerView()
      #else
        RootView()
          .environmentObject(model)
          .environment(app)
          .tint(Studio.accent)
          #if DEBUG && targetEnvironment(simulator)
            .task { SimulatorRig.open(app) }
          #endif
      #endif
    }
  }
}
