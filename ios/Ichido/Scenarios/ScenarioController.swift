#if ICHIDO_SCENARIOS
  import Combine
  import Foundation
  import SwiftUI
  import VoiceCoachCore
  import VoiceCoachSession

  /// Coordinates switching between the real private library and isolated test scenarios.
  /// Scenario folders and preferences are always ephemeral and never touch the real library.
  @MainActor
  final class ScenarioController: ObservableObject {
    @Published private(set) var model: AppModel
    @Published private(set) var activeScenario: TestScenario?
    @Published private(set) var isAvailable: Bool
    @Published private(set) var instanceID = UUID()
    @Published private(set) var launchError: ScenarioError?
    @Published var isMenuPresented = false

    let hidesBadge: Bool

    private let realStorageRoot: URL?
    private let realUserDefaults: UserDefaults
    private var realModel: AppModel?
    private var activeEnvironment: ScenarioEnvironment?
    private var availabilityTask: Task<Void, Never>?

    var activeUserDefaults: UserDefaults {
      activeEnvironment?.userDefaults ?? realUserDefaults
    }

    init(
      launchConfiguration: ScenarioLaunchConfiguration = .parse(),
      realStorageRoot: URL? = nil,
      realUserDefaults: UserDefaults = .standard,
      isSimulator: Bool = ScenarioVisibility.isSimulator,
      resolveEnvironment: @escaping @Sendable () async -> AppDistributionEnvironment =
        ScenarioVisibility.detectLiveEnvironment,
      trapOnUnknownLaunchArgument: Bool = true
    ) {
      self.realStorageRoot = realStorageRoot
      self.realUserDefaults = realUserDefaults
      self.hidesBadge = launchConfiguration.hidesBadge

      if isSimulator {
        self.isAvailable = true
        let initial = Self.bootstrapInitialState(
          request: launchConfiguration.request,
          realStorageRoot: realStorageRoot,
          realUserDefaults: realUserDefaults,
          trapOnUnknown: trapOnUnknownLaunchArgument
        )
        self.model = initial.model
        self.realModel = initial.realModel
        self.activeEnvironment = initial.environment
        self.activeScenario = initial.environment?.scenario
        self.launchError = initial.launchError
        self.isMenuPresented = launchConfiguration.opensMenu
      } else {
        // Real device: fail closed until StoreKit AppTransaction confirms sandbox or Xcode.
        self.isAvailable = false
        if launchConfiguration.request == .none {
          let real = Self.makeRealModel(
            storageRoot: realStorageRoot, userDefaults: realUserDefaults)
          self.model = real
          self.realModel = real
        } else {
          // Hold off opening the real library until we know whether the launch argument applies.
          self.model = Self.makePlaceholderModel()
        }
        availabilityTask = Task { @MainActor [weak self] in
          let environment = await resolveEnvironment()
          guard let self, !Task.isCancelled else { return }
          self.applyResolvedAvailability(
            allowed: ScenarioVisibility.isAllowed(environment),
            launchConfiguration: launchConfiguration,
            trapOnUnknown: trapOnUnknownLaunchArgument
          )
        }
      }
    }

    deinit {
      availabilityTask?.cancel()
    }

    /// Waits for async environment detection (used in tests of the non-simulator runtime gate).
    func waitForAvailabilityCheck() async {
      await availabilityTask?.value
    }

    func activate(_ scenario: TestScenario) throws {
      guard isAvailable else { throw ScenarioError.unavailable }
      stopActivePlaybackAndRecording()
      let previous = activeEnvironment
      let environment = try ScenarioFactory.makeEnvironment(for: scenario)
      activeEnvironment = environment
      activeScenario = scenario
      launchError = nil
      model = environment.model
      instanceID = UUID()
      isMenuPresented = false
      previous?.tearDown()
    }

    func activate(scenarioID: String) throws {
      guard isAvailable else { throw ScenarioError.unavailable }
      guard let scenario = TestScenario(rawValue: scenarioID) else {
        throw ScenarioError.unknownScenario(scenarioID)
      }
      try activate(scenario)
    }

    func returnToRealLibrary() {
      stopActivePlaybackAndRecording()
      let previous = activeEnvironment
      activeEnvironment = nil
      activeScenario = nil
      launchError = nil
      let real =
        realModel ?? Self.makeRealModel(
          storageRoot: realStorageRoot, userDefaults: realUserDefaults)
      realModel = real
      model = real
      instanceID = UUID()
      isMenuPresented = false
      previous?.tearDown()
    }

    func tearDownActiveScenario() {
      stopActivePlaybackAndRecording()
      activeEnvironment?.tearDown()
      activeEnvironment = nil
      activeScenario = nil
    }

    // MARK: - Private

    private func stopActivePlaybackAndRecording() {
      if model.isRecording { model.discardRecording() }
      if model.isPlaying { model.stopPlayback() }
    }

    private func applyResolvedAvailability(
      allowed: Bool,
      launchConfiguration: ScenarioLaunchConfiguration,
      trapOnUnknown: Bool
    ) {
      isAvailable = allowed
      guard allowed else {
        // Production or undetermined environment: ignore launch arguments and open real library.
        if realModel == nil {
          let real = Self.makeRealModel(
            storageRoot: realStorageRoot, userDefaults: realUserDefaults)
          realModel = real
          model = real
          instanceID = UUID()
        }
        return
      }
      switch launchConfiguration.request {
      case .none:
        if launchConfiguration.opensMenu { isMenuPresented = true }
      case .scenario(let scenario):
        try? activate(scenario)
        if launchConfiguration.opensMenu { isMenuPresented = true }
      case .unknown(let id):
        if trapOnUnknown {
          fatalError(ScenarioError.unknownScenario(id).localizedDescription)
        }
        launchError = .unknownScenario(id)
      }
    }

    private struct InitialState {
      let model: AppModel
      let realModel: AppModel?
      let environment: ScenarioEnvironment?
      let launchError: ScenarioError?
    }

    private static func bootstrapInitialState(
      request: ScenarioLaunchRequest,
      realStorageRoot: URL?,
      realUserDefaults: UserDefaults,
      trapOnUnknown: Bool
    ) -> InitialState {
      switch request {
      case .none:
        let real = makeRealModel(storageRoot: realStorageRoot, userDefaults: realUserDefaults)
        return InitialState(model: real, realModel: real, environment: nil, launchError: nil)
      case .scenario(let scenario):
        do {
          let env = try ScenarioFactory.makeEnvironment(for: scenario)
          return InitialState(model: env.model, realModel: nil, environment: env, launchError: nil)
        } catch {
          fatalError("Failed to prepare scenario '\(scenario.rawValue)': \(error)")
        }
      case .unknown(let id):
        if trapOnUnknown {
          fatalError(ScenarioError.unknownScenario(id).localizedDescription)
        }
        let placeholder = makePlaceholderModel()
        return InitialState(
          model: placeholder, realModel: nil, environment: nil,
          launchError: .unknownScenario(id))
      }
    }

    private static func makeRealModel(
      storageRoot: URL?, userDefaults: UserDefaults
    ) -> AppModel {
      do {
        let deps = try AppDependencies.live(storageRoot: storageRoot, userDefaults: userDefaults)
        return AppModel(loadPersistedData: true, dependencies: deps)
      } catch {
        fatalError("Ichido could not open local storage: \(error.localizedDescription)")
      }
    }

    private static func makePlaceholderModel() -> AppModel {
      let deps = AppDependencies(
        recorder: ScenarioAudioRecorder(),
        systemAudioCapture: NoSystemAudioCapture(),
        sessionStore: PlaceholderSessionStore(),
        sessionChatResponder: LocalSessionChatResponder(),
        soundComparison: NoSoundComparison(),
        microphoneAccess: .fixed(.denied),
        userDefaults: UserDefaults(suiteName: "com.gowtham1729.ichido.placeholder") ?? .standard
      )
      return AppModel(loadPersistedData: false, dependencies: deps)
    }
  }

  /// Inert store used only while a real device waits for StoreKit `AppTransaction` to resolve a
  /// launch argument, or when an unknown launch argument is refused in tests without trapping.
  private final class PlaceholderSessionStore: SessionStoring {
    let rootURL = FileManager.default.temporaryDirectory.appendingPathComponent(
      "IchidoScenarios-inactive", isDirectory: true)
    let lastLoadSkippedTakeCount = 0
    func load() throws -> [CoachingSession] { [] }
    func save(_ sessions: [CoachingSession], analysisTakeIDs: Set<UUID>?) throws {
      throw CocoaError(.fileWriteNoPermission)
    }
    func recordingURL(sessionID: UUID, takeID: UUID) throws -> URL {
      throw CocoaError(.fileWriteNoPermission)
    }
    func importedAudioURL(sessionID: UUID, takeID: UUID, fileExtension: String) throws -> URL {
      throw CocoaError(.fileWriteNoPermission)
    }
    func referenceURL(sessionID: UUID) throws -> URL {
      throw CocoaError(.fileWriteNoPermission)
    }
    func analysisURL(sessionID: UUID, takeID: UUID) -> URL {
      rootURL.appendingPathComponent("take-\(takeID.uuidString).analysis.json")
    }
    func takeDirectory(sessionID: UUID) throws -> URL {
      throw CocoaError(.fileWriteNoPermission)
    }
    func deleteSessionData(sessionID: UUID) throws {}
    func deleteTakeAnalysis(sessionID: UUID, takeID: UUID) throws {}
    func removeOrphanedSessionDirectories(knownSessionIDs: Set<UUID>) throws -> Int { 0 }
  }

  private struct ScenarioControllerKey: EnvironmentKey {
    static let defaultValue: ScenarioController? = nil
  }

  extension EnvironmentValues {
    var scenarioController: ScenarioController? {
      get { self[ScenarioControllerKey.self] }
      set { self[ScenarioControllerKey.self] = newValue }
    }
  }
#endif
