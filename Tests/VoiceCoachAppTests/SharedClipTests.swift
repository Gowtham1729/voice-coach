#if os(iOS)
  import AVFoundation
  import Foundation
  import Testing
  import VoiceCoachCore
  import VoiceCoachSession

  @testable import Ichido

  /// From the share sheet to a saved practice, with real files and a real library.
  @Suite("iPhone shared clips", .serialized)
  @MainActor
  struct SharedClipTests {
    /// A phone with an inbox beside its library, and the app as it is right after it came back.
    @MainActor
    private final class Setup {
      let phone: PhoneFixture
      let app: AppState
      var opener: SharedClipOpener!
      var isCovered = false
      private(set) var inbox: SharedInbox

      init(root: URL? = nil) throws {
        phone = try PhoneFixture(root: root)
        app = AppState(model: phone.model, access: phone.access)
        inbox = SharedInbox(root: phone.root.appendingPathComponent("Group/SharedClips"))
        opener = SharedClipOpener(isCovered: { [unowned self] in isCovered })
        setFreeSpace(.max / 2)
        comeBack()
      }

      func setFreeSpace(_ bytes: Int64) {
        inbox.freeSpace = { _ in bytes }
        phone.model.sharedInbox = inbox
      }

      func comeBack() { opener.appCameBack() }

      /// True while a file still waits.
      @discardableResult
      func look() -> Bool {
        let waits = opener.openNext(in: app)
        app.follow(phone.model.destination)
        return waits
      }

      /// Uses the extension's own code.
      @discardableResult
      func share(_ file: URL) async throws -> UUID {
        let before = Set(inbox.files().map(\.id))
        let session = ShareSession(items: [.of(file)], inbox: inbox)
        await session.start()?.value
        try #require(session.phase == .saved)
        return try #require(inbox.files().first { !before.contains($0.id) }).id
      }

      func sound(_ name: String = "Train.m4a", seconds: Double = 2, amplitude: Float = 0.3)
        throws -> URL
      {
        try SharedMedia.sound(
          in: phone.root, name: name, seconds: seconds, amplitude: amplitude)
      }

      func ready() async throws {
        for _ in 0..<2000 where phone.model.mimicIsPreparing {
          try await Task.sleep(for: .milliseconds(5))
        }
        try #require(!phone.model.mimicIsPreparing)
      }

      func createPractice() async throws {
        let draft = try #require(phone.model.mimicDraft)
        let selection = PracticeClipSelection(phraseID: nil, start: 0.2, end: 1.6)
        await phone.model.createPracticeSessions(draftID: draft.id, selections: [selection])?.value
        app.follow(phone.model.destination)
      }
    }

    private func withSetup(_ action: (Setup) async throws -> Void) async throws {
      let setup = try Setup()
      defer { setup.phone.cleanUp() }
      try await action(setup)
    }

    @Test("A shared file opens Choose a phrase and becomes one practice", arguments: ["m4a", "mov"])
    func wholeWay(type: String) async throws {
      try await withSetup { setup in
        let model = setup.phone.model
        let file =
          type == "mov"
          ? try await SharedMedia.video(in: setup.phone.root, name: "Station.mov", hasSound: true)
          : try setup.sound()
        let original = try Data(contentsOf: file)
        let id = try await setup.share(file)
        #expect(!setup.look())
        #expect(setup.app.path == [.clip])
        try await setup.ready()
        let draft = try #require(model.mimicDraft)
        #expect(abs(draft.duration - 2) < 0.15 && draft.peaks.contains { $0 > 0.1 })
        #expect(draft.sourceName == file.deletingPathExtension().lastPathComponent)
        #expect(model.openClip?.id == id && setup.inbox.everything.isEmpty)

        try await setup.createPractice()
        #expect(model.sessions.count == 2 && setup.app.path == [.practice])
        let practice = try #require(setup.app.session)
        let reference = try #require(practice.mimicReference)
        let saved = try AVAudioFile(forReading: reference.take.audioURL)
        #expect(abs(Double(saved.length) / saved.processingFormat.sampleRate - 1.4) < 0.05)
        #expect(reference.sourceStart == 0.2 && reference.sourceEnd == 1.6)
        #expect(practice.takes.isEmpty && model.workingClips.isEmpty)
        #expect(try Data(contentsOf: file) == original)
        setup.comeBack()
        #expect(!setup.look() && model.sessions.count == 2)
      }
    }

    @Test("A file waits for a recording, another clip, a sheet and unsaved screens")
    func waits() async throws {
      try await withSetup { setup in
        let (model, app) = (setup.phone.model, setup.app)
        try await setup.share(try setup.sound())

        app.open(setup.phone.sessionID)
        app.recordTake()
        try await setup.phone.until(app.recorder) { $0.phase == .recording }
        #expect(setup.look() && app.recorder.phase == .recording)
        try await setup.phone.finishRecording(app.recorder)
        // The new recording stays on screen. The file has its turn in Library.
        #expect(setup.look() && app.path == [.practice])
        app.path = []
        setup.isCovered = true
        #expect(setup.look() && app.path.isEmpty)
        setup.isCovered = false
        app.start(.freeSpeech)
        setup.comeBack()
        #expect(setup.look() && app.path == [.practice] && app.session == nil)
        app.path = [.writeLine]
        setup.comeBack()
        #expect(setup.look() && app.path == [.writeLine])
        app.path = []
        #expect(!setup.look() && app.path == [.clip])
        try await setup.ready()

        let first = try #require(model.openClip?.id)
        try await setup.share(try setup.sound("Bus.m4a"))
        setup.comeBack()
        #expect(setup.look() && model.openClip?.id == first)
        try await setup.createPractice()
        #expect(setup.look() && app.path == [.practice])
        app.path = []
        #expect(!setup.look() && app.path == [.clip])
        try await setup.ready()
        #expect(model.mimicDraft?.sourceName == "Bus")
      }
    }

    @Test("A Control Center launch leaves a shared clip waiting for Library")
    func audioControlFirst() async throws {
      try await withSetup { setup in
        let id = try await setup.share(try setup.sound())
        let request = AudioControlRequest.shared
        request.isWaiting = true
        defer { request.isWaiting = false }
        #expect(setup.look() && setup.app.path.isEmpty)
        request.isWaiting = false
        setup.app.path = [.deviceAudioIntro]
        #expect(setup.look() && setup.inbox.files().map(\.id) == [id])
        setup.app.path = []
        #expect(!setup.look() && setup.app.path == [.clip])
        try await setup.ready()
        #expect(setup.phone.model.openClip?.id == id)
      }
    }

    @Test("Coming back to a saved practice opens the file at once")
    func fromPractice() async throws {
      try await withSetup { setup in
        setup.app.open(setup.phone.sessionID)
        try await setup.share(try setup.sound())
        setup.comeBack()
        #expect(!setup.look() && setup.app.path.last == .clip)
        try await setup.ready()
        #expect(setup.phone.model.openClip != nil && setup.phone.model.sessions.count == 1)
      }
    }

    @Test("A launch opens a waiting file, also after the app was ended while reading it")
    func coldStart() async throws {
      try await withSetup { setup in
        let id = try await setup.share(try setup.sound())
        let file = try #require(setup.inbox.files().first)
        try setup.phone.model.clipStore.write(
          WorkingClip(
            id: id, source: AudioImportService.source(for: file.url), sourceName: "Train",
            lastUsed: Date()))
        let next = try Setup(root: setup.phone.root)
        #expect(next.phone.model.workingClips.isEmpty)
        #expect(!next.look())
        try await next.ready()
        #expect(next.phone.model.openClip?.id == id && next.inbox.everything.isEmpty)
      }
    }

    @Test("Ended between reading a file and removing it, the app still has one clip")
    func noDuplicate() async throws {
      try await withSetup { setup in
        let sound = try setup.sound()
        let id = try await setup.share(sound)
        setup.look()
        try await setup.ready()
        _ = try setup.inbox.stage(sound, as: id, name: "Train", fileExtension: "m4a")
        try setup.inbox.publish(id)

        let next = try Setup(root: setup.phone.root)
        #expect(next.phone.model.workingClips.map(\.id) == [id])
        #expect(!next.look() && next.inbox.everything.isEmpty)
        try await next.ready()
        #expect(next.phone.model.workingClips.map(\.id) == [id])
        #expect(next.phone.model.openClip?.id == id && next.app.path == [.clip])
      }
    }

    @Test("When saving the practice fails, the clip stays and can be saved again")
    func failedSave() async throws {
      try await withSetup { setup in
        try await setup.share(try setup.sound())
        setup.look()
        try await setup.ready()
        setup.phone.store.fails = true
        try await setup.createPractice()
        #expect(setup.phone.model.sessions.count == 1 && setup.phone.model.openClip != nil)
        setup.phone.store.fails = false
        try await setup.createPractice()
        #expect(setup.phone.model.sessions.count == 2 && setup.phone.model.workingClips.isEmpty)
      }
    }

    @Test("Silent and very short files are explained once and removed")
    func unusable() async throws {
      try await withSetup { setup in
        let model = setup.phone.model
        for file in [
          try setup.sound("Quiet.wav", amplitude: 0), try setup.sound("Short.wav", seconds: 0.4),
        ] {
          try await setup.share(file)
          setup.comeBack()
          setup.look()
          try await setup.ready()
          #expect(model.errorMessage != nil && model.mimicDraft == nil)
          #expect(setup.inbox.everything.isEmpty && model.workingClips.isEmpty)
          #expect(FileManager.default.fileExists(atPath: file.path))
          model.clearError()
          model.leaveClip()
          model.destination = .home
          setup.app.path = []
          setup.comeBack()
          #expect(!setup.look() && setup.app.path.isEmpty)
        }
      }
    }

    @Test("Leaving while a file is still being read drops it")
    func leaving() async throws {
      try await withSetup { setup in
        try await setup.share(try setup.sound(seconds: 20))
        setup.look()
        #expect(setup.phone.model.mimicIsPreparing)
        setup.phone.model.leaveClip()
        for _ in 0..<1000 where !setup.inbox.everything.isEmpty {
          try await Task.sleep(for: .milliseconds(5))
        }
        #expect(setup.inbox.everything.isEmpty && setup.phone.model.workingClips.isEmpty)
        #expect(setup.phone.model.errorMessage == nil)
      }
    }

    @Test("Without room to read it, a file stays for the next time the app is opened")
    func noRoom() async throws {
      try await withSetup { setup in
        let model = setup.phone.model
        let id = try await setup.share(try setup.sound("Quiet.wav", amplitude: 0))
        setup.setFreeSpace(1000)
        setup.look()
        try await setup.ready()
        model.clearError()
        model.leaveClip()
        model.destination = .home
        setup.app.path = []
        #expect(!setup.look() && setup.inbox.files().map(\.id) == [id])
        setup.setFreeSpace(.max / 2)
        setup.comeBack()
        setup.look()
        try await setup.ready()
        #expect(model.errorMessage != nil && setup.inbox.everything.isEmpty)
      }
    }

    @Test("An unreadable library leaves shared files alone, even old ones")
    func unreadableLibrary() async throws {
      try await withSetup { setup in
        try await setup.share(try setup.sound())
        setup.phone.model.libraryLoadFailed = true
        #expect(!setup.look())
        #expect(setup.inbox.files().count == 1 && setup.app.path.isEmpty)
      }
    }

    @Test("Without an inbox, as in a test scenario, nothing is taken")
    func noInbox() async throws {
      try await withSetup { setup in
        try await setup.share(try setup.sound())
        setup.phone.model.sharedInbox = nil
        #expect(!setup.look() && setup.app.path.isEmpty && setup.inbox.files().count == 1)
      }
    }

    @Test("The app carries the share extension")
    func embedded() throws {
      let plugins = try #require(Bundle.main.builtInPlugInsURL)
      let share = try #require(
        Bundle(url: plugins.appendingPathComponent("IchidoShare.appex")))
      #expect(share.bundleIdentifier == "com.gowtham1729.ichido.share")
      for key in ["CFBundleVersion", "CFBundleShortVersionString"] {
        #expect(
          share.object(forInfoDictionaryKey: key) as? String
            == Bundle.main.object(forInfoDictionaryKey: key) as? String)
      }
      let point = share.object(forInfoDictionaryKey: "NSExtension") as? [String: Any]
      #expect(point?["NSExtensionPointIdentifier"] as? String == "com.apple.share-services")
    }
  }
#endif
