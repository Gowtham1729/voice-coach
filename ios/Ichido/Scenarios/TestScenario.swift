#if ICHIDO_SCENARIOS
  import Foundation

  enum ScenarioGroup: String, CaseIterable, Identifiable, Sendable {
    case onboarding = "Start & empty states"
    case library = "Library & practices"
    case failures = "Errors & interruptions"

    var id: Self { self }
  }

  /// Single source of truth for iPhone test scenarios, shared by launch arguments, tests, and the
  /// debug menu.
  enum TestScenario: String, CaseIterable, Identifiable, Sendable {
    case firstLaunch = "first-launch"
    case emptyLibrary = "empty-library"
    case practiceNoTakes = "practice-no-takes"
    case oneTake = "one-take"
    case severalTakes = "several-takes"
    case referenceWithTakes = "reference-with-takes"
    case largeLibrary = "large-library"
    case longText = "long-text"
    case microphoneDenied = "microphone-denied"
    case noSpeech = "no-speech"
    case transcriptionFailed = "transcription-failed"
    case storageFull = "storage-full"
    case interruption = "interruption"
    case missingAudio = "missing-audio"
    case damagedLibrary = "damaged-library"

    var id: String { rawValue }

    var group: ScenarioGroup {
      switch self {
      case .firstLaunch, .emptyLibrary, .practiceNoTakes:
        .onboarding
      case .oneTake, .severalTakes, .referenceWithTakes, .largeLibrary, .longText:
        .library
      case .microphoneDenied, .noSpeech, .transcriptionFailed, .storageFull, .interruption,
        .missingAudio, .damagedLibrary:
        .failures
      }
    }

    var title: String {
      switch self {
      case .firstLaunch: "First launch"
      case .emptyLibrary: "Empty library"
      case .practiceNoTakes: "Practice with no takes"
      case .oneTake: "One take"
      case .severalTakes: "Several takes"
      case .referenceWithTakes: "With reference and takes"
      case .largeLibrary: "Large library (200)"
      case .longText: "Long names and transcript"
      case .microphoneDenied: "Microphone denied"
      case .noSpeech: "No speech heard"
      case .transcriptionFailed: "Transcription unavailable"
      case .storageFull: "Storage full on save"
      case .interruption: "Call interruption"
      case .missingAudio: "Missing audio file"
      case .damagedLibrary: "Damaged library file"
      }
    }

    /// Plain-English one-line summary shown in the debug menu.
    var summary: String {
      switch self {
      case .firstLaunch:
        "Welcome screen over an empty library."
      case .emptyLibrary:
        "Library after welcome, with no practices yet."
      case .practiceNoTakes:
        "A practice with a reference ready for its first take."
      case .oneTake:
        "One standalone practice with a single take."
      case .severalTakes:
        "A prompted practice with four takes to switch between."
      case .referenceWithTakes:
        "A practice with a reference and three takes in Compare."
      case .largeLibrary:
        "Two hundred practices across dates, including archived."
      case .longText:
        "Long practice titles, prompt, and a multi-paragraph transcript."
      case .microphoneDenied:
        "Tap Record take to hit the real microphone-denied alert."
      case .noSpeech:
        "Record and stop to hit the real no-speech save rejection."
      case .transcriptionFailed:
        "Record and stop to save audio without a transcript."
      case .storageFull:
        "Record and stop to hit a disk-full save error with retry."
      case .interruption:
        "Tap Record take; a simulated call interrupts and saves it."
      case .missingAudio:
        "Reference and take audio files missing from disk."
      case .damagedLibrary:
        "Corrupt library index that refuses to overwrite existing files."
      }
    }
  }

  enum ScenarioLaunchRequest: Equatable, Sendable {
    case none
    case scenario(TestScenario)
    case unknown(String)
  }

  struct ScenarioLaunchConfiguration: Equatable, Sendable {
    static let scenarioFlag = "-ichido-scenario"
    static let hideBadgeFlag = "-ichido-hide-scenario-badge"
    static let openMenuFlag = "-ichido-scenario-menu"

    let request: ScenarioLaunchRequest
    let hidesBadge: Bool
    let opensMenu: Bool

    static func parse(arguments: [String] = CommandLine.arguments) -> ScenarioLaunchConfiguration {
      var request: ScenarioLaunchRequest = .none
      if let flagIndex = arguments.firstIndex(of: scenarioFlag) {
        let valueIndex = flagIndex + 1
        if arguments.indices.contains(valueIndex) {
          let raw = arguments[valueIndex]
          if let matched = TestScenario(rawValue: raw) {
            request = .scenario(matched)
          } else {
            request = .unknown(raw)
          }
        } else {
          request = .unknown("")
        }
      }
      return ScenarioLaunchConfiguration(
        request: request,
        hidesBadge: arguments.contains(hideBadgeFlag),
        opensMenu: arguments.contains(openMenuFlag)
      )
    }

    static var validIDsDescription: String {
      TestScenario.allCases.map(\.rawValue).joined(separator: ", ")
    }
  }

  enum ScenarioError: LocalizedError, Equatable {
    case unknownScenario(String)
    case unavailable

    var errorDescription: String? {
      switch self {
      case .unknownScenario(let id):
        "Unknown scenario '\(id)'. Valid scenarios: \(ScenarioLaunchConfiguration.validIDsDescription)"
      case .unavailable:
        "Test scenarios are disabled in this build environment."
      }
    }
  }
#endif
