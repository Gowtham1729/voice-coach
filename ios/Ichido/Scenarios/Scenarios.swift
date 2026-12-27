#if ICHIDO_SCENARIOS
  import Foundation
  import Observation
  import VoiceCoachSession

  /// Test data for development builds. Each scenario opens a throwaway copy of a library in the
  /// temporary folder, so the real library is never opened or changed. Settings are shared.
  enum Scenario: String, CaseIterable, Identifiable {
    case empty = "empty-library"
    case sample = "sample-practices"
    case myRecordings = "my-recordings"

    static let launchFlag = "-ichido-scenario"

    var id: String { rawValue }

    var title: String {
      switch self {
      case .empty: "Empty library"
      case .sample: "Sample practices"
      case .myRecordings: "My recordings"
      }
    }

    var summary: String {
      switch self {
      case .empty: "What a new person sees first."
      case .sample: "Made-up practices: ready to record, a suggestion, French and a long one."
      case .myRecordings: "A copy of practices loaded from your Mac."
      }
    }

    /// Only builds installed from a Mac: the simulator, or a development-signed app, which carries
    /// its provisioning profile. TestFlight and App Store installs don't.
    static var isAvailable: Bool {
      #if targetEnvironment(simulator)
        true
      #else
        Bundle.main.path(forResource: "embedded", ofType: "mobileprovision") != nil
      #endif
    }

    /// Where `scripts/scenario.sh` puts the Mac practices.
    static var recordingsFolder: URL {
      URL.documentsDirectory.appending(path: "IchidoScenarioData", directoryHint: .isDirectory)
    }

    static func requested(in arguments: [String] = CommandLine.arguments) -> Scenario? {
      guard let flag = arguments.firstIndex(of: launchFlag) else { return nil }
      let id = arguments.dropFirst(flag + 1).first ?? ""
      guard let scenario = Scenario(rawValue: id) else { fatalError("Unknown scenario “\(id)”") }
      return scenario
    }
  }

  /// Holds the library on screen: the real one, or a scenario's.
  @MainActor
  @Observable
  final class ScenarioHost {
    typealias Library = (model: AppModel, app: AppState)

    private(set) var library: Library
    private(set) var active: Scenario?
    var isMenuPresented = false

    let recordings: URL
    @ObservationIgnored private var real: Library?
    @ObservationIgnored private let openReal: () -> Library
    @ObservationIgnored private var folder: URL?
    private static let workspace = URL.temporaryDirectory.appending(path: "IchidoScenarios")

    init(
      requested: Scenario? = Scenario.requested(),
      recordings: URL = Scenario.recordingsFolder,
      openReal: @escaping () -> Library
    ) {
      self.recordings = recordings
      self.openReal = openReal
      // Copies of real recordings stay out of iCloud backups, like the library itself.
      var excluded = recordings
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try? excluded.setResourceValues(values)
      try? FileManager.default.removeItem(at: Self.workspace)

      if let requested, Scenario.isAvailable {
        // A scenario that was asked for never falls back to the real library.
        do {
          (library, folder) = try Self.make(requested, recordings: recordings)
          active = requested
        } catch {
          fatalError("Couldn’t open \(requested.id): \(error)")
        }
      } else {
        let opened = openReal()
        library = opened
        real = opened
      }
    }

    var scenarios: [Scenario] {
      let hasRecordings = FileManager.default.fileExists(
        atPath: recordings.appending(path: "session-library.json").path)
      return Scenario.allCases.filter { $0 != .myRecordings || hasRecordings }
    }

    func open(_ scenario: Scenario) throws {
      let next = try Self.make(scenario, recordings: recordings)
      close()
      (library, folder) = next
      active = scenario
      isMenuPresented = false
    }

    func openRealLibrary() {
      close()
      let opened = real ?? openReal()
      real = opened
      library = opened
      active = nil
      isMenuPresented = false
    }

    private func close() {
      library.app.player.stop()
      if library.app.recorder.isLive {
        library.app.recorder.discard()
      } else {
        library.app.recorder.cancel()
      }
      if let folder { try? FileManager.default.removeItem(at: folder) }
      folder = nil
    }

    private static func make(_ scenario: Scenario, recordings: URL) throws -> (Library, URL) {
      let folder = workspace.appending(path: UUID().uuidString, directoryHint: .isDirectory)
      let files = FileManager.default
      switch scenario {
      case .empty:
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
      case .sample:
        try SampleLibrary.write(to: folder)
      case .myRecordings:
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in ["session-library.json", "Sessions"] {
          try files.copyItem(
            at: recordings.appending(path: name), to: folder.appending(path: name))
        }
      }
      let model = AppModel(
        loadPersistedData: true, dependencies: try .live(storageRoot: folder))
      return ((model, AppState(model: model)), folder)
    }
  }
#endif
