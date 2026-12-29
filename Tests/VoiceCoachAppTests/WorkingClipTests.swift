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

    private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    private func saved(_ id: UUID, in phone: PhoneFixture) throws -> CoachingSession {
      let practice = try #require(phone.model.sessions.first { $0.id == id })
      let reference = try #require(practice.mimicReference?.take)
      #expect(exists(reference.audioURL))
      #expect(exists(phone.store.analysisURL(sessionID: id, takeID: reference.id)))
      return practice
    }

    private func folders(_ root: URL) -> Set<String> {
      let names = try? FileManager.default.contentsOfDirectory(
        atPath: root.appendingPathComponent("Sessions").path)
      return Set(names ?? [])
    }

    @Test("A saved practice is all that is left of its clip, and other clips and audio stay")
    func saveFinishesTheClip() async throws {
      try await withCapture { phone, app, _ in
        let other = try await openCapture(phone, app)
        app.path = []
        let clip = try await openCapture(phone, app)
        #expect(app.path == [.clip])
        let id = try await createPractice(phone, app)
        #expect(app.path == [.practice] && phone.model.openClip == nil)
        #expect(phone.model.workingClips.map(\.id) == [other.id])
        #expect(!exists(phone.model.clipStore.audioURL(clip.id)))
        #expect(phone.model.clipStore.read(clip.id) == nil)
        #expect(exists(phone.model.clipStore.audioURL(other.id)))
        _ = try saved(id, in: phone)
        _ = try saved(phone.sessionID, in: phone)

        // Neither Back nor deleting the practice brings the clip back.
        app.path = []
        app.deletePractice(id)
        #expect(phone.model.workingClips.map(\.id) == [other.id])
        #expect(phone.model.sessions.map(\.id) == [phone.sessionID])
        let relaunched = try PhoneFixture(root: phone.root)
        #expect(relaunched.model.workingClips.map(\.id) == [other.id])
      }
    }

    @Test("A failed save keeps the clip and the page, and trying again works")
    func failedSave() async throws {
      try await withCapture { phone, app, _ in
        let clip = try await openCapture(phone, app)
        let draft = try #require(phone.model.mimicDraft)
        let before = folders(phone.root)
        phone.store.fails = true
        await phone.model.createPracticeSessions(
          draftID: draft.id,
          selections: [PracticeClipSelection(phraseID: nil, start: 0.2, end: 1.6)])?.value
        #expect(phone.model.openClip?.id == clip.id && phone.model.mimicDraft?.id == draft.id)
        #expect(phone.model.errorMessage != nil && app.path == [.clip])
        #expect(phone.model.sessions.count == 1 && folders(phone.root) == before)

        phone.store.fails = false
        let id = try await createPractice(phone, app)
        _ = try saved(id, in: phone)
        #expect(phone.model.workingClips.isEmpty)
      }
    }

    @Test("Ending the app around the save leaves the practice or the clip, never both or neither")
    func endedWhileSaving() async throws {
      try await withCapture { phone, app, _ in
        let clip = try await openCapture(phone, app)
        let before = folders(phone.root)
        var copies: [Bool: URL] = [:]
        phone.store.onSave = { isCommitted in
          let copy = phone.root.appendingPathExtension(isCommitted ? "after" : "before")
          try? FileManager.default.copyItem(at: phone.root, to: copy)
          copies[isCommitted] = copy
        }
        defer { for copy in copies.values { try? FileManager.default.removeItem(at: copy) } }
        let id = try await createPractice(phone, app)
        phone.store.onSave = nil

        // The analysis can be written before the index is, so that is left behind too.
        let uncommitted = try #require(copies[false])
        let excerpt = uncommitted.appendingPathComponent("Sessions/\(id.uuidString)")
        #expect(exists(excerpt.appendingPathComponent("reference.wav")))
        let pending = try #require(
          WorkingClips(storageRoot: uncommitted).read(clip.id)?.pending?.first)
        #expect(pending.id == id)
        try Data("{}".utf8).write(
          to: excerpt.appendingPathComponent(
            "take-\(pending.referenceID.uuidString).analysis.json"))
        let retry = try PhoneFixture(root: uncommitted)
        #expect(retry.model.sessions.map(\.id) == [phone.sessionID])
        #expect(retry.model.workingClips.map(\.id) == [clip.id])
        #expect(retry.model.workingClips.first?.pending == nil)
        #expect(folders(uncommitted) == before)
        let retryApp = AppState(model: retry.model, access: retry.access)
        retry.model.resumeClip(try #require(retry.model.workingClips.first))
        retryApp.follow(retry.model.destination)
        try await ready(retry)
        _ = try saved(try await createPractice(retry, retryApp), in: retry)
        #expect(retry.model.workingClips.isEmpty)

        let committed = try #require(copies[true])
        #expect(WorkingClips(storageRoot: committed).read(clip.id)?.pending?.map(\.id) == [id])
        let relaunched = try PhoneFixture(root: committed)
        _ = try saved(id, in: relaunched)
        #expect(relaunched.model.workingClips.isEmpty)
        #expect(!exists(relaunched.model.clipStore.audioURL(clip.id)))
      }
    }

    @Test("A saved clip that can't be deleted is never offered again, and goes at the next try")
    func delayedCleanup() async throws {
      try await withCapture { phone, app, _ in
        let clip = try await openCapture(phone, app)
        let audio = phone.model.clipStore.audioURL(clip.id)
        func lock(_ isLocked: Bool) throws {
          try FileManager.default.setAttributes([.immutable: isLocked], ofItemAtPath: audio.path)
        }
        try lock(true)
        defer { try? lock(false) }
        let id = try await createPractice(phone, app)
        #expect(phone.model.errorMessage == nil && exists(audio))
        #expect(phone.model.workingClips.isEmpty)
        app.deletePractice(id)
        let relaunched = try PhoneFixture(root: phone.root)
        #expect(relaunched.model.workingClips.isEmpty && exists(audio))

        try lock(false)
        relaunched.model.clearExpiredClips()
        #expect(!exists(audio))
      }
    }

    @Test("A saved clip that can't even be marked is known by its practice at the next launch")
    func unmarkedCleanup() async throws {
      try await withCapture { phone, app, _ in
        let clip = try await openCapture(phone, app)
        let folder = phone.model.clipStore.audioURL(clip.id).deletingLastPathComponent()
        func lock(_ isLocked: Bool) throws {
          for name in ["clip.json", "source.wav"] {
            try FileManager.default.setAttributes(
              [.immutable: isLocked], ofItemAtPath: folder.appendingPathComponent(name).path)
          }
        }
        phone.store.onSave = { if $0 { try? lock(true) } }
        defer { try? lock(false) }
        let id = try await createPractice(phone, app)
        #expect(phone.model.clipStore.read(clip.id)?.isFinished == nil)
        for _ in 0..<2 {
          let relaunched = try PhoneFixture(root: phone.root)
          #expect(relaunched.model.workingClips.isEmpty && exists(folder))
          _ = try saved(id, in: relaunched)
        }
        try lock(false)
        #expect(try PhoneFixture(root: phone.root).model.workingClips.isEmpty)
        #expect(!exists(folder))
      }
    }

    @Test("Only the excerpt of a cut-off save is cleared, never a folder with anything else in it")
    func foreignFiles() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let store = phone.model.clipStore
      for other in ["take-\(UUID().uuidString).wav", "take-\(UUID().uuidString).analysis.json"] {
        var clip = try write(store)
        let practice = PendingPractice(id: UUID(), referenceID: UUID())
        clip.pending = [practice]
        try store.write(clip)
        let reference = try phone.store.referenceURL(sessionID: practice.id)
        let analysis = phone.store.analysisURL(
          sessionID: practice.id, takeID: practice.referenceID)
        let foreign = reference.deletingLastPathComponent().appendingPathComponent(other)
        for file in [reference, analysis, foreign] { try Data("kept".utf8).write(to: file) }

        #expect(try PhoneFixture(root: phone.root).model.workingClips.map(\.id) == [clip.id])
        for file in [reference, analysis, foreign] { #expect(exists(file)) }

        try FileManager.default.removeItem(at: foreign)
        #expect(try PhoneFixture(root: phone.root).model.workingClips.map(\.id) == [clip.id])
        #expect(!exists(reference.deletingLastPathComponent()))
        #expect(store.read(clip.id)?.pending == nil)
        store.remove(clip.id)
      }
    }

    @Test("An excerpt folder that can't be read is left alone, and a missing one is nothing to do")
    func unreadableExcerpt() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let store = phone.model.clipStore
      var clip = try write(store)
      let practice = PendingPractice(id: UUID(), referenceID: UUID())
      clip.pending = [practice]
      try store.write(clip)
      let reference = try phone.store.referenceURL(sessionID: practice.id)
      let folder = reference.deletingLastPathComponent()
      func allow(_ permissions: Int) throws {
        try FileManager.default.setAttributes(
          [.posixPermissions: permissions], ofItemAtPath: folder.path)
      }
      // Empty, so only the failed look inside stands between it and being deleted.
      try allow(0o000)
      defer { try? allow(0o755) }
      #expect(try PhoneFixture(root: phone.root).model.workingClips.map(\.id) == [clip.id])
      #expect(exists(folder) && store.read(clip.id)?.pending == [practice])

      try allow(0o755)
      try FileManager.default.removeItem(at: folder)
      #expect(try PhoneFixture(root: phone.root).model.workingClips.map(\.id) == [clip.id])
      #expect(store.read(clip.id)?.pending == nil)
    }

    @Test("Clips an earlier version kept after saving go, and unsaved ones from it stay")
    func earlierVersion() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let store = phone.model.clipStore
      var done = try write(store)
      done.practiceIDs = [phone.sessionID]
      try store.write(done)
      let unsaved = try write(store)
      // Its practice was deleted, so this may be the only copy.
      var deleted = try write(store)
      deleted.practiceIDs = [UUID()]
      try store.write(deleted)
      for id in [done.id, unsaved.id, deleted.id] {
        let record = store.audioURL(id).deletingLastPathComponent()
          .appendingPathComponent("clip.json")
        #expect(!String(decoding: try Data(contentsOf: record), as: UTF8.self).contains("pending"))
      }
      let relaunched = try PhoneFixture(root: phone.root)
      #expect(Set(relaunched.model.workingClips.map(\.id)) == [unsaved.id, deleted.id])
      #expect(!exists(store.audioURL(done.id)) && exists(store.audioURL(unsaved.id)))
      _ = try saved(phone.sessionID, in: relaunched)
    }

    @Test("A library that can't be read, or not all of it, deletes no clip and no excerpt")
    func unreadableLibrary() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let store = phone.model.clipStore
      let reference = try #require(phone.session.mimicReference?.take)
      var earlier = try write(store)
      earlier.practiceIDs = [phone.sessionID]
      var pending = try write(store)
      pending.pending = [PendingPractice(id: phone.sessionID, referenceID: reference.id)]
      var finished = try write(store)
      finished.pending = pending.pending
      finished.isFinished = true
      let clips = [earlier, pending, finished]
      for clip in clips { try store.write(clip) }
      let analysis = phone.store.analysisURL(sessionID: phone.sessionID, takeID: reference.id)
      let index = phone.root.appendingPathComponent("session-library.json")

      for file in [index, analysis] {
        let bytes = try Data(contentsOf: file)
        try Data("broken".utf8).write(to: file)
        let model = AppModel(dependencies: try .live(storageRoot: phone.root))
        #expect(model.libraryLoadFailed == (file == index))
        let offered = file == index ? [] : [earlier.id, pending.id]
        #expect(Set(model.workingClips.map(\.id)) == Set(offered))
        model.clearExpiredClips()
        for clip in clips { #expect(exists(store.audioURL(clip.id))) }
        #expect(exists(reference.audioURL))
        try bytes.write(to: file)
      }
      #expect(try PhoneFixture(root: phone.root).model.workingClips.isEmpty)
      for clip in clips { #expect(!exists(store.audioURL(clip.id))) }
      _ = try saved(phone.sessionID, in: phone)
    }

    @Test(
      "A clip stays until its own time while its practice has no usable reference",
      arguments: [nil, Data(), Data("not audio".utf8)], [true, false])
    func damagedReference(contents: Data?, isEarlier: Bool) throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let store = phone.model.clipStore
      let reference = try #require(phone.session.mimicReference?.take)
      let until = Date().addingTimeInterval(3600)
      var clip = try write(store, keptUntil: until)
      if isEarlier {
        clip.practiceIDs = [phone.sessionID]
      } else {
        clip.pending = [PendingPractice(id: phone.sessionID, referenceID: reference.id)]
      }
      try store.write(clip)
      let sound = try Data(contentsOf: reference.audioURL)
      try FileManager.default.removeItem(at: reference.audioURL)
      try contents?.write(to: reference.audioURL)

      let damaged = try PhoneFixture(root: phone.root)
      #expect(damaged.model.workingClips.map(\.id) == [clip.id])
      #expect(damaged.model.workingClips.first?.keptUntil == until)
      damaged.model.clearExpiredClips(now: until.addingTimeInterval(-1))
      #expect(exists(store.audioURL(clip.id)))
      #expect(exists(phone.store.analysisURL(sessionID: phone.sessionID, takeID: reference.id)))

      try sound.write(to: reference.audioURL)
      #expect(try PhoneFixture(root: phone.root).model.workingClips.isEmpty)
      #expect(!exists(store.audioURL(clip.id)))
      _ = try saved(phone.sessionID, in: phone)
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

    @Test("A clip can be cut before its phrases are found, and they are only added to it")
    func latePhrases() async throws {
      try await withSlowSpeech { phone, app, speech in
        let clip = try await openCapture(phone, app)
        let draft = try #require(phone.model.mimicDraft)
        try await speech.waitForRequests(1)
        #expect(phone.model.mimicIsFindingPhrases && phone.model.suggestedPracticeClips.isEmpty)
        speech.answer(0)
        try await until { phone.model.mimicDraft?.transcription != nil }
        #expect(phone.model.mimicDraft?.id == draft.id && !phone.model.mimicIsFindingPhrases)
        #expect(!phone.model.suggestedPracticeClips.isEmpty)
        #expect(phone.model.clipStore.read(clip.id)?.transcription != nil)
      }
    }

    @Test("Saving doesn't wait for phrases, and a late answer brings nothing back")
    func savedBeforePhrases() async throws {
      try await withSlowSpeech { phone, app, speech in
        let clip = try await openCapture(phone, app)
        try await speech.waitForRequests(1)
        let id = try await createPractice(phone, app)
        _ = try saved(id, in: phone)
        let next = try await openCapture(phone, app)
        try await speech.waitForRequests(2)
        speech.answer(0)
        try await settle()
        #expect(phone.model.mimicDraft?.transcription == nil && phone.model.mimicIsFindingPhrases)
        #expect(phone.model.workingClips.map(\.id) == [next.id])
        #expect(phone.model.clipStore.read(clip.id) == nil)
      }
    }

    @Test("A failed save looks for phrases again, and the answer it gave up on doesn't count")
    func phrasesAfterFailedSave() async throws {
      try await withSlowSpeech { phone, app, speech in
        _ = try await openCapture(phone, app)
        let draft = try #require(phone.model.mimicDraft)
        try await speech.waitForRequests(1)
        phone.store.fails = true
        await phone.model.createPracticeSessions(
          draftID: draft.id,
          selections: [PracticeClipSelection(phraseID: nil, start: 0.2, end: 1.6)])?.value
        #expect(!phone.model.mimicIsPreparing && phone.model.mimicDraft?.id == draft.id)
        try await speech.waitForRequests(2)
        speech.answer(0)
        try await settle()
        #expect(phone.model.mimicDraft?.transcription == nil)
        speech.answer(1)
        try await until { phone.model.mimicDraft?.transcription != nil }
        phone.store.fails = false
        _ = try saved(try await createPractice(phone, app), in: phone)
      }
    }

    @Test("Leaving drops the search. Cancelling never deletes a clip that could be used")
    func phrasesAfterLeaving() async throws {
      try await withSlowSpeech { phone, app, speech in
        let clip = try await openCapture(phone, app)
        try await speech.waitForRequests(1)
        app.path = []
        #expect(!phone.model.mimicIsFindingPhrases && phone.model.mimicDraft == nil)
        speech.answer(0)
        try await settle()
        #expect(phone.model.workingClips.first?.transcription == nil)

        phone.model.resumeClip(try #require(phone.model.workingClips.first))
        try await ready(phone)
        #expect(phone.model.mimicDraft != nil)
        phone.model.cancelMimicPreparation()
        #expect(phone.model.mimicDraft == nil)
        #expect(exists(phone.model.clipStore.audioURL(clip.id)))
        #expect(phone.model.workingClips.map(\.id) == [clip.id])
      }
    }

    @Test("A clip without recognized words can still be cut by ear")
    func noWords() async throws {
      let phone = try PhoneFixture(
        capture: TestSystemAudioCapture(),
        transcribe: {
          guard $0.lastPathComponent == "reference.wav" else {
            throw TranscriptionError.noSpeechRecognized
          }
          return SamplePractice.transcription
        })
      defer { phone.cleanUp() }
      let app = AppState(model: phone.model, access: phone.access)
      _ = try await openCapture(phone, app)
      try await until { !phone.model.mimicIsFindingPhrases }
      #expect(phone.model.mimicDraft != nil && phone.model.suggestedPracticeClips.isEmpty)
      #expect(phone.model.errorMessage == nil)
      _ = try saved(try await createPractice(phone, app), in: phone)
    }

    @Test(
      "A recording used as a reference keeps its words with the clip, and a part without words gets a dated name"
    )
    func recordingAsReference() async throws {
      let phone = try PhoneFixture(transcribe: { _ in
        throw TranscriptionError.launchFailed("Offline")
      })
      defer { phone.cleanUp() }
      let audio = phone.root.appendingPathComponent("mine.wav")
      try FakeAudio.writeTone(to: audio, seconds: 3)
      let words = SamplePractice.transcription
      let take = PracticeSession(
        audioURL: audio, source: .recorded, result: try AudioAnalyzer().analyze(url: audio),
        transcription: words)
      let app = AppState(model: phone.model, access: phone.access)
      phone.model.useAsMimicReference(take)
      try await until { phone.model.mimicDraft != nil }
      app.follow(phone.model.destination)
      let clip = try #require(phone.model.openClip)
      let found = phone.model.suggestedPracticeClips
      #expect(!found.isEmpty && phone.model.clipStore.read(clip.id)?.transcription == words)

      phone.model.keepOpenClip()
      app.path = []
      let relaunched = try PhoneFixture(
        root: phone.root, transcribe: { _ in throw TranscriptionError.launchFailed("Offline") })
      relaunched.model.resumeClip(try #require(relaunched.model.workingClips.first))
      let reopened = AppState(model: relaunched.model, access: relaunched.access)
      reopened.follow(relaunched.model.destination)
      try await ready(relaunched)
      #expect(relaunched.model.suggestedPracticeClips == found)

      let id = try await createPractice(relaunched, reopened)
      let practice = try saved(id, in: relaunched)
      #expect(
        practice.name.hasPrefix("Practice · ")
          && practice.mimicReference?.take.takeSource == .recorded)
    }

    private func withSlowSpeech(
      _ action: @MainActor (PhoneFixture, AppState, SlowSpeech) async throws -> Void
    ) async throws {
      let speech = SlowSpeech()
      let phone = try PhoneFixture(
        capture: TestSystemAudioCapture(), transcribe: { await speech.transcribe($0) })
      defer {
        speech.answerAll()
        phone.cleanUp()
      }
      try await action(phone, AppState(model: phone.model, access: phone.access), speech)
    }

    private func until(_ isDone: () -> Bool) async throws {
      for _ in 0..<1000 where !isDone() { try await Task.sleep(for: .milliseconds(5)) }
      #expect(isDone())
    }

    /// Long enough for an answer that must not count to have done its harm.
    private func settle() async throws { try await Task.sleep(for: .milliseconds(100)) }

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

  /// Recognizes a saved phrase at once and a full clip only when told to, even after it was
  /// cancelled.
  @MainActor
  private final class SlowSpeech {
    private var requests: [CheckedContinuation<Void, Never>?] = []

    func transcribe(_ url: URL) async -> TranscriptionResult {
      if url.lastPathComponent != "reference.wav" {
        await withCheckedContinuation { requests.append($0) }
      }
      return SamplePractice.transcription
    }

    func waitForRequests(_ count: Int) async throws {
      for _ in 0..<1000 where requests.count < count {
        try await Task.sleep(for: .milliseconds(5))
      }
      try #require(requests.count == count)
    }

    func answer(_ index: Int) {
      requests[index]?.resume()
      requests[index] = nil
    }

    func answerAll() { requests.indices.forEach(answer) }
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
