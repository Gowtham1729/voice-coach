import AVFoundation
import Foundation
import VoiceCoachCore
import VoiceCoachSession

/// Audio-input permission edge for `AppModel`. Live uses `AVCaptureDevice`; tests and scenarios
/// replace it so bad paths run the real error handling without touching system permissions.
struct MicrophoneAuthorization: Sendable {
  var status: @MainActor @Sendable () -> AVAuthorizationStatus
  var request: @MainActor @Sendable (@escaping @Sendable (Bool) -> Void) -> Void

  static let live = MicrophoneAuthorization(
    status: { AVCaptureDevice.authorizationStatus(for: .audio) },
    request: { completion in
      AVCaptureDevice.requestAccess(for: .audio, completionHandler: completion)
    }
  )

  static func fixed(_ state: AVAuthorizationStatus) -> MicrophoneAuthorization {
    MicrophoneAuthorization(
      status: { state },
      request: { completion in completion(state == .authorized) }
    )
  }
}

/// Live service graph for the app coordinator. Protocol-backed edges keep platform
/// services replaceable without leaking them into SwiftUI views.
@MainActor
struct AppDependencies {
  let recorder: any AudioRecording
  let systemAudioCapture: any SystemAudioCapturing
  let sessionStore: any SessionStoring
  let sessionChatResponder: any SessionChatResponding
  var transcribe:
    @Sendable (URL, TranscriptionEnginePreference, Locale?) async throws -> TranscriptionOutcome = {
      url, engine, locale in
      try await TranscriptionService(preferredEngine: engine, locale: locale).transcribe(url: url)
    }
  var preparePracticeClip:
    @Sendable (URL, URL, Double, Double) async throws -> AnalysisResult = {
      source, destination, start, end in
      try await Task.detached(priority: .userInitiated) {
        try AudioImportService.trimAudio(from: source, to: destination, start: start, end: end)
        return try AudioAnalyzer().analyze(url: destination)
      }.value
    }
  var soundComparison: any SoundComparing = NoSoundComparison()
  var microphoneAccess: MicrophoneAuthorization = .live
  var userDefaults: UserDefaults = .standard

  static func live(storageRoot: URL? = nil, userDefaults: UserDefaults = .standard) throws
    -> AppDependencies
  {
    #if os(macOS)
      let systemAudioCapture = SystemAudioCapture()
    #else
      let systemAudioCapture = DeviceAudio.makeCapture()
    #endif
    return AppDependencies(
      recorder: AudioRecorder(),
      systemAudioCapture: systemAudioCapture,
      sessionStore: try SessionStore(rootURL: storageRoot),
      sessionChatResponder: LocalSessionChatResponder(),
      soundComparison: LocalSoundComparisonService(),
      userDefaults: userDefaults
    )
  }
}
