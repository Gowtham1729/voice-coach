import Foundation
import VoiceCoachCore
import VoiceCoachSession

/// Live service graph for the app coordinator. Protocol-backed edges keep platform
/// services replaceable without leaking them into SwiftUI views.
@MainActor
struct AppDependencies {
  let recorder: any AudioRecording
  let systemAudioCapture: any SystemAudioCapturing
  var captureStatus: any CaptureStatusShowing = NoCaptureStatus()
  let sessionStore: any SessionStoring
  let sessionChatResponder: any SessionChatResponding
  #if os(iOS)
    var titleStatus: @MainActor () -> SmartTitleGenerator.Status = { SmartTitleGenerator.status }
    var suggestTitle: @Sendable (String) async -> String? = SmartTitleGenerator.suggestTitle
  #endif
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

  static func live(storageRoot: URL? = nil) throws -> AppDependencies {
    #if os(macOS)
      let systemAudioCapture = SystemAudioCapture()
      let captureStatus = NoCaptureStatus()
    #else
      let systemAudioCapture = DeviceAudio.makeCapture()
      let captureStatus = CaptureLiveActivity()
    #endif
    return AppDependencies(
      recorder: AudioRecorder(),
      systemAudioCapture: systemAudioCapture,
      captureStatus: captureStatus,
      sessionStore: try SessionStore(rootURL: storageRoot),
      sessionChatResponder: LocalSessionChatResponder(),
      soundComparison: LocalSoundComparisonService()
    )
  }
}
