import AppIntents
import Observation

/// What the control asked for, until the app is on screen and can answer. Two taps are one request.
@MainActor
@Observable
final class AudioControlRequest {
  static let shared = AudioControlRequest()
  var isWaiting = false
}

/// Opens the app and leaves a request. It never starts, stops or records anything by itself.
@available(iOS 27, *)
struct RecordAudioIntent: OpenIntent {
  enum Destination: String, AppEnum {
    case audio
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Screen"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
      .audio: "Record iPhone audio"
    ]
  }

  static let title: LocalizedStringResource = "Record iPhone audio"
  static let isDiscoverable = false
  static let supportedModes: IntentModes = .foreground(.immediate)
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  // The iOS 26 SDK that pull request checks use doesn't have this yet.
  #if compiler(>=6.4)
    static let allowedExecutionTargets: IntentExecutionTargets = .main
  #endif

  @Parameter(title: "Screen") var target: Destination

  init() { target = .audio }

  @MainActor
  func perform() async throws -> some IntentResult {
    AudioControlRequest.shared.isWaiting = true
    return .result()
  }
}
