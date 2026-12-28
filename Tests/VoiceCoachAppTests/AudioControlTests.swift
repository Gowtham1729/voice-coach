#if os(iOS)
  import AppIntents
  import Foundation
  import Testing
  import VoiceCoachSession

  @testable import Ichido

  @Suite("Record iPhone audio control", .serialized)
  @MainActor
  struct AudioControlTests {
    private func withControl(
      explained: Bool = true,
      _ action: @MainActor (PhoneFixture, AppState, TestSystemAudioCapture) async throws -> Void
    ) async throws {
      let defaults = UserDefaults.standard
      let before = defaults.object(forKey: DeviceAudioIntro.key)
      defaults.set(explained, forKey: DeviceAudioIntro.key)
      defer { defaults.set(before, forKey: DeviceAudioIntro.key) }
      let capture = TestSystemAudioCapture()
      capture.delaysStart = true
      let phone = try PhoneFixture(capture: capture)
      defer { phone.cleanUp() }
      try await action(phone, AppState(model: phone.model, access: phone.access), capture)
    }

    private func tap(_ app: AppState) { app.recordAppAudioFromControl(isAvailable: true) }

    @Test("The intent needs an unlocked iPhone and only leaves one request")
    func intent() async throws {
      guard #available(iOS 27, *) else { return }
      #expect(RecordAudioIntent.authenticationPolicy == .requiresAuthentication)
      #expect(!RecordAudioIntent.isDiscoverable)
      let request = AudioControlRequest.shared
      _ = try await RecordAudioIntent().perform()
      _ = try await RecordAudioIntent().perform()
      #expect(request.isWaiting)
      // Taken back before the app that hosts these tests answers it.
      request.isWaiting = false
    }

    @Test("The first tap explains, later ones go straight to Apple's prompt")
    func introduction() async throws {
      try await withControl(explained: false) { _, app, capture in
        tap(app)
        tap(app)
        #expect(app.path == [.deviceAudioIntro] && capture.requestCount == 0)
        app.continueToSharing()
        #expect(capture.requestCount == 1)
        app.path = []
        app.model.cancelMimicPreparation()
        tap(app)
        #expect(capture.requestCount == 2)
      }
    }

    @Test("Tapping again never asks twice and never stops a capture")
    func repeated() async throws {
      try await withControl { phone, app, capture in
        tap(app)
        tap(app)
        #expect(capture.requestCount == 1 && phone.model.isRequestingPermission)
        capture.completeStart()
        app.deviceAudioChanged(isCapturing: true)
        let stops = capture.stopCount
        tap(app)
        tap(app)
        #expect(phone.model.isCapturingMimicReference && app.path == [.deviceAudio])
        #expect(capture.requestCount == 1 && capture.stopCount == stops)
      }
    }

    @Test("Cancel leads to Library, a late answer records nothing, and trying again works")
    func cancelled() async throws {
      try await withControl { phone, app, capture in
        tap(app)
        phone.model.cancelMimicPreparation()
        app.sharingRequestEnded()
        #expect(app.path.isEmpty && !phone.model.isRequestingPermission)
        #expect(phone.model.errorMessage == nil)
        capture.completeStart()
        #expect(!phone.model.isCapturingMimicReference && phone.model.workingClips.isEmpty)
        #expect(phone.model.clipStore.recover().isEmpty)

        tap(app)
        capture.completeStart(at: 1)
        #expect(phone.model.isCapturingMimicReference)
      }
    }

    @Test("A refused prompt says so and can be tried again")
    func denied() async throws {
      try await withControl { phone, app, capture in
        capture.shouldFail = true
        tap(app)
        capture.completeStart()
        app.sharingRequestEnded()
        #expect(app.path.isEmpty && phone.model.errorMessage != nil)
        #expect(phone.model.canRecordTake)
        capture.shouldFail = false
        tap(app)
        capture.completeStart(at: 1)
        #expect(phone.model.isCapturingMimicReference && phone.model.errorMessage == nil)
      }
    }

    @Test("Nothing starts where sharing isn't available or the library can't be read")
    func unavailable() async throws {
      try await withControl { phone, app, capture in
        app.recordAppAudioFromControl(isAvailable: false)
        #expect(phone.model.errorMessage != nil && app.path.isEmpty)
        phone.model.clearError()
        phone.model.libraryLoadFailed = true
        tap(app)
        #expect(phone.model.errorMessage != nil && app.path.isEmpty)
        #expect(capture.requestCount == 0)
      }
    }

    @Test("A recording goes on, and saving finishes first")
    func recording() async throws {
      try await withControl { phone, app, capture in
        app.open(phone.sessionID)
        app.recordTake()
        #expect(app.recorder.phase == .starting)
        tap(app)
        #expect(app.recorder.phase == .starting)
        for _ in 0..<400 where !app.recorder.isLive { try await Task.sleep(for: .milliseconds(5)) }
        tap(app)
        #expect(app.recorder.isLive && app.path == [.practice])
        app.recorder.discard()

        phone.model.isAnalyzing = true
        tap(app)
        #expect(phone.model.errorMessage != nil && app.path == [.practice])
        phone.model.isAnalyzing = false
        #expect(capture.requestCount == 0)
      }
    }

    @Test("A clip that is open keeps its 24 hours, and an import can't end a capture")
    func openWork() async throws {
      try await withControl { phone, app, capture in
        let file = phone.root.appendingPathComponent("Clip.wav")
        try FakeAudio.writeTone(to: file, seconds: 3)
        phone.model.prepareMimicReference(from: file)
        for _ in 0..<1000 where phone.model.mimicIsPreparing {
          try await Task.sleep(for: .milliseconds(5))
        }
        phone.model.destination = .mimicStart
        app.follow(.mimicStart)
        let clip = try #require(phone.model.openClip)

        tap(app)
        capture.completeStart()
        app.deviceAudioChanged(isCapturing: true)
        #expect(phone.model.isCapturingMimicReference && app.path == [.deviceAudio])
        #expect(phone.model.workingClips.map(\.id) == [clip.id])
        #expect(phone.model.workingClips.first?.keptUntil != nil)
        #expect(
          FileManager.default.fileExists(atPath: phone.model.clipStore.audioURL(clip.id).path))

        let copies = phone.root.appendingPathComponent("picked")
        phone.model.importClip(try await PickedClip.copy(file, in: copies))
        #expect(phone.model.isCapturingMimicReference)
      }
    }
  }
#endif
