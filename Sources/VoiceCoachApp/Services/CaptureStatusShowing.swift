import Foundation

/// Shows a running recording of another app's sound outside Ichido. Recording never depends on it.
@MainActor
protocol CaptureStatusShowing: AnyObject {
  /// `stop` ends this recording and no other.
  func begin(_ id: UUID, stop: @escaping @MainActor () -> Void)
  /// Call often. `recorded` is the length of the sound in the file.
  func update(recorded: TimeInterval)
  func end()
}

final class NoCaptureStatus: CaptureStatusShowing {
  func begin(_ id: UUID, stop: @escaping @MainActor () -> Void) {}
  func update(recorded: TimeInterval) {}
  func end() {}
}
