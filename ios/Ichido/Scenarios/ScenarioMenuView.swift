#if ICHIDO_SCENARIOS
  import SwiftUI
  import UIKit

  /// Hosts the live `RootView` with whichever `AppModel` and `UserDefaults` are currently active,
  /// overlays the unobtrusive active-scenario marker, and presents the Test scenarios menu.
  struct ScenarioContainerView: View {
    @StateObject private var controller = ScenarioController()

    var body: some View {
      VStack(spacing: 0) {
        if controller.isAvailable, !controller.hidesBadge,
          let scenario = controller.activeScenario
        {
          ScenarioActiveBanner(scenario: scenario) {
            controller.isMenuPresented = true
          }
        }
        RootView()
          .id(controller.instanceID)
          .environmentObject(controller.model)
          .defaultAppStorage(controller.activeUserDefaults)
          .environment(\.scenarioController, controller)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      .sheet(isPresented: $controller.isMenuPresented) {
        ScenarioMenuView(controller: controller)
      }
      .onReceive(NotificationCenter.default.publisher(for: .ichidoDeviceDidShake)) { _ in
        if controller.isAvailable {
          controller.isMenuPresented = true
        }
      }
    }
  }

  /// Slim, unobtrusive banner shown only while a test scenario is active (unless hidden by
  /// `-ichido-hide-scenario-badge`). Tapping it opens the scenario switcher.
  private struct ScenarioActiveBanner: View {
    let scenario: TestScenario
    let onTap: () -> Void

    var body: some View {
      Button(action: onTap) {
        HStack(spacing: 8) {
          Image(systemName: "flask.fill")
            .font(.caption.weight(.semibold))
          Text("Scenario: \(scenario.title)")
            .font(.caption.weight(.semibold))
            .lineLimit(1)
          Spacer(minLength: 8)
          Text("Switch")
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(.white.opacity(0.22), in: Capsule())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(Color.orange.gradient, ignoresSafeAreaEdges: .top)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Active test scenario: \(scenario.title). Tap to switch or exit.")
    }
  }

  /// Entry row for `ProfileScreen` (only visible when the runtime gate allows scenarios).
  struct ScenarioProfileSection: View {
    @Environment(\.scenarioController) private var controller

    var body: some View {
      if let controller, controller.isAvailable {
        Section {
          Button {
            controller.isMenuPresented = true
          } label: {
            RowLabel(
              title: "Test scenarios",
              detail: controller.activeScenario.map { "Active: \($0.title)" }
                ?? "Open fake local states without touching your library.",
              symbol: "flask"
            )
          }
        }
      }
    }
  }

  /// Debug menu listing all scenarios from `TestScenario.allCases` with one-line descriptions,
  /// live switching, and a clear return to the real private library.
  struct ScenarioMenuView: View {
    @ObservedObject var controller: ScenarioController
    @State private var activationError: String?

    var body: some View {
      NavigationStack {
        StudioList {
          if let active = controller.activeScenario {
            Section {
              Button {
                controller.returnToRealLibrary()
              } label: {
                RowLabel(
                  title: "Back to my real library",
                  detail: "Closes “\(active.title)” and removes its temporary data.",
                  symbol: "arrow.uturn.backward.circle.fill"
                )
              }
            } header: {
              Text("Active scenario")
            } footer: {
              Text("Scenario data and settings are isolated. Your real library is untouched.")
            }
          } else {
            Section {
              Label(
                "Using your real library. Pick a scenario to open isolated fake data.",
                systemImage: "checkmark.shield"
              )
              .font(.subheadline)
              .foregroundStyle(Studio.secondary)
            }
          }

          ForEach(ScenarioGroup.allCases) { group in
            Section(group.rawValue) {
              ForEach(TestScenario.allCases.filter { $0.group == group }) { scenario in
                scenarioRow(scenario)
              }
            }
          }
        }
        .navigationTitle("Test scenarios")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .topBarTrailing) {
            Button("Done") { controller.isMenuPresented = false }
          }
        }
        .alert(
          "Couldn’t open scenario",
          isPresented: Binding(
            get: { activationError != nil }, set: { if !$0 { activationError = nil } })
        ) {
          Button("OK", role: .cancel) {}
        } message: {
          Text(activationError ?? "")
        }
      }
    }

    private func scenarioRow(_ scenario: TestScenario) -> some View {
      let isActive = controller.activeScenario == scenario
      return Button {
        do {
          try controller.activate(scenario)
        } catch {
          activationError = error.localizedDescription
        }
      } label: {
        HStack(alignment: .top, spacing: 10) {
          VStack(alignment: .leading, spacing: 3) {
            Text(scenario.title)
              .font(.body.weight(.medium))
              .foregroundStyle(Studio.ink)
            Text(scenario.summary)
              .font(.footnote)
              .foregroundStyle(Studio.secondary)
              .fixedSize(horizontal: false, vertical: true)
            Text(scenario.id)
              .font(.caption2.monospaced())
              .foregroundStyle(Studio.secondary.opacity(0.8))
          }
          Spacer(minLength: 8)
          if isActive {
            Image(systemName: "checkmark.circle.fill")
              .foregroundStyle(Studio.accent)
              .accessibilityLabel("Active")
          }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    }
  }

  extension Notification.Name {
    fileprivate static let ichidoDeviceDidShake = Notification.Name("ichido.deviceDidShake")
  }

  extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
      super.motionEnded(motion, with: event)
      if motion == .motionShake {
        NotificationCenter.default.post(name: .ichidoDeviceDidShake, object: nil)
      }
    }
  }
#endif
