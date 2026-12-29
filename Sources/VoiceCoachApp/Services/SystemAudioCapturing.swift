import Foundation

protocol SystemAudioCapturing: AnyObject {
  var onCaptureInterrupted: (() -> Void)? { get set }
  /// Called at the first sound and when the recording is full. A timer may be late for them while
  /// the app is in the background.
  @MainActor var onCaptureProgress: (@MainActor () -> Void)? { get set }
  var heardAudio: Bool { get }
  /// Length of the clip so far when it doesn't start right away. Nil counts from the start.
  var capturedDuration: TimeInterval? { get }

  func peakLevel() -> Float
  @MainActor
  func requestStart(url: URL, completion: @escaping @MainActor @Sendable (Result<Void, Error>) -> Void)
  func stop()
}

extension SystemAudioCapturing {
  var capturedDuration: TimeInterval? { nil }
  @MainActor var onCaptureProgress: (@MainActor () -> Void)? {
    get { nil }
    set {}
  }
}

enum SystemAudioCaptureError: LocalizedError {
  case alreadyCapturing
  case setupFailed
  case permissionOrSilent
  /// Closing the system's own prompt is a choice, so no alert follows.
  case cancelled

  var errorDescription: String? {
    switch self {
    case .alreadyCapturing:
      "Capture is already running."
    case .cancelled:
      nil
    #if os(iOS)
      case .setupFailed:
        "iPhone audio couldn’t be recorded. Try again, and choose the entire screen."
      case .permissionOrSilent:
        "No sound was recorded. Play a clip in another app while recording. Some apps don’t let their sound be recorded."
    #else
      case .setupFailed:
        "Allow Ichido in System Settings → Privacy & Security → Screen & System Audio Recording."
      case .permissionOrSilent:
        "No Mac audio was captured. Play a clip while capturing. If audio was playing, check Ichido’s access in System Settings → Privacy & Security → Screen & System Audio Recording."
    #endif
    }
  }
}

#if !os(macOS)
  /// For an iPhone that can't record other apps. No button leads here.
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
