import ActivityKit
import Foundation
import UIKit

/// Turns the length of the recorded sound into what the Live Activity shows. The timer there runs
/// by itself, so it only needs a new state when it would be wrong.
struct CaptureClock {
  typealias State = CaptureActivityAttributes.ContentState
  /// How far the timer may be off, and how long the sound may stand still.
  static let tolerance: TimeInterval = 1

  private(set) var state = State.waiting
  private var recorded: TimeInterval = 0
  private var grewAt = Date.distantPast

  /// True when there is something new to show.
  mutating func read(_ recorded: TimeInterval, now: Date) -> Bool {
    let old = state
    if recorded > self.recorded {
      self.recorded = recorded
      grewAt = now
      let since = now.addingTimeInterval(-recorded)
      if case .recording(let shown) = state,
        abs(shown.timeIntervalSince(since)) <= Self.tolerance
      {
        return false
      }
      state = .recording(since: since)
    } else if case .recording = state, now.timeIntervalSince(grewAt) > Self.tolerance {
      state = .quiet(seconds: recorded)
    }
    return state != old
  }
}

/// The Live Activity of the one recording of another app's sound. If iOS refuses it or the person
/// closes it, recording goes on and Stop stays in Ichido.
@MainActor
final class CaptureLiveActivity: CaptureStatusShowing {
  typealias Live = Activity<CaptureActivityAttributes>

  /// Without word from Ichido for this long, the activity stops claiming that it records.
  static let trust: TimeInterval = 120
  private static let limit: TimeInterval = 90

  private struct Run {
    let id: UUID
    let stop: @MainActor () -> Void
    var clock = CaptureClock()
    var activityID: String?
    var sentAt = Date.distantPast
    var wasInBackground = false
  }

  /// Shared, because Stop on the Lock Screen knows only the recording, not who runs it.
  private static var run: Run?
  /// Changes reach iOS in the order they were made.
  private static var lastChange: Task<Void, Never>?

  // MARK: - The recording

  func begin(_ id: UUID, stop: @escaping @MainActor () -> Void) {
    end()
    Self.run = Run(id: id, stop: stop)
    request()
  }

  func update(recorded: TimeInterval) {
    let now = Date()
    guard var run = Self.run else { return }
    let changed = run.clock.read(recorded, now: now)
    Self.run = run
    if run.wasInBackground, UIApplication.shared.applicationState == .active { return request() }
    // Waiting can take long, so iOS hears now and then that it is still true.
    let isDue = now.timeIntervalSince(run.sentAt) > Self.trust / 2
    guard changed || isDue else { return }
    run.sentAt = now
    Self.run = run
    if let activityID = run.activityID {
      let content = Self.content(run.clock.state, now: now)
      Self.enqueue { await Self.find(activityID)?.update(content) }
    }
  }

  func end() {
    guard let run = Self.run else { return }
    Self.run = nil
    if run.activityID != nil { Self.close(run.id) }
  }

  private func request() {
    guard var run = Self.run, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    let now = Date()
    run.wasInBackground = false
    run.sentAt = now
    do {
      run.activityID = try Live.request(
        attributes: CaptureActivityAttributes(captureID: run.id),
        content: Self.content(run.clock.state, now: now)
      ).id
    } catch ActivityAuthorizationError.visibility {
      // The person was already in the other app. Tried again when they come back.
      run.wasInBackground = true
    } catch {}
    Self.run = run
  }

  static func content(
    _ state: CaptureClock.State, now: Date
  ) -> ActivityContent<CaptureClock.State> {
    // The timer stands at 1:30 from then on, and the recording is over.
    let staleDate =
      if case .recording(let since) = state { since.addingTimeInterval(limit + 5) } else {
        now.addingTimeInterval(trust)
      }
    return ActivityContent(state: state, staleDate: staleDate)
  }

  // MARK: - From outside

  /// Stop on the Lock Screen or in the Island. A button left over from another recording only
  /// removes its own activity.
  static func stop(_ id: UUID) async {
    if let run, run.id == id { run.stop() }
    close(id)
    await lastChange?.value
  }

  /// Call once at launch. Nothing records yet, so whatever is on screen is from an app that was
  /// ended.
  static func prepare() {
    StopCaptureIntent.stop = stop
    for id in Live.activities.map(\.attributes.captureID) { close(id) }
    NotificationCenter.default.addObserver(
      forName: UIApplication.willTerminateNotification, object: nil, queue: .main
    ) { _ in endBeforeExit() }
  }

  /// Closing the app in the app switcher ends the recording too. iOS waits only for this call.
  private nonisolated static func endBeforeExit() {
    let done = DispatchSemaphore(value: 0)
    Task.detached {
      for activity in Live.activities { await activity.end(nil, dismissalPolicy: .immediate) }
      done.signal()
    }
    _ = done.wait(timeout: .now() + 2)
  }

  private static func close(_ id: UUID) {
    // iOS may suspend the app right after a recording ends.
    let task = UIApplication.shared.beginBackgroundTask()
    enqueue {
      for activity in Live.activities where activity.attributes.captureID == id {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
      await UIApplication.shared.endBackgroundTask(task)
    }
  }

  private static func enqueue(_ change: @escaping @Sendable () async -> Void) {
    let previous = lastChange
    lastChange = Task {
      await previous?.value
      await change()
    }
  }

  private nonisolated static func find(_ id: String) -> Live? {
    Live.activities.first { $0.id == id }
  }
}
