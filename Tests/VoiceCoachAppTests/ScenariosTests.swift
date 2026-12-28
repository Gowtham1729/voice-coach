#if os(iOS) && ICHIDO_SCENARIOS
  import Foundation
  import Testing
  import VoiceCoachSession

  @testable import Ichido

  @Suite("Test scenarios")
  @MainActor
  struct ScenariosTests {
    private let folder = URL.temporaryDirectory.appending(path: "scenario-test-\(UUID())")

    private func host(_ requested: Scenario?, onRealOpen: @escaping () -> Void) -> ScenarioHost {
      ScenarioHost(requested: requested, recordings: folder) {
        onRealOpen()
        let model = AppModel(
          loadPersistedData: false,
          dependencies: try! .live(storageRoot: folder.appending(path: "real")))
        return (model, AppState(model: model))
      }
    }

    @Test("A scenario never opens the real library, and each one loads")
    func scenariosLoad() throws {
      defer { try? FileManager.default.removeItem(at: folder) }
      var realOpens = 0
      let host = host(.sample) { realOpens += 1 }

      let sample = host.library.model
      #expect(sample.sessions.count == 4)
      let review = try #require(sample.sessions.first { $0.name == "Moving the review" })
      host.library.app.open(review.id)
      let newest = try #require(review.completeTakes.last)
      let insight = host.library.app.insight(for: newest)
      guard case .suggestion(let suggestion) = insight else {
        Issue.record("No suggestion: \(String(describing: insight))")
        return
      }
      #expect(suggestion.word == "Thursday")

      try host.open(.empty)
      #expect(host.library.model.sessions.isEmpty)
      #expect(!host.scenarios.contains(.myRecordings))
      #expect(realOpens == 0)

      host.openRealLibrary()
      #expect(realOpens == 1)
      #expect(host.active == nil)
    }

    @Test("My recordings is a copy: changing it leaves the loaded files alone")
    func recordingsAreCopied() throws {
      defer { try? FileManager.default.removeItem(at: folder) }
      try SampleLibrary.write(to: folder)
      let index = folder.appending(path: "session-library.json")
      let before = try Data(contentsOf: index)

      let host = host(.myRecordings) {}
      let model = host.library.model
      #expect(model.sessions.count == 4)
      #expect(host.library.model.storageLocation != folder)

      host.library.app.deletePractice(try #require(model.sessions.first).id)
      #expect(model.sessions.count == 3)
      #expect(try Data(contentsOf: index) == before)
    }

    @Test("The launch argument picks the scenario")
    func launchArgument() {
      #expect(Scenario.requested(in: ["app", "-ichido-scenario", "sample-practices"]) == .sample)
      #expect(Scenario.requested(in: ["app"]) == nil)
    }
  }
#endif
