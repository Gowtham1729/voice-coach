#if os(iOS) && ICHIDO_SCENARIOS
  import Foundation
  import Testing
  import VoiceCoachCore
  import VoiceCoachSession

  @testable import Ichido

  @Suite("Test scenarios")
  @MainActor
  struct ScenariosTests {

    @Test("Every scenario loads into its expected state and exercises real failure paths")
    func everyScenarioLoadsIntoExpectedState() async throws {
      for scenario in TestScenario.allCases {
        let env = try ScenarioFactory.makeEnvironment(for: scenario)
        defer { env.tearDown() }
        let model = env.model

        switch scenario {
        case .firstLaunch:
          #expect(model.sessions.isEmpty)
          #expect(env.userDefaults.bool(forKey: "ichido.welcomeSeen") == false)
          #expect(model.errorMessage == nil)

        case .emptyLibrary:
          #expect(model.sessions.isEmpty)
          #expect(env.userDefaults.bool(forKey: "ichido.welcomeSeen") == true)
          #expect(model.errorMessage == nil)

        case .practiceNoTakes:
          #expect(model.sessions.count == 1)
          let session = try #require(model.selectedSession)
          #expect(session.isMimic)
          #expect(session.takes.isEmpty)
          #expect(model.mimicWorkspaceMode == .practice)
          let refURL = try #require(session.mimicReference?.take.audioURL)
          #expect(FileManager.default.fileExists(atPath: refURL.path))

        case .oneTake:
          #expect(model.sessions.count == 1)
          #expect(model.selectedSession?.takes.count == 1)
          let take = try #require(model.selectedTake)
          #expect(FileManager.default.fileExists(atPath: take.audioURL.path))

        case .severalTakes:
          #expect(model.sessions.count == 1)
          let session = try #require(model.selectedSession)
          #expect(session.takes.count == 4)
          #expect(!session.prompt.isEmpty)
          #expect(model.selectedTakeID == session.takes.last?.id)

        case .referenceWithTakes:
          #expect(model.sessions.count == 1)
          let session = try #require(model.selectedSession)
          #expect(session.isMimic)
          #expect(session.takes.count == 3)
          #expect(model.mimicWorkspaceMode == .compare)
          let ref = try #require(session.mimicReference?.take)
          let take = try #require(model.selectedTake)
          let comparison = MimicComparison.compare(reference: ref, attempt: take)
          #expect(!comparison.heardDifferently.isEmpty)

        case .largeLibrary:
          #expect(model.sessions.count == 200)
          #expect(model.sessions.contains { $0.isMimic })
          #expect(model.sessions.contains { $0.archived })

        case .longText:
          #expect(model.sessions.count == 2)
          let session = try #require(model.selectedSession)
          #expect(session.name.count > 80)
          let wordCount = model.selectedTake?.transcription?.words.count ?? 0
          #expect(wordCount > 100)

        case .microphoneDenied:
          #expect(model.sessions.count == 1)
          model.recordButtonPressed()
          #expect(!model.isRecording)
          #expect(model.errorTitle == "Microphone Access Needed")
          #expect(model.errorMessage != nil)

        case .noSpeech:
          #expect(model.sessions.count == 1)
          let initialTakes = model.selectedSession?.takes.count ?? 0
          model.recordButtonPressed()
          #expect(model.isRecording)
          model.elapsed = 1.0
          model.stopRecording()
          await waitUntil { !model.isAnalyzing }
          #expect(model.errorTitle == "No Speech Recognized")
          #expect(model.selectedSession?.takes.count == initialTakes)

        case .transcriptionFailed:
          #expect(model.sessions.count == 1)
          let initialTakes = model.selectedSession?.takes.count ?? 0
          model.recordButtonPressed()
          #expect(model.isRecording)
          model.elapsed = 1.0
          model.stopRecording()
          await waitUntil { !model.isAnalyzing }
          #expect(model.selectedSession?.takes.count == initialTakes + 1)
          #expect(model.selectedTake?.transcription == nil)
          #expect(model.transcriptionNotice != nil)
          let savedURL = try #require(model.selectedTake?.audioURL)
          #expect(FileManager.default.fileExists(atPath: savedURL.path))

        case .storageFull:
          #expect(model.sessions.count == 1)
          let initialTakes = model.selectedSession?.takes.count ?? 0
          model.beginRecording()
          #expect(model.isRecording)
          model.elapsed = 1.0
          model.stopRecording()
          await waitUntil { !model.isAnalyzing }
          #expect(model.errorTitle == "Save failed")
          #expect(model.hasPendingMimicWork)
          #expect(model.selectedSession?.takes.count == initialTakes)

        case .interruption:
          #expect(model.sessions.count == 1)
          let initialTakes = model.selectedSession?.takes.count ?? 0
          model.recordButtonPressed()
          #expect(model.isRecording)
          await waitUntil(timeoutSeconds: 4.0) { !model.isRecording && !model.isAnalyzing }
          #expect(model.selectedSession?.takes.count == initialTakes + 1)
          #expect(model.errorMessage == nil)

        case .missingAudio:
          #expect(model.sessions.count == 1)
          let session = try #require(model.selectedSession)
          let refURL = try #require(session.mimicReference?.take.audioURL)
          let takeURL = try #require(session.latestTake?.audioURL)
          #expect(!FileManager.default.fileExists(atPath: refURL.path))
          #expect(!FileManager.default.fileExists(atPath: takeURL.path))
          model.playCurrent()
          #expect(model.errorTitle == "Playback failed")

        case .damagedLibrary:
          #expect(model.libraryLoadFailed)
          #expect(model.sessions.isEmpty)
          #expect(model.errorTitle == "Practices couldn’t be loaded")
          #expect(model.errorMessage != nil)
        }
      }
    }

    @Test("Real library folder and preferences are untouched across every scenario")
    func realLibraryAndPreferencesAreUntouched() async throws {
      let realRoot = FileManager.default.temporaryDirectory
        .appendingPathComponent("IchidoRealStandIn-\(UUID().uuidString)", isDirectory: true)
      defer { try? FileManager.default.removeItem(at: realRoot) }

      let realSuite = "com.gowtham1729.ichido.real-stand-in.\(UUID().uuidString)"
      let realDefaults = try #require(UserDefaults(suiteName: realSuite))
      realDefaults.removePersistentDomain(forName: realSuite)
      defer { realDefaults.removePersistentDomain(forName: realSuite) }

      // Seed stand-in real library with a real practice, audio WAV, analysis JSON, and sentinel.
      let realStore = try SessionStore(rootURL: realRoot)
      let realSessionID = UUID()
      let realTakeID = UUID()
      let realAudioURL = try realStore.recordingURL(sessionID: realSessionID, takeID: realTakeID)
      try ScenarioAudioGenerator.writeWAV(to: realAudioURL, duration: 1.2)
      let analysis = try AudioAnalyzer().analyze(url: realAudioURL)
      let realSession = CoachingSession(
        id: realSessionID,
        name: "My Real Recording",
        mode: .general,
        prompt: "",
        keepsRecordings: true,
        takes: [PracticeSession(id: realTakeID, audioURL: realAudioURL, result: analysis)]
      )
      try realStore.save([realSession], analysisTakeIDs: nil)
      let sentinelURL = realRoot.appendingPathComponent("sentinel.txt")
      try Data("do-not-touch".utf8).write(to: sentinelURL)

      realDefaults.set(true, forKey: "ichido.welcomeSeen")
      realDefaults.set(false, forKey: "voiceCoach.confirmBeforeDelete")
      realDefaults.set(true, forKey: "voiceCoach.hideTranscriptSnippets")
      realDefaults.set("ja_JP", forKey: TranscriptionLanguagePreference.storageKey)

      let folderBefore = try fingerprint(directory: realRoot)
      let defaultsBefore = snapshot(defaults: realDefaults, suiteName: realSuite)

      let controller = ScenarioController(
        launchConfiguration: ScenarioLaunchConfiguration(
          request: .none, hidesBadge: false, opensMenu: false),
        realStorageRoot: realRoot,
        realUserDefaults: realDefaults,
        isSimulator: true,
        trapOnUnknownLaunchArgument: false
      )
      #expect(controller.model.sessions.map(\.id) == [realSessionID])

      for scenario in TestScenario.allCases {
        try controller.activate(scenario)
        #expect(controller.activeScenario == scenario)
        #expect(controller.model.storageLocation != realRoot)
        #expect(controller.activeUserDefaults !== realDefaults)

        // Mutate preferences and data inside the active scenario.
        controller.activeUserDefaults.set(true, forKey: "voiceCoach.confirmBeforeDelete")
        controller.activeUserDefaults.set(false, forKey: "ichido.welcomeSeen")
        controller.model.setTranscriptionLanguage("fr_FR")
        if let first = controller.model.sessions.first {
          controller.model.renameSession(first.id, to: "Edited in scenario")
        }
        if scenario == .microphoneDenied {
          controller.model.recordButtonPressed()
        }
      }

      controller.returnToRealLibrary()
      #expect(controller.activeScenario == nil)
      #expect(controller.model.sessions.map(\.id) == [realSessionID])
      #expect(controller.activeUserDefaults === realDefaults)

      let folderAfter = try fingerprint(directory: realRoot)
      let defaultsAfter = snapshot(defaults: realDefaults, suiteName: realSuite)
      #expect(folderAfter == folderBefore)
      #expect(defaultsAfter == defaultsBefore)
    }

    @Test("Runtime visibility gate and launch arguments obey App Store fail-closed rules")
    func visibilityGateAndLaunchArguments() async throws {
      #expect(ScenarioVisibility.isAllowed(.simulator) == true)
      #expect(ScenarioVisibility.isAllowed(.xcode) == true)
      #expect(ScenarioVisibility.isAllowed(.sandbox) == true)
      #expect(ScenarioVisibility.isAllowed(.production) == false)
      #expect(ScenarioVisibility.isAllowed(.unknown) == false)

      let parsedValid = ScenarioLaunchConfiguration.parse(arguments: [
        "Ichido", "-ichido-scenario", "one-take", "-ichido-hide-scenario-badge",
        "-ichido-scenario-menu",
      ])
      #expect(parsedValid.request == .scenario(.oneTake))
      #expect(parsedValid.hidesBadge == true)
      #expect(parsedValid.opensMenu == true)

      let parsedUnknown = ScenarioLaunchConfiguration.parse(arguments: [
        "Ichido", "-ichido-scenario", "does-not-exist",
      ])
      #expect(parsedUnknown.request == .unknown("does-not-exist"))

      let realRoot = FileManager.default.temporaryDirectory
        .appendingPathComponent("IchidoGateReal-\(UUID().uuidString)", isDirectory: true)
      defer { try? FileManager.default.removeItem(at: realRoot) }
      let realSuite = "com.gowtham1729.ichido.gate.\(UUID().uuidString)"
      let realDefaults = try #require(UserDefaults(suiteName: realSuite))
      realDefaults.removePersistentDomain(forName: realSuite)
      defer { realDefaults.removePersistentDomain(forName: realSuite) }

      // App Store production and unknown environments must hide the menu and ignore launch args.
      for blocked in [AppDistributionEnvironment.production, .unknown] {
        let controller = ScenarioController(
          launchConfiguration: ScenarioLaunchConfiguration(
            request: .scenario(.oneTake), hidesBadge: false, opensMenu: true),
          realStorageRoot: realRoot,
          realUserDefaults: realDefaults,
          isSimulator: false,
          resolveEnvironment: { blocked },
          trapOnUnknownLaunchArgument: false
        )
        await controller.waitForAvailabilityCheck()
        #expect(controller.isAvailable == false)
        #expect(controller.activeScenario == nil)
        #expect(controller.isMenuPresented == false)
        #expect(controller.model.storageLocation == realRoot)
        #expect(throws: ScenarioError.unavailable) {
          try controller.activate(.oneTake)
        }
      }

      // TestFlight (sandbox) and Xcode environments allow both menu and launch arguments.
      for allowed in [AppDistributionEnvironment.sandbox, .xcode] {
        let controller = ScenarioController(
          launchConfiguration: ScenarioLaunchConfiguration(
            request: .scenario(.oneTake), hidesBadge: false, opensMenu: false),
          realStorageRoot: realRoot,
          realUserDefaults: realDefaults,
          isSimulator: false,
          resolveEnvironment: { allowed },
          trapOnUnknownLaunchArgument: false
        )
        await controller.waitForAvailabilityCheck()
        #expect(controller.isAvailable == true)
        #expect(controller.activeScenario == .oneTake)
        #expect(controller.model.storageLocation != realRoot)
        controller.tearDownActiveScenario()
      }

      // Unknown scenario ID must fail loudly and never fall back to the real library.
      let unknownController = ScenarioController(
        launchConfiguration: parsedUnknown,
        realStorageRoot: realRoot,
        realUserDefaults: realDefaults,
        isSimulator: true,
        trapOnUnknownLaunchArgument: false
      )
      #expect(unknownController.launchError == .unknownScenario("does-not-exist"))
      #expect(unknownController.activeScenario == nil)
      #expect(unknownController.model.storageLocation != realRoot)
      #expect(throws: ScenarioError.unknownScenario("bogus")) {
        try unknownController.activate(scenarioID: "bogus")
      }
    }

    // MARK: - Helpers

    private func waitUntil(
      timeoutSeconds: Double = 3.0, condition: @MainActor () -> Bool
    ) async {
      let deadline = Date().addingTimeInterval(timeoutSeconds)
      while !condition(), Date() < deadline {
        try? await Task.sleep(for: .milliseconds(30))
      }
    }

    private func fingerprint(directory: URL) throws -> [String: Data] {
      let fm = FileManager.default
      guard let enumerator = fm.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey])
      else { return [:] }
      var result: [String: Data] = [:]
      let base = directory.standardizedFileURL.path
      for case let url as URL in enumerator {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey])
        guard values.isRegularFile == true else { continue }
        let relative = String(url.standardizedFileURL.path.dropFirst(base.count))
        result[relative] = try Data(contentsOf: url)
      }
      return result
    }

    private func snapshot(defaults: UserDefaults, suiteName: String) -> [String: String] {
      let dict = defaults.persistentDomain(forName: suiteName) ?? [:]
      return dict.mapValues { String(describing: $0) }
    }
  }
#endif
