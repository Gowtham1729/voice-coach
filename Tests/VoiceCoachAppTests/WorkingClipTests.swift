#if os(iOS)
  import AVFoundation
  import Foundation
  import Testing
  import VoiceCoachCore
  import VoiceCoachSession

  @testable import Ichido

  @Suite("iPhone working clips", .serialized)
  @MainActor
  struct WorkingClipTests {
    private let day = WorkingClip.retention

    /// Records another app's sound up to Choose a phrase.
    private func openCapture(_ phone: PhoneFixture, _ app: AppState) async throws -> WorkingClip {
      phone.model.captureMimicReferencePressed()
      phone.model.mimicReferenceCaptureElapsed = 3
      phone.model.finishMimicReferenceCapture()
      app.follow(phone.model.destination)
      try await ready(phone)
      return try #require(phone.model.openClip)
    }

    private func ready(_ phone: PhoneFixture) async throws {
      for _ in 0..<1000 where phone.model.mimicIsPreparing {
        try await Task.sleep(for: .milliseconds(5))
      }
      #expect(!phone.model.mimicIsPreparing)
    }

    private func createPractice(_ phone: PhoneFixture, _ app: AppState) async throws -> UUID {
      let draft = try #require(phone.model.mimicDraft)
      let task = phone.model.createPracticeSessions(
        draftID: draft.id, selections: [PracticeClipSelection(phraseID: nil, start: 0.2, end: 1.6)])
      await task?.value
      app.follow(phone.model.destination)
      return try #require(app.practiceID)
    }

    private func withCapture(
      _ action: @MainActor (PhoneFixture, AppState, TestSystemAudioCapture) async throws -> Void
    ) async throws {
      let capture = TestSystemAudioCapture()
      let phone = try PhoneFixture(capture: capture)
      defer { phone.cleanUp() }
      try await action(phone, AppState(model: phone.model, access: phone.access), capture)
    }

    private func write(
      _ store: WorkingClips, source: TakeSource = .systemAudio, isReady: Bool = true,
      lastUsed: Date = Date(), keptUntil: Date? = nil, amplitude: Float = 0.3
    ) throws -> WorkingClip {
      let clip = WorkingClip(
        id: UUID(), source: source, sourceName: "Clip", lastUsed: lastUsed, keptUntil: keptUntil,
        isReady: isReady)
      try store.write(clip)
      try FakeAudio.writeTone(to: store.audioURL(clip.id), amplitude: amplitude, seconds: 3)
      return clip
    }

    @Test("The full clip outlives the first phrase, gives another, and goes only when finished")
    func anotherPhrase() async throws {
      try await withCapture { phone, app, _ in
        let clip = try await openCapture(phone, app)
        #expect(app.path == [.clip])
        let first = try await createPractice(phone, app)
        #expect(app.path == [.practice] && phone.model.openClip == nil)
        #expect(phone.model.workingClip(of: first)?.id == clip.id)

        phone.model.resumeClip(try #require(phone.model.workingClip(of: first)))
        #expect(app.path == [.practice])
        app.follow(phone.model.destination)
        #expect(app.path == [.clip] && app.practiceID == nil)
        try await ready(phone)
        #expect(app.path == [.clip] && phone.model.openClip?.id == clip.id)
        let second = try await createPractice(phone, app)
        #expect(second != first)
        #expect(phone.model.workingClip(of: second)?.practiceIDs == [first, second])

        phone.model.deleteClip(clip.id)
        #expect(phone.model.workingClips.isEmpty)
        let audio = phone.model.clipStore.audioURL(clip.id)
        #expect(!FileManager.default.fileExists(atPath: audio.path))
        for id in [first, second] {
          let practice = try #require(phone.model.sessions.first { $0.id == id })
          let reference = try #require(practice.mimicReference?.take.audioURL)
          #expect(FileManager.default.fileExists(atPath: reference.path))
        }
      }
    }

    @Test("Deleting a practice leaves its clip, and a failed save keeps both the clip and the page")
    func failedSave() async throws {
      try await withCapture { phone, app, _ in
        let clip = try await openCapture(phone, app)
        phone.store.fails = true
        let draft = try #require(phone.model.mimicDraft)
        await phone.model.createPracticeSessions(
          draftID: draft.id,
          selections: [PracticeClipSelection(phraseID: nil, start: 0.2, end: 1.6)])?.value
        #expect(phone.model.openClip?.id == clip.id && phone.model.mimicDraft != nil)
        #expect(phone.model.sessions.count == 1)
        phone.store.fails = false
        let id = try await createPractice(phone, app)
        app.deletePractice(id)
        #expect(phone.model.workingClips.map(\.id) == [clip.id])
      }
    }

    @Test("Leaving starts 24 hours once. Coming back or opening the app again never adds time")
    func retention() async throws {
      try await withCapture { phone, app, _ in
        let clip = try await openCapture(phone, app)
        #expect(clip.keptUntil == nil)
        phone.model.keepClips()
        let until = try #require(phone.model.openClip?.keptUntil)
        #expect(abs(until.timeIntervalSinceNow - day) < 5)
        phone.model.keepClips()
        app.path = []
        phone.model.resumeClip(try #require(phone.model.workingClips.first))
        app.follow(phone.model.destination)
        try await ready(phone)
        phone.model.keepClips()
        #expect(phone.model.openClip?.keptUntil == until)

        let relaunched = phone.model.clipStore.recover(now: until.addingTimeInterval(-60))
        #expect(relaunched.first?.keptUntil == until)

        // Away for longer than promised: the clip and its page are gone.
        phone.model.clearExpiredClips(now: until.addingTimeInterval(-1))
        #expect(phone.model.openClip != nil)
        phone.model.clearExpiredClips(now: until)
        #expect(phone.model.workingClips.isEmpty && phone.model.openClip == nil)
        #expect(phone.model.mimicDraft == nil)
      }
    }

    @Test("An expired clip can't be opened again")
    func expired() async throws {
      try await withCapture { phone, app, _ in
        var clip = try await openCapture(phone, app)
        app.path = []
        clip.keptUntil = Date().addingTimeInterval(-1)
        phone.model.workingClips = [clip]
        phone.model.resumeClip(clip)
        #expect(phone.model.openClip == nil && phone.model.workingClips.isEmpty)
        #expect(!phone.model.mimicIsPreparing)
      }
    }

    @Test("Leaving while phrases are looked for, then returning, isn't ended by the first run")
    func cancelledRun() async throws {
      try await withCapture { phone, app, _ in
        let clip = try await openCapture(phone, app)
        app.path = []
        for _ in 0..<5 {
          phone.model.resumeClip(clip)
          let run = phone.model.mimicPreparationID
          phone.model.leaveClip()
          phone.model.resumeClip(try #require(phone.model.workingClips.first))
          #expect(phone.model.mimicPreparationID != run)
          #expect(phone.model.mimicIsPreparing)
          try await ready(phone)
          #expect(phone.model.openClip?.id == clip.id && phone.model.mimicDraft != nil)
          phone.model.leaveClip()
        }
        let audio = phone.model.clipStore.audioURL(clip.id)
        #expect(FileManager.default.fileExists(atPath: audio.path))
      }
    }

    @Test("A capture without sound leaves no file and opens the page that says so")
    func silentCapture() async throws {
      try await withCapture { phone, app, capture in
        capture.heardAudio = false
        phone.model.captureMimicReferencePressed()
        app.deviceAudioChanged(isCapturing: true)
        #expect(app.path == [.deviceAudio])
        phone.model.finishMimicReferenceCapture()
        app.deviceAudioChanged(isCapturing: false)
        #expect(app.path == [.noDeviceAudio] && phone.model.errorMessage == nil)
        #expect(phone.model.workingClips.isEmpty)
        #expect(phone.model.clipStore.recover().isEmpty)
      }
    }

    @Test("Closing Apple's picker creates nothing")
    func pickerCancelled() async throws {
      try await withCapture { phone, app, capture in
        capture.delaysStart = true
        app.path = [.deviceAudioIntro]
        phone.model.captureMimicReferencePressed()
        phone.model.cancelMimicPreparation()
        app.sharingRequestEnded()
        #expect(app.path.isEmpty && phone.model.workingClips.isEmpty)
        let names = try? FileManager.default.contentsOfDirectory(
          atPath: phone.model.clipStore.root.path)
        #expect(names?.isEmpty != false)
      }
    }

    @Test("An import that is silent is refused, and one that is usable can be kept")
    func imports() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let file = phone.root.appendingPathComponent("Meeting.wav")
      try FakeAudio.writeTone(to: file, amplitude: 0, seconds: 3)
      phone.model.prepareMimicReference(from: file)
      try await ready(phone)
      #expect(phone.model.errorMessage != nil && phone.model.workingClips.isEmpty)
      #expect(phone.model.clipStore.recover().isEmpty)

      try FileManager.default.removeItem(at: file)
      try FakeAudio.writeTone(to: file, seconds: 3)
      phone.model.prepareMimicReference(from: file)
      try await ready(phone)
      #expect(phone.model.openClip?.source == .importedAudio)
      phone.model.leaveClip()
      #expect(phone.model.workingClips.count == 1)
      #expect(FileManager.default.fileExists(atPath: file.path))
    }

    @Test("The picked copy goes as soon as its sound was read, and the original stays")
    func pickedCopy() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let copies = phone.root.appendingPathComponent("picked")
      func left() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: copies.path)) ?? []
      }
      let usable = phone.root.appendingPathComponent("Private meeting.wav")
      try FakeAudio.writeTone(to: usable, seconds: 3)
      let broken = phone.root.appendingPathComponent("Broken.wav")
      try Data("not audio".utf8).write(to: broken)

      func importing(_ file: URL, leaves: Bool = false) async throws {
        let done = phone.model.importClip(try await PickedClip.copy(file, in: copies))
        #expect(done != nil && left().count == 1)
        if leaves { phone.model.leaveClip() }
        await done?.value
        #expect(left().isEmpty)
        #expect(FileManager.default.fileExists(atPath: file.path))
      }

      try await importing(usable)
      try await ready(phone)
      #expect(phone.model.openClip?.sourceName == "Private meeting")
      phone.model.deleteClip(try #require(phone.model.openClip).id)
      try await importing(broken)
      #expect(phone.model.errorMessage != nil && phone.model.workingClips.isEmpty)
      phone.model.clearError()

      // Leaving while it is read reports nothing and keeps nothing.
      try await importing(usable, leaves: true)
      #expect(phone.model.errorMessage == nil && phone.model.workingClips.isEmpty)
      #expect(phone.model.clipStore.recover().isEmpty)

      // Refused before reading, never used, or not copied at all.
      phone.model.libraryLoadFailed = true
      phone.model.importClip(try await PickedClip.copy(usable, in: copies))
      #expect(left().isEmpty)
      _ = try await PickedClip.copy(usable, in: copies)
      #expect(left().isEmpty)
      let missing = phone.root.appendingPathComponent("Missing.wav")
      await #expect(throws: (any Error).self) {
        _ = try await PickedClip.copy(missing, in: copies)
      }
      #expect(left().isEmpty)
      #expect(FileManager.default.fileExists(atPath: usable.path))
    }

    @Test("At launch only usable clips are offered")
    func recovery() throws {
      let root = FileManager.default.temporaryDirectory.appendingPathComponent("clips-\(UUID())")
      defer { try? FileManager.default.removeItem(at: root) }
      let store = WorkingClips(storageRoot: root)
      let now = Date()
      let kept = try write(store, keptUntil: now.addingTimeInterval(60))
      let crashed = try write(store, isReady: false, lastUsed: now.addingTimeInterval(-3600))
      try FakeAudio.writeUnclosedTone(to: store.audioURL(crashed.id), seconds: 3)
      let gone = [
        try write(store, keptUntil: now.addingTimeInterval(-1)),
        try write(store, lastUsed: now.addingTimeInterval(-day - 1)),
        try write(store, source: .importedVideo, isReady: false),
        try write(store, isReady: false, amplitude: 0),
      ]
      let missing = try write(store)
      try FileManager.default.removeItem(at: store.audioURL(missing.id))

      let clips = store.recover(now: now)
      #expect(Set(clips.map(\.id)) == [kept.id, crashed.id])
      let recovered = try #require(clips.first { $0.id == crashed.id })
      #expect(recovered.isReady)
      #expect(abs(recovered.expires.timeIntervalSince(now) - (day - 3600)) < 1)
      #expect(store.recover(now: now).first { $0.id == crashed.id }?.expires == recovered.expires)
      for clip in gone + [missing] { #expect(store.read(clip.id) == nil) }
    }

    @Test("A clip that can't be read right now isn't offered or deleted until its time is up")
    func unreadable() throws {
      let root = FileManager.default.temporaryDirectory.appendingPathComponent("clips-\(UUID())")
      defer { try? FileManager.default.removeItem(at: root) }
      let store = WorkingClips(storageRoot: root)
      for isReady in [true, false] {
        let clip = try write(store, isReady: isReady)
        let audio = store.audioURL(clip.id)
        let bytes = try Data(contentsOf: audio)
        try Data(repeating: 7, count: bytes.count).write(to: audio)
        #expect(store.recover().isEmpty)
        #expect(FileManager.default.fileExists(atPath: audio.path))
        try bytes.write(to: audio)
        #expect(store.recover().map(\.id) == [clip.id])
        try Data(repeating: 7, count: bytes.count).write(to: audio)
        #expect(store.recover(now: Date().addingTimeInterval(day + 1)).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: audio.path))
      }
    }
  }

  @Suite("iPhone sample practice", .serialized)
  @MainActor
  struct SamplePracticeTests {
    private func open(_ root: URL) throws -> AppModel {
      AppModel(dependencies: try .live(storageRoot: root))
    }

    private func withRoot(_ action: @MainActor (URL) async throws -> Void) async throws {
      let root = FileManager.default.temporaryDirectory.appendingPathComponent("sample-\(UUID())")
      defer { try? FileManager.default.removeItem(at: root) }
      try await action(root)
    }

    @Test("A new library gets one sample. Deleting it is final")
    func onlyOnce() async throws {
      try await withRoot { root in
        let model = try open(root)
        #expect(model.isNewLibrary)
        await model.addSample()
        await model.addSample()
        #expect(model.sessions.count == 1 && !model.isNewLibrary)
        let sample = try #require(model.sessions.first)
        #expect(sample.isSample && sample.takes.isEmpty && sample.start == .direct)
        let reference = try #require(sample.mimicReference?.take)
        #expect(abs(reference.result.metrics.duration - 1.985) < 0.02)
        #expect(reference.transcription?.words.count == 6)
        let credits = try #require(
          Bundle.main.url(forResource: "SampleCredits", withExtension: "txt"))
        #expect(try String(contentsOf: credits, encoding: .utf8).contains("Carnegie Mellon"))

        #expect(try open(root).sessions.count == 1)
        model.deleteSession(sample.id)
        let relaunched = try open(root)
        #expect(relaunched.sessions.isEmpty && !relaunched.isNewLibrary)
      }
    }

    @Test(
      "A library that was used, or can't be read, never gets the sample",
      arguments: [
        "session-library.json", "session-library.v2-backup.json", "Sessions/\(UUID())/take.wav",
        "Drafts/\(UUID())/draft.json", "WorkingClips/\(UUID())/source.wav",
      ])
    func used(_ path: String) async throws {
      try await withRoot { root in
        _ = try open(root)
        let model = try open(root)
        #expect(model.isNewLibrary)
        let file = root.appendingPathComponent(path)
        try FileManager.default.createDirectory(
          at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{".utf8).write(to: file)
        #expect(!model.isNewLibrary)
      }
    }

    @Test("An unreadable index is left alone")
    func unreadable() async throws {
      try await withRoot { root in
        _ = try open(root)
        let index = root.appendingPathComponent("session-library.json")
        let bytes = Data("{".utf8)
        try bytes.write(to: index)
        let model = try open(root)
        #expect(model.libraryLoadFailed && !model.isNewLibrary)
        await model.addSample()
        #expect(try Data(contentsOf: index) == bytes && model.sessions.isEmpty)
      }
    }

    @Test("A practice saved while the sample is prepared is kept")
    func firstRecording() async throws {
      try await withRoot { root in
        let model = try open(root)
        let seeding = Task { await model.addSample() }
        await Task.yield()
        #expect(model.canRecordTake)
        model.sessions.insert(
          CoachingSession(name: "Mine", mode: .general, prompt: "", keepsRecordings: true), at: 0)
        #expect(model.persist())
        await seeding.value
        #expect(model.sessions.first?.name == "Mine" && model.sessions.count == 2)
        #expect(try Set(model.store.load().map(\.name)) == ["Mine", SamplePractice.text])
      }
    }

    @Test("When the sample can't be saved nothing is left, and the next launch tries again")
    func failure() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let before = phone.model.sessions.map(\.id)
      phone.store.fails = true
      await phone.model.addSample()
      #expect(phone.model.sessions.map(\.id) == before)
      #expect(phone.model.errorMessage == nil)
      let folders = try FileManager.default.contentsOfDirectory(
        atPath: phone.root.appendingPathComponent("Sessions").path)
      #expect(folders.count == before.count)
    }
  }
#endif
