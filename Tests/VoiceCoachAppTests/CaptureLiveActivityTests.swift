#if os(iOS)
  import ActivityKit
  import AVFoundation
  import Foundation
  import Testing
  import VoiceCoachCore
  import VoiceCoachSession

  @testable import Ichido

  @Suite("Live Activity timer")
  struct CaptureClockTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000)

    /// `#expect` can't call a mutating function.
    private final class Reader {
      private var clock = CaptureClock()
      var state: CaptureClock.State { clock.state }
      func read(_ recorded: TimeInterval, now: Date) -> Bool { clock.read(recorded, now: now) }
    }

    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test("Waiting never becomes time. The timer starts level with the sound in the file")
    func waitingThenSound() {
      let clock = Reader()
      for second in 0..<300 { #expect(!clock.read(0, now: at(Double(second)))) }
      #expect(clock.state == .waiting)
      #expect(clock.read(0.1, now: at(300)))
      #expect(clock.state == .recording(since: at(299.9)))
      for tick in 1...600 {
        #expect(!clock.read(0.1 + Double(tick) / 20, now: at(300 + Double(tick) / 20)))
      }
    }

    @Test("The timer stands still while no sound arrives, and goes on where it stood")
    func pause() {
      let clock = Reader()
      _ = clock.read(5, now: at(5))
      #expect(!clock.read(5, now: at(6)))
      #expect(clock.read(5, now: at(6.1)))
      #expect(clock.state == .quiet(seconds: 5))
      #expect(!clock.read(5, now: at(60)))
      #expect(clock.read(5.1, now: at(60)))
      #expect(clock.state == .recording(since: at(54.9)))
    }

    @Test("Sound that is lost moves the timer back once it is off by more than a second")
    func drift() {
      let clock = Reader()
      _ = clock.read(1, now: at(1))
      #expect(!clock.read(9.2, now: at(10)))
      #expect(clock.read(18.5, now: at(20)))
      #expect(clock.state == .recording(since: at(1.5)))
    }
  }

  /// Uses the real ActivityKit of the simulator, with made-up sound.
  @Suite("Live Activity of a capture", .serialized)
  @MainActor
  struct CaptureLiveActivityTests {
    private typealias Live = CaptureLiveActivity.Live

    private func withCapture(
      _ action: @MainActor (AppModel, MeteredCapture, AppState) async throws -> Void
    ) async throws {
      let capture = MeteredCapture()
      let phone = try PhoneFixture(capture: capture, captureStatus: CaptureLiveActivity())
      defer { phone.cleanUp() }
      try await noneLeft()
      try await action(phone.model, capture, AppState(model: phone.model, access: phone.access))
      phone.model.cancelMimicPreparation()
      try await noneLeft()
    }

    private func noneLeft() async throws { try await until { Live.activities.isEmpty } }

    private func until(_ condition: () -> Bool) async throws {
      for _ in 0..<600 where !condition() { try await Task.sleep(for: .milliseconds(5)) }
      try #require(condition())
    }

    private func start(_ model: AppModel) throws -> UUID {
      model.captureMimicReferencePressed()
      #expect(model.isCapturingMimicReference)
      return try #require(model.mimicPreparationID)
    }

    /// What the button does once iOS has decided to run it.
    private func tapStop(_ id: UUID) async throws {
      _ = try await StopCaptureIntent(captureID: id).perform()
    }

    @Test("Waits for the first sound, then shows the time that is in the file")
    func lifecycle() async throws {
      try await withCapture { model, capture, _ in
        let id = try start(model)
        let live = try #require(Live.activities.first)
        #expect(Live.activities.count == 1 && live.attributes.captureID == id)
        #expect(live.content.state == .waiting)

        capture.hears(0.5)
        try await until { live.content.state != .waiting }
        guard case .recording(let since) = live.content.state else {
          Issue.record("Not recording")
          return
        }
        #expect(abs(since.timeIntervalSinceNow + 0.5) < 0.5)
        #expect(live.content.staleDate == since.addingTimeInterval(95))
      }
    }

    @Test("Nothing is shown before Apple's picker is answered, or when it is closed")
    func picker() async throws {
      try await withCapture { model, capture, _ in
        capture.delaysStart = true
        model.captureMimicReferencePressed()
        #expect(Live.activities.isEmpty)
        model.cancelMimicPreparation()
        capture.completeStart()
        #expect(Live.activities.isEmpty && !model.isCapturingMimicReference)
      }
    }

    @Test("Many taps on Stop end one recording once and open its clip")
    func stopOnce() async throws {
      try await withCapture { model, capture, app in
        let id = try start(model)
        capture.hears(2)
        let stops = capture.stopCount
        let taps = (0..<16).map { _ in Task { try await tapStop(id) } }
        for tap in taps { try await tap.value }
        #expect(capture.stopCount == stops + 1 && capture.requestCount == 1)
        #expect(Live.activities.isEmpty)

        app.follow(model.destination)
        #expect(app.path == [.clip] && model.openClip?.id == id)
        #expect(model.workingClips.map(\.id) == [id])
      }
    }

    @Test("A button left from an earlier recording leaves the next one alone")
    func oldButton() async throws {
      try await withCapture { model, capture, _ in
        let old = try start(model)
        capture.hears(2)
        try await tapStop(old)
        model.leaveClip()
        let current = try start(model)
        capture.hears(2)
        try await tapStop(old)
        try await tapStop(UUID())
        #expect(model.isCapturingMimicReference && model.mimicPreparationID == current)
        #expect(Live.activities.map(\.attributes.captureID) == [current])
        #expect(capture.requestCount == 2)
      }
    }

    @Test("A second tap on Stop in Ichido never opens Apple's picker again")
    func stopInApp() async throws {
      try await withCapture { model, capture, _ in
        _ = try start(model)
        capture.hears(0.2)
        model.stopCapture(model.mimicPreparationID)
        model.stopCapture(model.mimicPreparationID)
        #expect(capture.requestCount == 1 && !model.isCapturingMimicReference)
        #expect(model.workingClips.isEmpty)
      }
    }

    @Test("Stop before any sound keeps nothing and opens the page that says so")
    func stopWhileWaiting() async throws {
      try await withCapture { model, _, app in
        let id = try start(model)
        app.deviceAudioChanged(isCapturing: true)
        try await tapStop(id)
        app.deviceAudioChanged(isCapturing: false)
        #expect(app.path == [.noDeviceAudio] && model.workingClips.isEmpty)
      }
    }

    enum Ending: CaseIterable { case interrupted, full, discarded }

    @Test("The activity goes however the recording ends", arguments: Ending.allCases)
    func endings(_ ending: Ending) async throws {
      try await withCapture { model, capture, _ in
        let id = try start(model)
        capture.hears(2)
        #expect(Live.activities.count == 1)
        switch ending {
        case .interrupted: capture.onCaptureInterrupted?()
        // Without the timer, which may be late in the background.
        case .full:
          model.stopMimicReferenceCaptureTimer()
          capture.hears(88)
        case .discarded: model.cancelMimicPreparation()
        }
        try await until { !model.isCapturingMimicReference }
        try await noneLeft()
        #expect(model.workingClips.map(\.id) == (ending == .discarded ? [] : [id]))
        #expect(capture.requestCount == 1)
      }
    }

    @Test("Closing the activity leaves the recording and Stop in Ichido alone")
    func dismissed() async throws {
      try await withCapture { model, capture, _ in
        let id = try start(model)
        for live in Live.activities { await live.end(nil, dismissalPolicy: .immediate) }
        try await noneLeft()
        capture.hears(2)
        try await Task.sleep(for: .milliseconds(200))
        #expect(model.isCapturingMimicReference && Live.activities.isEmpty)
        model.stopCapture(id)
        #expect(model.openClip?.id == id)
      }
    }

    @Test("Without a Live Activity the recording works the same")
    func unavailable() async throws {
      let capture = MeteredCapture()
      let phone = try PhoneFixture(capture: capture)
      defer { phone.cleanUp() }
      let id = try start(phone.model)
      #expect(Live.activities.isEmpty)
      capture.hears(2)
      phone.model.stopCapture(id)
      #expect(phone.model.openClip?.id == id)
    }

    @Test("A launch removes an activity that an ended app left behind")
    func leftovers() async throws {
      let id = UUID()
      _ = try Live.request(
        attributes: CaptureActivityAttributes(captureID: id),
        content: CaptureLiveActivity.content(.waiting, now: Date()))
      #expect(Live.activities.count == 1)
      CaptureLiveActivity.prepare()
      try await noneLeft()
    }

    @Test("Shares only an ID and the time")
    func isPrivate() throws {
      let attributes = try JSONSerialization.jsonObject(
        with: JSONEncoder().encode(CaptureActivityAttributes(captureID: UUID())))
      #expect((attributes as? [String: Any])?.keys.sorted() == ["captureID"])
      let waiting = CaptureLiveActivity.content(.waiting, now: Date(timeIntervalSince1970: 0))
      #expect(waiting.staleDate == Date(timeIntervalSince1970: 120))
    }
  }

  /// Another app's sound, a given number of seconds at a time.
  private final class MeteredCapture: SystemAudioCapturing, @unchecked Sendable {
    var onCaptureInterrupted: (() -> Void)?
    @MainActor var onCaptureProgress: (@MainActor () -> Void)?
    var delaysStart = false
    private(set) var requestCount = 0
    private(set) var stopCount = 0
    private var writer: SoundOnlyWriter?
    private var pending: (@MainActor () -> Void)?

    var heardAudio: Bool { writer?.heardAudio ?? false }
    var capturedDuration: TimeInterval? { writer?.duration ?? 0 }
    func peakLevel() -> Float { writer?.level ?? -80 }

    @MainActor
    func requestStart(
      url: URL, completion: @escaping @MainActor @Sendable (Result<Void, Error>) -> Void
    ) {
      requestCount += 1
      writer = SoundOnlyWriter(url: url) { [weak self] in
        MainActor.assumeIsolated { self?.onCaptureProgress?() }
      }
      if delaysStart { pending = { completion(.success(())) } } else { completion(.success(())) }
    }

    @MainActor func completeStart() { pending?() }

    @MainActor
    func hears(_ seconds: Double) {
      let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
      let count = AVAudioFrameCount(seconds * 48_000)
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
      buffer.frameLength = count
      for index in 0..<Int(count) {
        buffer.floatChannelData![0][index] = 0.3 * Float(sin(Double(index) / 48))
      }
      try? writer?.append(buffer)
    }

    func stop() {
      stopCount += 1
      writer?.close()
    }
  }
#endif
