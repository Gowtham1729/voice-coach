import Foundation

protocol SystemAudioCapturing: AnyObject {
  var onCaptureInterrupted: (() -> Void)? { get set }
  var heardAudio: Bool { get }

  func peakLevel() -> Float
  @MainActor
  func requestStart(url: URL, completion: @escaping @MainActor @Sendable (Result<Void, Error>) -> Void)
  func stop()
}

enum SystemAudioCaptureError: LocalizedError {
  case alreadyCapturing
  case setupFailed
  case permissionOrSilent

  var errorDescription: String? {
    switch self {
    case .alreadyCapturing:
      "Capture is already running."
    case .setupFailed:
      "Allow Ichido in System Settings → Privacy & Security → Screen & System Audio Recording."
    case .permissionOrSilent:
      "No Mac audio was captured. Play a clip while capturing. If audio was playing, check Ichido’s access in System Settings → Privacy & Security → Screen & System Audio Recording."
    }
  }
}

#if !os(macOS)
  /// The iPhone app has no button for this yet.
  final class NoSystemAudioCapture: SystemAudioCapturing {
    var onCaptureInterrupted: (() -> Void)?
    var heardAudio: Bool { false }
    func peakLevel() -> Float { -80 }
    @MainActor
    func requestStart(
      url: URL, completion: @escaping @MainActor @Sendable (Result<Void, Error>) -> Void
    ) { completion(.failure(SystemAudioCaptureError.setupFailed)) }
    func stop() {}
  }
#endif
