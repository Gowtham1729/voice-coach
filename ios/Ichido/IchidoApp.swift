import SwiftUI

@main
struct IchidoApp: App {
  #if ICHIDO_SCENARIOS
    @State private var scenarios: ScenarioHost
  #else
    @State private var library: (model: AppModel, app: AppState)
  #endif

  init() {
    PickedClip.removeCopies()
    CaptureLiveActivity.prepare()
    #if ICHIDO_SCENARIOS
      _scenarios = State(initialValue: ScenarioHost(openReal: Self.openLibrary))
    #else
      _library = State(initialValue: Self.openLibrary())
    #endif
  }

  /// The person's own library. Test scenarios are opened elsewhere and never get the sample.
  private static func openLibrary() -> (model: AppModel, app: AppState) {
    var model: AppModel?
    var access = MicrophoneAccess.system
    #if DEBUG && targetEnvironment(simulator)
      model = SimulatorRig.makeModel()
      if model != nil { access = SimulatorRig.access }
    #endif
    let opened = model ?? AppModel()
    if opened.isNewLibrary { Task { await opened.addSample() } }
    return (opened, AppState(model: opened, access: access))
  }

  var body: some Scene {
    WindowGroup {
      #if ICHIDO_SCENARIOS
        ScenarioRootView(host: scenarios)
      #else
        RootView()
          .environmentObject(library.model)
          .environment(library.app)
          .tint(Studio.accent)
          #if DEBUG && targetEnvironment(simulator)
            .task { SimulatorRig.open(library.app) }
          #endif
      #endif
    }
  }
}
