import ActivityKit
import AppIntents
import Foundation

/// What the Lock Screen and the Dynamic Island know about a recording of another app's sound.
/// Anyone near the phone can read them, so there is no app name, title, transcript or sound level.
struct CaptureActivityAttributes: ActivityAttributes {
  enum ContentState: Codable, Hashable {
    case waiting
    /// Counts up from a date that puts the timer level with the sound already in the file.
    case recording(since: Date)
    /// Recording is on, but the other app sends nothing to save, so the timer stands still.
    case quiet(seconds: TimeInterval)
  }

  let captureID: UUID
}

/// Stop on the Lock Screen and in the expanded Dynamic Island. iOS runs it in the app, not in the
/// widget extension, and starts the app for it when needed.
struct StopCaptureIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "Stop recording app audio"
  static let isDiscoverable = false
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

  /// Set by the app at launch. It only ever stops the one recording the button was shown for.
  @MainActor static var stop: (UUID) async -> Void = { _ in }

  @Parameter(title: "Recording") var captureID: String

  init() {}
  init(captureID: UUID) { self.captureID = captureID.uuidString }

  @MainActor
  func perform() async throws -> some IntentResult {
    if let id = UUID(uuidString: captureID) { await Self.stop(id) }
    return .result()
  }
}
