#if ICHIDO_SCENARIOS
  import SwiftUI

  /// The app, with an orange strip on top while a scenario is open.
  struct ScenarioRootView: View {
    @Bindable var host: ScenarioHost

    var body: some View {
      VStack(spacing: 0) {
        if let active = host.active {
          Button {
            host.isMenuPresented = true
          } label: {
            Label("Scenario: \(active.title) · Switch", systemImage: "flask.fill")
              .font(.caption.weight(.semibold))
              .foregroundStyle(.white)
              .frame(maxWidth: .infinity)
              .padding(.vertical, 6)
              .background(Color.orange, ignoresSafeAreaEdges: .top)
          }
          .buttonStyle(.plain)
        }
        RootView()
          .environmentObject(host.library.model)
          .environment(host.library.app)
          .id(ObjectIdentifier(host.library.app))
          #if DEBUG && targetEnvironment(simulator)
            .task { if host.active == nil { SimulatorRig.open(host.library.app) } }
          #endif
      }
      .environment(host)
      .tint(Studio.accent)
      .sheet(isPresented: $host.isMenuPresented) { ScenarioMenu(host: host) }
    }
  }

  struct ScenarioSettingsSection: View {
    @Environment(ScenarioHost.self) private var host: ScenarioHost?

    var body: some View {
      if let host, Scenario.isAvailable {
        Section {
          LinkRow(
            title: "Test scenarios",
            detail: "Try the app with test data. Your library stays as it is.",
            symbol: "flask"
          ) {
            host.isMenuPresented = true
          }
        } header: {
          Eyebrow("Development")
        }
      }
    }
  }

  private struct ScenarioMenu: View {
    let host: ScenarioHost
    @State private var failure: String?

    var body: some View {
      NavigationStack {
        StudioList {
          Section {
            ForEach(host.scenarios) { scenario in
              LinkRow(
                title: scenario.title,
                detail: scenario.summary,
                symbol: host.active == scenario ? "checkmark.circle.fill" : "circle",
                showsChevron: false
              ) {
                do {
                  try host.open(scenario)
                } catch {
                  failure = error.localizedDescription
                }
              }
            }
          } footer: {
            Footnote("Each one starts fresh. Nothing you do in it is kept.")
          }
          if host.active != nil {
            Section {
              LinkRow(
                title: "Back to my library", detail: nil, symbol: "arrow.uturn.backward",
                showsChevron: false
              ) {
                host.openRealLibrary()
              }
            }
          }
        }
        .navigationTitle("Test scenarios")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          Button("Done") { host.isMenuPresented = false }
        }
        .alert(
          "Couldn’t open the scenario",
          isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
        ) {
          Button("OK", role: .cancel) {}
        } message: {
          Text(failure ?? "")
        }
      }
    }
  }
#endif
