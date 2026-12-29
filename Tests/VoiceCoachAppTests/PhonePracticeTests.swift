#if os(iOS)
  import AVFoundation
  import Foundation
  import Observation
  import SwiftUI
  import Testing
  import UIKit
  import VoiceCoachCore
  import VoiceCoachSession

  @testable import Ichido

  @Suite("iPhone sound player")
  @MainActor
  struct SoundPlayerTests {
    private let output = FakeAudio()
    private let reference = SoundClip(
      id: UUID(), url: URL(fileURLWithPath: "/reference.wav"), name: "Reference", duration: 2,
      isReference: true)
    private let take = SoundClip(
      id: UUID(), url: URL(fileURLWithPath: "/take.wav"), name: "Recording 1", duration: 2.5)

    @Test("A full clip replaces a word preview and survives pausing and scrubbing")
    func fullPlayback() {
      let player = SoundPlayer(output: output)
      player.preview([.part(0.1...0.3, in: reference)], label: "selected-word")
      #expect(!player.isPlaying(reference))
      player.toggle(reference)
      #expect(player.isPlaying(reference) && player.time == 0 && player.current?.range == nil)
      output.currentTime = 1.1
      player.tick()
      #expect(player.progressText(reference) == "0:01.1 / 0:02.0")
      #expect(player.progressText(take) == nil)
      player.toggle(reference)
      player.seek(reference, to: 1.4)
      #expect(!player.isPlaying && player.time == 1.4)
      player.toggle(reference)
      #expect(output.startTimes.last == 1.4)
      output.finishPlayback()
      #expect(player.current == nil && !player.isPlaying)
    }

    @Test("The two versions of a word play once in order, and Stop silences the rest")
    func pair() {
      let player = SoundPlayer(output: output)
      let items = [SoundItem.part(0.5...0.8, in: reference), .part(0.6...0.9, in: take)]
      player.preview(items, label: "pair")
      #expect(player.next?.clip == take)
      output.finishPlayback()
      #expect(player.isPlaying && player.current?.clip == take)
      output.finishPlayback()
      #expect(output.played == [reference.url, take.url])
      #expect(player.current == nil)

      player.preview(items, label: "pair")
      player.stop()
      output.finishPlayback()
      #expect(output.played.count == 3)
      #expect(!player.isPlaying)
    }

    @Test("Seeking inside the active clip keeps playing. Another row stops it and waits silently")
    func seeking() {
      let player = SoundPlayer(output: output)
      player.toggle(reference)
      player.seek(reference, to: 1)
      #expect(player.isPlaying)

      player.seek(take, to: 1.5)
      #expect(!player.isPlaying)
      #expect(player.time(in: take) == 1.5)
      #expect(output.played == [reference.url])

      player.toggle(take)
      #expect(output.startTimes.last == 1.5)
      player.toggle(reference)
      #expect(output.startTimes.last == 0)
    }

    @Test("The end label and the audio restart use the same boundary")
    func rightEdge() {
      let player = SoundPlayer(output: output)
      player.seek(take, to: take.duration)
      #expect(take.isAtEnd(player.time))
      player.resume()
      #expect(output.startTimes.last == 0)
      player.pause()
      player.seek(take, to: take.duration - 0.1)
      #expect(!take.isAtEnd(player.time))
      player.resume()
      #expect(output.startTimes.last == take.duration - 0.1)
    }

    @Test("A failed preview identifies the unavailable source and drops the queue")
    func missingPreview() {
      let player = SoundPlayer(output: output)
      output.failPlayback = true
      player.play([SoundItem(clip: reference), SoundItem(clip: take)], label: "both")
      #expect(player.playbackError?.contains("Reference") == true)
      #expect(player.items.isEmpty)
      #expect(!player.isPlaying)
      #expect(output.played.isEmpty)
    }

    @Test("The reference speed applies only to its own full preview")
    func speed() {
      let player = SoundPlayer(output: output)
      player.referenceRate = 0.75
      player.toggle(reference)
      #expect(output.playbackRate == 0.75)
      player.toggle(take)
      #expect(output.playbackRate == 1)
      player.preview([SoundItem(clip: reference), SoundItem(clip: take)], label: "pair")
      #expect(output.playbackRate == 1)
      player.preview([.part(0.5...0.8, in: reference)], label: "word")
      #expect(output.playbackRate == 1)
    }

    @Test("A word plays over the full clip, which waits at its own place")
    func previewKeepsPlace() {
      let player = SoundPlayer(output: output)
      let pair = [SoundItem.part(0.5...0.8, in: reference), .part(0.6...0.9, in: take)]
      player.toggle(take)
      output.currentTime = 1.2
      player.tick()
      player.preview(pair, label: "pair")
      #expect(player.isPreviewing && player.openClip == take && player.position(in: take) == 1.2)
      output.finishPlayback()
      output.currentTime = 0.7
      player.tick()
      #expect(player.current?.clip == take && player.position(in: take) == 1.2)
      // The two voices are kept apart, and the first starts at once.
      #expect(output.silences == [0, SoundPlayer.gap])
      output.finishPlayback()
      #expect(!player.isPlaying && player.isActive(take) && player.time == 1.2)
      player.toggle(take)
      #expect(output.startTimes.last == 1.2)

      // The same button stops it, and the second voice never follows.
      player.preview(pair, label: "pair")
      player.preview(pair, label: "pair")
      let count = output.played.count
      output.finishPlayback()
      #expect(!player.isPlaying && player.position(in: take) == 1.2)
      #expect(output.played.count == count)

      output.failPlayback = true
      player.preview(pair, label: "pair")
      #expect(!player.isPlaying && player.position(in: take) == 1.2)
    }

    @Test("Switching past the end of a shorter clip rests there until Replay")
    func switchPastEnd() {
      let player = SoundPlayer(output: output)
      player.restsAtEnd = true
      for target in [reference.duration, reference.duration + 0.5] {
        player.toggle(take)
        output.currentTime = 2.4
        player.tick()
        let count = output.played.count
        player.switchTo(reference, at: target)
        #expect(!player.isPlaying && output.played.count == count)
        #expect(player.position(in: reference) == reference.duration)
        player.toggle(reference)
        #expect(player.isPlaying && output.startTimes.last == 0)
      }
      // In the middle it goes on, and a paused clip stays paused.
      player.switchTo(take, at: 1.2)
      #expect(player.isPlaying(take) && output.startTimes.last == 1.2)
      player.pause()
      player.switchTo(reference, at: 0.6)
      #expect(!player.isPlaying && player.position(in: reference) == 0.6)
    }

    @Test("A clip that ended stays open to replay where its screen asks for that")
    func restsAtEnd() {
      let player = SoundPlayer(output: output)
      player.restsAtEnd = true
      player.toggle(take)
      output.finishPlayback()
      #expect(!player.isPlaying && player.position(in: take) == take.duration)
      player.toggle(take)
      #expect(player.isPlaying && output.startTimes.last == 0)
      player.preview([.part(0.5...0.8, in: take)], label: "word")
      output.finishPlayback()
      #expect(player.position(in: take) == 0)
    }

    @Test("A word stops at its own end, not at the end of the file")
    func excerpt() {
      let player = SoundPlayer(output: output)
      player.preview([.part(0.5...0.8, in: reference)], label: "word")
      #expect(output.startTimes == [0.35] && output.endTimes == [player.current?.end])
      output.finishPlayback()
      #expect(!player.isPlaying)
    }

    @Test("A selection pauses, resumes and is searched without leaving its range")
    func selection() {
      let player = SoundPlayer(output: output)
      let part = SoundItem(clip: take, range: 0.5...1.5)
      player.toggle(part: part, label: "selection")
      #expect(output.startTimes == [0.5] && player.isPlaying)
      output.currentTime = 0.9
      player.toggle(part: part, label: "selection")
      #expect(!player.isPlaying && player.time == 0.9 && player.label == "selection")
      player.toggle(part: part, label: "selection")
      #expect(output.startTimes.last == 0.9)

      player.seek(to: 0.1)
      #expect(player.isPlaying && player.time == 0.5 && output.currentTime == 0.5)
      player.seek(to: 2.4)
      #expect(player.time < 1.5 && player.current == part)
      #expect(output.endTimes.allSatisfy { $0 == 1.5 })
      output.finishPlayback()
      #expect(player.current == nil && player.label == nil)

      // Paused at its end, it starts again. Another range never resumes the old one.
      player.toggle(part: part, label: "selection")
      player.pause()
      player.seek(to: 2.4)
      #expect(!player.isPlaying && player.current == part)
      player.toggle(part: part, label: "selection")
      #expect(output.startTimes.last == 0.5)
      player.toggle(part: SoundItem(clip: take, range: 0.7...2), label: "selection")
      #expect(output.startTimes.last == 0.7 && player.current?.end == 2)
      player.toggle(take)
      #expect(player.current?.range == nil && player.label == nil)
      #expect(output.startTimes.last == 0)
    }

    @Test(
      "Dragging a playing selection past its end and back keeps it, and nothing plays meanwhile")
    func heldPlayhead() {
      let player = SoundPlayer(output: output)
      let part = SoundItem(clip: take, range: 0.5...1.5)
      func drag(to times: [Double]) {
        for time in times {
          player.hold()
          player.seek(to: time)
          player.tick()
        }
        player.letGo()
      }
      player.toggle(part: part, label: "selection")
      let started = output.startTimes.count
      player.hold()
      player.seek(to: 9)
      #expect(player.current == part && output.startTimes.count == started)
      player.seek(to: 1)
      player.letGo()
      #expect(player.isPlaying && player.current == part && output.startTimes.last == 1)

      drag(to: [1.2, 9])
      #expect(player.current == nil && !player.isPlaying)
      #expect(output.startTimes.count == started + 1)
      // At rest or paused, a drag stays silent.
      drag(to: [1])
      player.toggle(part: part, label: "selection")
      player.pause()
      drag(to: [1.1])
      #expect(!player.isPlaying && player.time == 1.1)
      #expect(output.startTimes.count == started + 2)
    }

    @Test("Where the playhead was left never changes what a play button plays")
    func selectionScope() {
      let player = SoundPlayer(output: output)
      let selection = SoundItem(clip: take, range: 0.5...1.5)
      func playSelection() { player.toggle(part: selection, label: "selection") }

      // Put outside the selection at rest, which is silent.
      player.seek(take, to: 1.8)
      #expect(!player.isPlaying && output.startTimes.isEmpty && player.time == 1.8)
      playSelection()
      #expect(player.current == selection && output.startTimes == [0.5] && output.endTimes == [1.5])

      // Paused, a touch outside stays inside, and it goes on from there.
      player.pause()
      player.seek(to: 0.1)
      #expect(!player.isPlaying && player.time == 0.5 && player.current == selection)
      playSelection()
      #expect(output.startTimes == [0.5, 0.5] && output.endTimes == [1.5, 1.5])

      // Only its own button plays the clip, and the selection starts over after it.
      player.toggle(take)
      #expect(player.isPlaying(take) && output.startTimes.last == 0 && output.endTimes.count == 2)
      player.seek(to: 1.9)
      #expect(player.time == 1.9)
      playSelection()
      #expect(player.current == selection && output.startTimes.last == 0.5)
      #expect(output.endTimes == [1.5, 1.5, 1.5])
    }

    @Test("A handle moves slower away from the waveform, and never by moving only up or down")
    func handleSpeed() {
      var drag = HandleDrag(touch: CGPoint(x: 100, y: 50), value: 30)
      func move(_ x: CGFloat, _ y: CGFloat) -> Double {
        drag.move(to: CGPoint(x: x, y: y), secondsPerPoint: 0.3)
        return drag.value
      }
      #expect(abs(move(110, 60) - 33) < 1e-9)
      for y in [100, 150, 400, -200, 50] as [CGFloat] { #expect(abs(move(110, y) - 33) < 1e-9) }
      _ = move(110, 250)
      #expect(abs(move(120, 250) - 33.3) < 1e-9)
      // Back at the waveform the edge stays, and full speed applies only from here.
      #expect(abs(move(120, 50) - 33.3) < 1e-9)
      #expect(abs(move(110, 50) - 30.3) < 1e-9)
    }

    @Test("A drag the system takes away leaves the sound paused where it was")
    func cancelledDrag() {
      let player = SoundPlayer(output: output)
      player.toggle(part: SoundItem(clip: take, range: 0.5...1.5), label: "selection")
      var ends: [CGFloat] = []
      let drag = SidewaysPan(
        onChanged: {
          player.hold()
          player.seek(to: $0)
        },
        onEnded: { ends.append($0) }, onCancelled: { player.pause() })
      for lost in [UIGestureRecognizer.State.cancelled, .failed] {
        player.resume()
        let started = output.startTimes.count
        drag.report(.began, at: 0.8)
        drag.report(.changed, at: 1.2)
        drag.report(lost, at: 1.3)
        player.letGo()
        #expect(!player.isPlaying && player.time == 1.2 && player.label == "selection")
        #expect(output.startTimes.count == started && ends.isEmpty)
      }
      // Charts have no sound to hold, so there a lost drag still ends.
      SidewaysPan(onChanged: { _ in }, onEnded: { ends.append($0) }).report(.cancelled, at: 2)
      #expect(ends == [2])
    }

    @Test("A part ends at its last sample while the app is too busy to stop it")
    func exactEnd() throws {
      let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).wav")
      defer { try? FileManager.default.removeItem(at: url) }
      let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
      func buffer(_ frames: AVAudioFrameCount) throws -> AVAudioPCMBuffer {
        try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
      }
      // Positive only inside the part, so one neighbouring sample would show.
      let range = 12_000..<60_001
      let source = try buffer(96_000)
      source.frameLength = 96_000
      for index in 0..<96_000 {
        source.floatChannelData![0][index] = range.contains(index) ? 0.5 : -0.5
      }
      do {
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: source)
      }

      let engine = AVAudioEngine()
      try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4_096)
      let part = try PartPlayer(
        url: url, from: Double(range.lowerBound) / 48_000, to: Double(range.upperBound) / 48_000,
        engine: engine)
      try part.play()
      // Nothing returns to the main thread in between, like a stalled screen.
      var heard: [Float] = []
      let output = try buffer(4_096)
      while heard.count < 90_000 {
        #expect(try engine.renderOffline(4_096, to: output) == .success)
        heard += UnsafeBufferPointer(
          start: output.floatChannelData![0], count: Int(output.frameLength))
      }
      #expect(heard.count { $0 > 0 } == range.count)
      #expect(!heard.contains { $0 < 0 })
      #expect(heard.dropFirst(range.count).allSatisfy { $0 == 0 })
      part.stop()
    }

    @Test(
      "A part whose output is gone stops for good and doesn't count as finished",
      arguments: [.AVAudioEngineConfigurationChange, AVAudioSession.routeChangeNotification])
    func lostOutput(_ name: Notification.Name) async throws {
      let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).wav")
      defer { try? FileManager.default.removeItem(at: url) }
      try FakeAudio.writeTone(to: url, seconds: 2)
      let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
      let engine = AVAudioEngine()
      try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 1_024)
      let part = try PartPlayer(url: url, from: 0.2, to: 1.8, engine: engine)
      var events: [String] = []
      part.onFinished = { events.append("finished") }
      part.onOutputLost = { events.append("lost") }
      func post(_ reason: AVAudioSession.RouteChangeReason) {
        NotificationCenter.default.post(
          name: name, object: engine,
          userInfo: [AVAudioSessionRouteChangeReasonKey: reason.rawValue])
      }
      try part.play()
      if name == AVAudioSession.routeChangeNotification {
        post(.newDeviceAvailable)
        #expect(engine.isRunning)
        post(.oldDeviceUnavailable)
        // Already silent, before the main thread gets to it.
        #expect(!engine.isRunning)
      } else {
        post(.unknown)
      }
      for _ in 0..<200 where part.isPlaying { try await Task.sleep(for: .milliseconds(5)) }
      try await Task.sleep(for: .milliseconds(50))
      #expect(!part.isPlaying && !engine.isRunning && events == ["lost"])
    }

    @Test("Losing the output ends a pair of words. The second one doesn't start")
    func lostOutputInPair() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.player.preview(
        [.part(0.5...0.8, in: reference), .part(0.6...0.9, in: take)], label: "pair")
      phone.audio.onSystemStop?()
      #expect(phone.player.current == nil && phone.player.label == nil && !phone.player.isPlaying)
      phone.audio.finishPlayback()
      #expect(phone.audio.played == [reference.url])
    }
  }

  @Suite("iPhone recording", .serialized)
  @MainActor
  struct TakeRecorderTests {
    @Test("Allowing the microphone for the first time doesn't start it")
    func firstPermission() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.permission = .undetermined
      phone.recorder.record(phone.request)
      try await phone.settle()
      #expect(phone.recorder.phase == .ready)
      #expect(phone.audio.recordings.isEmpty)
      #expect(!phone.recorder.microphoneIsDenied)
      #expect(phone.recorder.wasJustAllowed)

      phone.recorder.record(phone.request)
      try await phone.until { $0.phase == .recording }
      #expect(!phone.recorder.wasJustAllowed)
    }

    @Test("Record never plays anything first")
    func direct() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      try await phone.recordTake()
      #expect(phone.audio.played.isEmpty)
      #expect(phone.session.takes.count == 1)
      #expect(phone.model.selectedTakeID == phone.session.takes.first?.id)
      #expect(phone.leftoverDrafts.isEmpty)
    }

    @Test("Cancel before the microphone opens can't be undone by a late callback")
    func cancel() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.recorder.record(phone.request)
      #expect(phone.recorder.phase == .starting)
      phone.recorder.cancel()
      try await phone.settle()
      #expect(phone.recorder.phase == .ready)
      #expect(phone.leftoverDrafts.isEmpty)
      #expect(phone.session.takes.isEmpty)
    }

    @Test("A recording stops at 90 seconds and is a complete one")
    func limit() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.recorder.record(phone.request)
      try await phone.until { $0.phase == .recording }
      phone.recorder.tick(elapsed: 90)
      try await phone.until { $0.phase == .ready }
      let take = try #require(phone.session.takes.first)
      #expect(!phone.session.isPartial(take.id))
    }

    @Test("Stop always closes the microphone, and a recording too short to save says so")
    func tooShort() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.recorder.record(phone.request)
      try await phone.until { $0.phase == .recording }
      phone.recorder.tick(elapsed: 0.2)
      phone.recorder.stop()
      try await phone.until { $0.phase == .ready }
      #expect(!phone.model.isRecording)
      #expect(phone.recorder.message?.hasPrefix("That was too short to save.") == true)
      #expect(phone.session.takes.isEmpty && phone.leftoverDrafts.isEmpty)
    }

    @Test("An interruption keeps a partial take and leaves the selected take alone")
    func interruption() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      try await phone.recordTake()
      let first = phone.model.selectedTakeID
      phone.recorder.record(phone.request)
      try await phone.until { $0.phase == .recording }
      phone.recorder.tick(elapsed: 1)
      phone.audio.onSystemStop?()
      try await phone.until { $0.phase == .ready }

      let session = phone.session
      #expect(session.takes.count == 2)
      #expect(session.isPartial(try #require(session.takes.last).id))
      #expect(phone.model.selectedTakeID == first)
    }

    @Test("A failed save survives a relaunch and saves one take, however often it is retried")
    func draftRecovery() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.store.fails = true
      try await phone.recordTake()
      let draft = try #require(phone.recorder.drafts.first)
      #expect(phone.recorder.failedDraftID == draft.id)
      #expect(phone.recorder.canRecover(draft))
      #expect(phone.session.takes.isEmpty)

      let relaunched = try PhoneFixture(root: phone.root)
      #expect(relaunched.recorder.drafts == [draft])
      relaunched.store.fails = true
      await relaunched.recorder.retry(draft)
      #expect(relaunched.recorder.drafts == [draft])
      relaunched.store.fails = false
      await relaunched.recorder.retry(draft)
      await relaunched.recorder.retry(draft)
      #expect(relaunched.session.takes.map(\.id) == [draft.id])
      #expect(relaunched.leftoverDrafts.isEmpty)
      #expect(try PhoneFixture(root: phone.root).recorder.drafts.isEmpty)
    }

    @Test("Unreadable metadata and damaged audio survive scans and recover once readable")
    func recoveryPreservesFiles() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let drafts = TakeDrafts(storageRoot: phone.model.storageLocation)
      let draft = TakeDraft(
        id: UUID(), sessionID: phone.sessionID, createdAt: Date(), style: .listenAndRepeat)
      try drafts.write(draft)
      let wav = drafts.audioURL(draft.id)
      try FakeAudio.writeTone(to: wav)
      let bytes = try Data(contentsOf: wav)
      let record = wav.deletingLastPathComponent().appendingPathComponent("draft.json")
      try Data("{".utf8).write(to: record)
      for _ in 0..<2 {
        phone.recorder.recoverDrafts()
        #expect(phone.recorder.needsRecoveryRetry)
        #expect(phone.recorder.drafts.isEmpty)
        #expect(try Data(contentsOf: wav) == bytes)
      }
      try drafts.write(draft)
      let broken = Data("RIFF followed by an invalid header".utf8)
      try broken.write(to: wav)
      phone.recorder.recoverDrafts()
      #expect(phone.recorder.needsRecoveryRetry)
      #expect(try Data(contentsOf: wav) == broken)
      try bytes.write(to: wav)
      phone.recorder.recoverDrafts()
      phone.recorder.recoverDrafts()
      #expect(!phone.recorder.needsRecoveryRetry)
      #expect(phone.recorder.drafts == [draft])
    }

    @Test("Only the exact editor revision that created a written take can clear the line")
    func lineOwnership() throws {
      let suite = UUID().uuidString
      let defaults = try #require(UserDefaults(suiteName: suite))
      defer { defaults.removePersistentDomain(forName: suite) }
      var draft = TakeDraft(
        id: UUID(), sessionID: UUID(), createdAt: Date(), newPractice: .line("Old"),
        lineRevision: "first", style: .listenAndRepeat)
      defaults.set("New", forKey: LineDraft.key)
      defaults.set("second", forKey: LineDraft.revisionKey)
      LineDraft.clearIfSaved(draft, defaults: defaults)
      #expect(defaults.string(forKey: LineDraft.key) == "New")
      defaults.set("Old", forKey: LineDraft.key)
      LineDraft.clearIfSaved(draft, defaults: defaults)
      #expect(defaults.string(forKey: LineDraft.key) == "Old")
      draft.lineRevision = nil
      LineDraft.clearIfSaved(draft, defaults: defaults)
      #expect(defaults.string(forKey: LineDraft.key) == "Old")
      draft.lineRevision = "second"
      LineDraft.clearIfSaved(draft, defaults: defaults)
      #expect(defaults.object(forKey: LineDraft.key) == nil)
      #expect(defaults.object(forKey: LineDraft.revisionKey) == nil)
    }

    @Test("A recording cut off by a crash is recovered as a partial take")
    func crash() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.recorder.record(phone.request)
      try await phone.until { $0.phase == .recording }
      // The app is gone before the file is closed, so the file still says it is empty.
      let audio = try #require(phone.audio.recordings.first)
      try FakeAudio.writeUnclosedTone(to: audio)
      #expect(try AVAudioFile(forReading: audio).length == 0)

      let relaunched = try PhoneFixture(root: phone.root)
      let draft = try #require(relaunched.recorder.drafts.first)
      #expect(draft.isPartial)
      await relaunched.recorder.retry(draft)
      let take = try #require(relaunched.session.takes.first)
      #expect(relaunched.session.isPartial(take.id))
      #expect(take.result.metrics.duration > 0.9)
    }

    @Test("A recorder that stops by itself and forgets its time doesn't lose the take")
    func recorderStops() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.recorder.record(phone.request)
      try await phone.until { $0.phase == .recording }
      phone.recorder.tick(elapsed: 40)
      phone.recorder.tick(elapsed: 0)
      phone.audio.onSystemStop?()
      try await phone.until { $0.phase == .ready }
      #expect(phone.session.takes.count == 1)
    }

    @Test("Stop on a full iPhone still counts as a complete take after a relaunch")
    func fullDisk() throws {
      let root = FileManager.default.temporaryDirectory.appendingPathComponent("full-\(UUID())")
      defer { try? FileManager.default.removeItem(at: root) }
      let drafts = TakeDrafts(storageRoot: root)
      var draft = TakeDraft(id: UUID(), sessionID: UUID(), createdAt: Date(), style: .speakAlong)
      try drafts.write(draft)
      try FakeAudio.writeTone(to: drafts.audioURL(draft.id))
      #expect(drafts.recoverAll().drafts.first?.isPartial == true)
      // Nothing new can be written into the folder, but the marker can still go.
      let record = drafts.audioURL(draft.id).deletingLastPathComponent()
        .appendingPathComponent("draft.json")
      let old = try Data(contentsOf: record)
      draft.isPartial = false
      try drafts.write(draft)
      try old.write(to: record)
      #expect(drafts.recoverAll().drafts.first?.isPartial == false)
    }

    @Test("After Retry saving, the take plays from the library and not from the removed draft")
    func clipAfterRetry() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let app = AppState(model: phone.model, access: phone.access)
      app.open(phone.sessionID)
      phone.store.fails = true
      app.recordTake()
      try await phone.finishRecording(app.recorder)
      let draft = try #require(app.draft)
      await app.loadUnsaved()
      #expect(app.clip(draft.id)?.name == "Unsaved")
      phone.store.fails = false
      await app.recorder.retry(draft)
      let clip = try #require(app.clip(draft.id))
      #expect(clip.name == "Recording 1")
      #expect(FileManager.default.fileExists(atPath: clip.url.path))
    }

    @Test("Leaving a practice always closes the microphone and keeps the take")
    func leaving() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let app = AppState(model: phone.model, access: phone.access)
      app.open(phone.sessionID)
      app.recordTake()
      try await phone.until(app.recorder) { $0.phase == .recording }
      app.recorder.tick(elapsed: 1)
      app.path = []
      #expect(!phone.model.isRecording)
      try await phone.until(app.recorder) { $0.phase == .ready }
      let take = try #require(phone.session.takes.first)
      #expect(phone.session.isPartial(take.id))
    }

    @Test("A failed retry never deletes a practice the library couldn't read")
    func unreadablePractice() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.store.fails = true
      try await phone.recordTake()
      let draft = try #require(phone.recorder.drafts.first)
      let reference = try #require(phone.session.mimicReference?.take.audioURL)
      phone.model.sessions = []
      await phone.recorder.retry(draft)
      #expect(FileManager.default.fileExists(atPath: reference.path))
      phone.recorder.discard(draft)
      #expect(FileManager.default.fileExists(atPath: reference.path))
      let files = try FileManager.default.contentsOfDirectory(
        atPath: reference.deletingLastPathComponent().path)
      #expect(!files.contains { $0.contains(draft.id.uuidString) })
    }

    @Test("Recording works when the reference file is missing")
    func missingReference() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let url = try #require(phone.session.mimicReference?.take.audioURL)
      try FileManager.default.removeItem(at: url)
      try await phone.recordTake()
      #expect(phone.session.takes.count == 1)
    }

    @Test("Silence and unrecognized speech save nothing and say so")
    func rejected() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.audio.amplitude = 0
      try await phone.recordTake()
      #expect(
        phone.recorder.message == "No recording saved. Check your microphone and try again.")
      #expect(phone.session.takes.isEmpty)
      #expect(phone.leftoverDrafts.isEmpty)
      let files = try FileManager.default.contentsOfDirectory(
        atPath: phone.model.store.takeDirectory(sessionID: phone.sessionID).path)
      #expect(!files.contains { $0.hasPrefix("take-") && $0.hasSuffix(".wav") })
    }

    @Test("The first take of a written line creates its practice")
    func newLine() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let id = UUID()
      phone.recorder.record(TakeRequest(sessionID: id, newPractice: .line("A table for two.")))
      try await phone.until { $0.phase == .recording }
      phone.recorder.discard()
      #expect(!phone.model.sessions.contains { $0.id == id })

      phone.recorder.record(TakeRequest(sessionID: id, newPractice: .line("A table for two.")))
      try await phone.finishRecording()
      let session = try #require(phone.model.sessions.first { $0.id == id })
      #expect(session.prompt == "A table for two.")
      #expect(session.takes.count == 1)
      #expect(phone.model.selectedSessionID == id)
    }
  }

  @Suite("iPhone screens")
  @MainActor
  struct PhoneScreenTests {
    @Test(
      "Two dock buttons share the width, give the first more, or stack before any words are cut")
    func dockWidths() {
      #expect(DockPair.widths(120, 100, in: 312) == [150, 150])
      #expect(DockPair.widths(180, 100, in: 312) == [180, 120])
      #expect(DockPair.widths(100, 180, in: 312) == [120, 180])
      #expect(DockPair.widths(180, 120, in: 312) == [180, 120])
      #expect(DockPair.widths(181, 120, in: 312) == nil)
    }

    @Test("A view that reads the practice through AppState hears about every model change")
    func modelChanges() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7])
      let take = phone.session.takes[0]
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let changed = Flag()
      withObservationTracking {
        _ = app.insight(for: take)
      } onChange: {
        changed.isSet = true
      }
      phone.model.setHidesWords(true, for: phone.sessionID)
      #expect(changed.isSet)
      #expect(app.session?.hidesWords == true)
    }

    @Test("The words belong to the voice, and one place leads to the same place in the other")
    func voices() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7])
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let id = phone.session.takes[0].id
      app.path.append(.details(id))
      let listening = try #require(app.listening)
      let recording = try #require(listening.clip(.recording))
      let reference = try #require(listening.clip(.reference))
      listening.open()
      #expect(listening.voice == .recording && listening.take?.id == id)

      listening.togglePlayback()
      let word = try #require(listening.data?.words[3])
      app.player.seek(recording, to: word.take.lowerBound + 0.05)
      listening.follow()
      #expect(listening.token == word.token(in: .recording))
      listening.listen(to: .reference)
      #expect(app.player.isPlaying(reference) && listening.take?.id != id)
      #expect(word.reference.contains(app.player.time))
      #expect(listening.token == word.token(in: .reference))

      // Words play in this voice and leave the full clip paused where it was.
      let place = app.player.time
      listening.hear(1)
      #expect(app.player.current?.clip == reference && listening.token == 1)
      #expect(app.player.position(in: reference) == place)
      phone.audio.finishPlayback()
      #expect(!app.player.isPlaying && app.player.position(in: reference) == place)
      #expect(listening.token == 1 && listening.offersMenu(for: 1))
      listening.togglePlayback()
      #expect(app.player.isPlaying(reference) && !listening.offersMenu(for: 1))
      #expect(phone.audio.startTimes.last == place && listening.token != 1)

      // While a pair plays, Play only stops it, and the second voice never starts.
      listening.compare(word)
      #expect(app.player.items.map(\.clip) == [reference, recording])
      #expect(listening.heardVoice == .reference && listening.voice == .reference)
      let count = phone.audio.played.count
      listening.togglePlayback()
      phone.audio.finishPlayback()
      #expect(!app.player.isPlaying && phone.audio.played.count == count)

      // Paused, the other voice waits too.
      listening.listen(to: .recording)
      #expect(!app.player.isPlaying && app.player.position(in: recording) != nil)
      listening.stop()
      #expect(app.player.openClip == nil)
    }

    @Test("Voices whose words don't line up keep their own places and wait for Play")
    func separateVoices() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [0])
      phone.retranscribe(takeAt: 0, text: nil)
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      app.path.append(.details(phone.session.takes[0].id))
      let listening = try #require(app.listening)
      let recording = try #require(listening.clip(.recording))
      let reference = try #require(listening.clip(.reference))
      #expect(listening.data == nil)
      listening.togglePlayback()
      phone.audio.currentTime = 1.3
      app.player.tick()
      listening.listen(to: .reference)
      #expect(!app.player.isPlaying && app.player.position(in: reference) == nil)
      listening.seek(to: 0.4)
      listening.listen(to: .recording)
      #expect(!app.player.isPlaying && app.player.position(in: recording) == 1.3)
      listening.listen(to: .reference)
      #expect(app.player.position(in: reference) == 0.4)

      // The recording's own chart never moves the reference.
      listening.seekRecording(to: 0.9)
      #expect(listening.voice == .recording && app.player.position(in: recording) == 0.9)
    }

    @Test("Hidden words never play alone, and missing audio is never compared")
    func hiddenAndMissing() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [0, 0])
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let take = phone.session.takes[0]
      app.path.append(.details(take.id))
      let listening = try #require(app.listening)
      #expect(listening.data != nil && app.canUseAsReference(take))
      phone.model.setHidesWords(true, for: phone.sessionID)
      listening.hear(0)
      #expect(!app.player.isPlaying && listening.data == nil && !app.canUseAsReference(take))
      phone.model.setHidesWords(false, for: phone.sessionID)

      try FileManager.default.removeItem(at: take.audioURL)
      #expect(listening.data == nil && !app.canUseAsReference(take))
      listening.togglePlayback()
      listening.hear(0)
      #expect(phone.audio.played.isEmpty)
      listening.listen(to: .reference)
      listening.togglePlayback()
      #expect(phone.audio.played.count == 1)
    }

    @Test("Measurements and the player stay with the recording they were opened for")
    func olderRecording() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [0, -7, 0, 0, -2])
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let second = phone.session.takes[1]
      let clip = SoundClip(take: second, in: phone.session)
      app.path.append(.details(second.id))
      app.player.toggle(clip)
      app.path.append(.measurements(second.id))
      #expect(app.player.isPlaying(clip) && app.listening?.id == second.id)
      let data = try #require(app.comparisonData(for: second.id))
      #expect(data.words.last?.takeEmphasis == -7)
      for word in data.words {
        let time = (word.reference.lowerBound + word.reference.upperBound) / 2
        let other = data.time(time, from: .reference)
        #expect(data.word(at: other, in: .recording)?.id == word.id)
      }
      app.path.removeLast()
      #expect(app.path == [.practice, .details(second.id)] && app.player.isPlaying(clip))

      // A single word never follows to another screen, but the full clip keeps its place.
      app.player.seek(clip, to: 0.4)
      app.player.preview([.part(0.5...0.8, in: clip)], label: "word")
      app.path.append(.measurements(second.id))
      #expect(!app.player.isPlaying && app.player.position(in: clip) == 0.4)
    }

    @Test("A clip started in Practice goes on in its own details and back, playing or paused")
    func soundFollowsItsRow() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [0, 0, 0])
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let clips = phone.session.takes.map { SoundClip(take: $0, in: phone.session) }
      let reference = SoundClip(reference: try #require(phone.session.mimicReference))

      app.player.toggle(clips[1])
      app.path.append(.details(clips[1].id))
      #expect(app.player.isPlaying(clips[1]))
      app.path.append(.measurements(clips[1].id))
      app.path = [.practice]
      #expect(app.player.isPlaying(clips[1]))

      app.player.seek(clips[1], to: 0.7)
      app.player.pause()
      app.path.append(.details(clips[1].id))
      #expect(!app.player.isPlaying && app.player.time(in: clips[1]) == 0.7)
      app.path.removeLast()
      #expect(!app.player.isPlaying && app.player.time(in: clips[1]) == 0.7)

      // Another recording's details don't show it.
      app.player.toggle(clips[1])
      app.path.append(.details(clips[2].id))
      #expect(!app.player.isPlaying && app.player.current == nil)

      // The reference is shown beside every recording.
      app.player.toggle(reference)
      app.path.removeLast()
      app.path.append(.details(clips[0].id))
      #expect(app.player.isPlaying(reference))
      #expect(app.listening?.voice == .reference)
      app.path.append(.measurements(clips[0].id))
      #expect(app.player.isPlaying(reference))

      app.player.seek(reference, to: 0.4)
      app.player.preview(
        [.part(0.5...0.8, in: reference), .part(0.5...0.8, in: clips[0])], label: "pair")
      app.path = [.practice]
      let count = phone.audio.played.count
      phone.audio.finishPlayback()
      #expect(!app.player.isPlaying && phone.audio.played.count == count)
      #expect(app.player.openClip == reference && app.player.position(in: reference) == 0.4)
      app.player.toggle(clips[0])
      app.path = []
      #expect(app.player.current == nil)
    }

    @Test("Another recording's details stop the sound, and leaving the practice closes it")
    func navigation() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [0, 0])
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let takes = phone.session.takes
      app.path.append(.details(takes[0].id))
      app.player.toggle(SoundClip(take: takes[0], in: phone.session))
      app.path = [.practice, .details(takes[1].id)]
      #expect(!app.player.isPlaying)
      app.path = []
      #expect(app.practiceID == nil && phone.model.selectedTakeID == nil)
    }

    @Test("Words can't be compared while they are hidden or after an early stop")
    func noComparison() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7, 0])
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let takes = phone.session.takes
      phone.model.update(phone.sessionID) {
        $0.state = $0.state ?? PracticeState()
        $0.state?.partialTakeIDs = [takes[1].id]
      }
      #expect(app.comparisonData(for: takes[0].id) != nil)
      #expect(app.comparisonData(for: takes[1].id) == nil)
      app.setHidesWords(true)
      #expect(app.comparisonData(for: takes[0].id) == nil)
      app.setHidesWords(false)
      #expect(app.comparisonData(for: takes[0].id) != nil)
    }

    @Test("Compare says why a recording can't be compared, for that recording only")
    func compareProblems() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7])
      phone.addTakes(fridayDB: [0], snrDB: 3)
      phone.addTakes(fridayDB: [0, 0, 0])
      phone.retranscribe(takeAt: 2, text: nil)
      phone.model.update(phone.sessionID) {
        $0.state = $0.state ?? PracticeState()
        $0.state?.partialTakeIDs = [$0.takes[3].id]
      }
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let takes = phone.session.takes
      func problems() -> [CompareProblem?] { takes.map { app.compareProblem(for: $0.id) } }
      #expect(
        problems() == [
          nil, .noisy("Recording 2"), .noTimedWords("Recording 3"), .stoppedEarly, nil,
        ])
      // The button and the screen it opens always agree.
      for take in takes {
        #expect(
          (app.compareProblem(for: take.id) == nil) == (app.comparisonData(for: take.id) != nil))
      }
      app.setHidesWords(true)
      #expect(
        problems() == [.hiddenWords, .hiddenWords, .hiddenWords, .stoppedEarly, .hiddenWords])
      #expect(app.compareProblem(for: UUID()) == nil)
    }

    @Test("A comparison problem names the clip at fault and never repeats its words")
    func compareProblemClip() {
      let url = URL(fileURLWithPath: "/dev/null")
      let clear = PhoneFixture.take(url: url, fridayDB: 0)
      let noisy = PhoneFixture.take(url: url, fridayDB: 0, snrDB: 3)
      func problem(
        _ status: MimicAlignmentStatus, reference: PracticeSession, take: PracticeSession
      ) -> CompareProblem? {
        CompareProblem(status, reference: reference, take: take, name: "Recording 1")
      }
      #expect(problem(.ok, reference: clear, take: clear) == nil)
      #expect(problem(.poorSnr, reference: noisy, take: clear) == .noisy("the reference"))
      #expect(problem(.poorSnr, reference: clear, take: noisy) == .noisy("Recording 1"))
      #expect(problem(.clipping, reference: clear, take: clear) == .distorted("Recording 1"))
      #expect(problem(.lowCoverage, reference: clear, take: clear) == .fewMatches("Recording 1"))
      for status in [MimicAlignmentStatus.lowCoverage, .clipping, .poorSnr, .tooManyWords] {
        #expect(problem(status, reference: clear, take: clear)?.message.contains("Friday") == false)
      }
    }

    @Test("Only advice that was on screen becomes the aim of the next recording")
    func aim() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7])
      let first = phone.session.takes[0]
      let app = AppState(model: phone.model, access: phone.access)
      app.open(phone.sessionID)
      app.recordTake()
      try await phone.finishRecording(app.recorder)
      #expect(phone.session.takes.last?.savedTarget == nil)
      app.sawSuggestion(for: first.id)
      app.recordTake()
      try await phone.finishRecording(app.recorder)
      #expect(phone.session.takes.last?.savedTarget?.previousTakeID == first.id)
      app.recordTake()
      try await phone.finishRecording(app.recorder)
      #expect(phone.session.takes.last?.savedTarget == nil)
    }

    @Test("Record in Library makes one practice. Discarding it leaves nothing and returns there")
    func recordNew() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let app = AppState(model: phone.model, access: phone.access)
      app.recordNew()
      #expect(app.path == [.practice])
      try await phone.until(app.recorder) { $0.phase == .recording }
      app.discardRecording()
      #expect(app.path.isEmpty && phone.model.sessions.count == 1)
      #expect(phone.leftoverDrafts.isEmpty)

      app.recordNew()
      try await phone.finishRecording(app.recorder)
      app.takeSaved()
      let practice = try #require(app.session)
      #expect(practice.hasDefaultName && practice.takeCount == 1)
      #expect(app.path == [.practice])
      app.recordTake()
      try await phone.until(app.recorder) { $0.phase == .recording }
      app.discardRecording()
      #expect(app.path == [.practice] && app.session?.takeCount == 1)
    }

    @Test("The first Allow leaves the microphone off until Record is tapped again")
    func recordAfterAllow() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.permission = .undetermined
      let app = AppState(model: phone.model, access: phone.access)
      app.recordNew()
      try await phone.settle()
      app.recorder.refreshAccess()
      app.clearExpiredClips()
      #expect(app.recorder.phase == .ready && app.recorder.wasJustAllowed)
      #expect(phone.audio.recordings.isEmpty)
      app.recordTake()
      try await phone.until(app.recorder) { $0.phase == .recording }
    }

    @Test("Deleting a recording leaves its screens and keeps the reference and the others")
    func deleteOne() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [0, 0, 0])
      let second = phone.session.takes[1]
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      app.path += [.details(second.id), .measurements(second.id)]
      app.deleteTake(second.id)
      #expect(app.path == [.practice])
      #expect(phone.session.takes.map { phone.session.number(of: $0.id) } == [1, 3])
      let reference = try #require(phone.session.mimicReference?.take.audioURL)
      #expect(FileManager.default.fileExists(atPath: reference.path))
      #expect(!FileManager.default.fileExists(atPath: second.audioURL.path))
      app.deletePractice(phone.sessionID)
      #expect(app.path.isEmpty && phone.model.sessions.isEmpty)
      #expect(!FileManager.default.fileExists(atPath: reference.path))
    }

    @Test("Only the rest of a double tap that began on the last screen is ignored")
    func doubleTap() {
      // Shown at 10.1, between the two taps of a double tap.
      TapSequence.began(count: 1, at: 10)
      TapSequence.began(count: 2, at: 10.2)
      #expect(TapSequence.repeats(from: 10.1, now: 10.25))
      // The same button was already there for the first tap.
      #expect(!TapSequence.repeats(from: 9, now: 10.25))
      // A first tap counts, however soon it comes.
      TapSequence.began(count: 1, at: 11)
      #expect(!TapSequence.repeats(from: 10.9, now: 11.05))
      // VoiceOver acts without a touch, long after the last one.
      TapSequence.began(count: 2, at: 11.2)
      #expect(!TapSequence.repeats(from: 11.1, now: 15))
    }

    @Test(
      "A line needs 1 to 30 words", arguments: [(0, false), (1, true), (30, true), (31, false)])
    func line(words: Int, isReady: Bool) {
      let draft = LineDraft(" " + Array(repeating: "word", count: words).joined(separator: " "))
      #expect(draft.isReady == isReady)
      #expect(draft.message == (words > 30 ? "Remove 1 word to continue" : "\(words) of 30 words"))
    }
  }

  @Suite("iPhone charts")
  @MainActor
  struct ComparisonDataTests {
    @Test("Words keep their place in the reference, and pauses need both neighbours")
    func words() throws {
      let url = URL(fileURLWithPath: "/a.wav")
      let reference = PhoneFixture.take(url: url, fridayDB: 0)
      let take = PhoneFixture.take(url: url, fridayDB: -7, skipping: 2)
      let comparison = MimicComparison.compare(reference: reference, attempt: take)
      let data = try #require(
        ComparisonData(reference: reference, take: take, comparison: comparison))
      #expect(data.words.map(\.id) == [0, 1, 3, 4, 5])
      #expect(data.words.map { $0.pause != nil } == [true, false, true, true, false])
      #expect(data.words.last?.text == "Friday")
      #expect(data.words.last?.takeEmphasis == -7)
    }

    @Test("A wide glide stays whole")
    func glide() throws {
      let url = URL(fileURLWithPath: "/a.wav")
      let rise = (0..<30).map {
        TimePoint(time: 1.5 + Double($0) * 0.01, value: 150 * pow(2, Double($0) / 29))
      }
      let reference = PhoneFixture.take(url: url, fridayDB: 0, pitch: rise)
      let take = PhoneFixture.take(url: url, fridayDB: 0)
      let data = try #require(
        ComparisonData(
          reference: reference, take: take,
          comparison: MimicComparison.compare(reference: reference, attempt: take)))
      let values = data.referencePitch.joined().map(\.value)
      #expect(try #require(values.max()) - (try #require(values.min())) > 10)
    }
  }

  private final class Flag: @unchecked Sendable { var isSet = false }

  @Suite("iPhone practice rules", .serialized)
  @MainActor
  struct PhonePracticeTests {
    @Test("A retry from Take 3 is compared with Take 3, not the newest take")
    func retrySource() async throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      // Friday is 7 dB quieter in Take 3 and 1 dB quieter in Take 6.
      phone.addTakes(fridayDB: [0, 0, -7, 0, 0])
      let third = phone.session.takes[2]
      phone.model.selectedTakeID = third.id
      guard case .suggestion(let suggestion) = InsightPicker.insight(for: third, in: phone.session)
      else {
        Issue.record("Take 3 should have a suggestion")
        return
      }
      #expect(suggestion.title == "Emphasize “Friday” a little more.")
      #expect(
        suggestion.reason == "Next to your other words, it was quieter than in the reference.")

      phone.addTakes(fridayDB: [-1], target: suggestion.target)
      let sixth = try #require(phone.session.takes.last)
      guard case .result(let result) = InsightPicker.insight(for: sixth, in: phone.session) else {
        Issue.record("Take 6 should report the retry")
        return
      }
      #expect(result.sourceID == third.id)
      #expect(result.title == "More emphasis on “Friday”")
      #expect(result.detail == "In Recording 6, it was closer to the reference.")
    }

    @Test(
      "A retry is described by what really changed",
      arguments: [
        (-7.0, 7.0, "“Friday” changed, and went past the reference."),
        (-7, -5, "Similar emphasis on “Friday”"),
        (-7, -13, "“Friday” changed, but not toward the reference."),
        (-5.5, -1, "“Friday” is close to the reference."),
        (7, 1, "Less emphasis on “Friday”"),
      ])
    func retryWording(before: Double, after: Double, title: String) throws {
      #expect(try retry(before: before, after: after) == title)
    }

    @Test("Pitch follows the same rules as loudness")
    func pitch() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [0], semitones: -5)
      guard
        case .suggestion(let suggestion) = InsightPicker.insight(
          for: phone.session.takes[0], in: phone.session)
      else {
        Issue.record("Expected a suggestion")
        return
      }
      #expect(suggestion.title == "Raise your pitch a little on “Friday”.")
      phone.addTakes(fridayDB: [0], semitones: 0, target: suggestion.target)
      guard
        case .result(let result) = InsightPicker.insight(
          for: phone.session.takes[1], in: phone.session)
      else {
        Issue.record("Expected a result")
        return
      }
      #expect(result.title == "Higher pitch on “Friday”")
    }

    @Test("Noise in a retry is reported before any judgment about it")
    func noisyRetry() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7])
      let target = try #require(suggestedTarget(phone))
      phone.addTakes(fridayDB: [0], target: target, snrDB: 8)
      guard
        case .notice = InsightPicker.insight(for: phone.session.takes[1], in: phone.session)
      else {
        Issue.record("Expected the noise notice")
        return
      }
    }

    @Test("A target saved by the previous app version never turns “still close” into “closer”")
    func oldTarget() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-1])
      let source = phone.session.takes[0]
      let word = SamplePractice.transcription.words[5]
      let target = TargetFocus(
        referenceWordIndex: 5, word: word.word, kind: .loudness, gap: 1,
        referenceRange: word.start...word.end, takeRange: word.start...word.end, originalGap: 7,
        previousTakeID: source.id, consecutiveCloseTakes: 1)
      phone.addTakes(fridayDB: [-2], target: target)
      guard
        case .result(let result) = InsightPicker.insight(
          for: phone.session.takes[1], in: phone.session)
      else {
        Issue.record("Expected a result")
        return
      }
      #expect(result.title == "“Friday” is close to the reference.")
    }

    private func suggestedTarget(_ phone: PhoneFixture) -> TargetFocus? {
      guard
        case .suggestion(let suggestion) = InsightPicker.insight(
          for: phone.session.takes[0], in: phone.session)
      else { return nil }
      return suggestion.target
    }

    private func retry(before: Double, after: Double) throws -> String? {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [before])
      let target = try #require(suggestedTarget(phone))
      phone.addTakes(fridayDB: [after], target: target)
      guard
        case .result(let result) = InsightPicker.insight(
          for: phone.session.takes[1], in: phone.session)
      else { return nil }
      return result.title
    }

    @Test("Louder than the reference asks for less, never more")
    func direction() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [7])
      guard
        case .suggestion(let suggestion) = InsightPicker.insight(
          for: phone.session.takes[0], in: phone.session)
      else {
        Issue.record("Expected a suggestion")
        return
      }
      #expect(suggestion.title == "Say “Friday” a little more softly.")
    }

    @Test("Hidden words, a Speak Along recording and a partial one stay without word feedback")
    func suppressed() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7])
      let take = phone.session.takes[0]
      phone.model.update(phone.sessionID) { $0.mimicAttemptStyles = [take.id: .speakAlong] }
      #expect(InsightPicker.insight(for: take, in: phone.session) == nil)
      phone.model.update(phone.sessionID) { $0.mimicAttemptStyles = [:] }
      #expect(InsightPicker.insight(for: take, in: phone.session) != nil)
      phone.model.update(phone.sessionID) { $0.state?.partialTakeIDs = [take.id] }
      #expect(InsightPicker.insight(for: take, in: phone.session) == nil)
      phone.model.update(phone.sessionID) { $0.state?.partialTakeIDs = [] }
      phone.model.setHidesWords(true, for: phone.sessionID)
      #expect(InsightPicker.insight(for: take, in: phone.session) == nil)
      // A noisy recording says nothing about the words.
      phone.addTakes(fridayDB: [0], snrDB: 8)
      let noisy = try #require(phone.session.takes.last)
      guard case .notice = InsightPicker.insight(for: noisy, in: phone.session) else {
        Issue.record("Expected the noise notice")
        return
      }
    }

    @Test("A retry without a transcript leaves room to try transcription again")
    func retryWithoutTranscript() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7])
      let target = try #require(suggestedTarget(phone))
      phone.addTakes(fridayDB: [0], target: target)
      phone.retranscribe(takeAt: 1, text: nil)
      #expect(InsightPicker.insight(for: phone.session.takes[1], in: phone.session) == nil)
    }

    @Test("A skip ends when the transcript it was about changes")
    func skipAfterNewTranscript() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [-7])
      let app = AppState(model: phone.model)
      app.open(phone.sessionID)
      let take = phone.session.takes[0]
      app.skip(.suggestion, for: take)
      #expect(app.insight(for: take) == nil)
      #expect(app.undoable(for: take) == .suggestion)
      phone.retranscribe(takeAt: 0, text: "The review can move to Friday")
      let changed = phone.session.takes[0]
      #expect(app.undoable(for: changed) == nil)
      #expect(app.insight(for: changed) != nil)
    }

    @Test("Two practices with hidden words never share a name")
    func hiddenNames() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let old = phone.session.createdAt
      let others = (1...2).map {
        CoachingSession(
          name: "Line \($0)", createdAt: old.addingTimeInterval(Double($0)), mode: .general,
          prompt: "Line \($0)", keepsRecordings: true)
      }
      phone.model.sessions += others
      phone.model.setHidesWords(true, for: others[0].id)
      phone.model.sessions.removeAll { $0.id == phone.sessionID }
      phone.model.setHidesWords(true, for: others[1].id)
      let names = phone.model.sessions.map { phone.model.safeTitle(of: $0) }
      #expect(names.contains("Practice 2"))
      #expect(Set(names).count == 2)
      #expect(
        phone.model.libraryPractices(filter: .all, query: "Line", hidesWords: true).isEmpty)
    }

    @Test("Hidden words stay out of the title and search after a relaunch")
    func hiddenWords() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.model.setHidesWords(true, for: phone.sessionID)
      let model = try PhoneFixture(root: phone.root).model
      let session = try #require(model.sessions.first)
      #expect(model.safeTitle(of: session) == "Practice 1")
      #expect(model.libraryPractices(filter: .all, query: "Friday").isEmpty)
      #expect(model.libraryPractices(filter: .all, query: "Practice 1").count == 1)
    }

    @Test("The automatic language follows the iPhone even when another language is selected")
    func automaticLanguage() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      let model = phone.model
      model.transcriptionLocaleIdentifier = "fr_FR"
      model.systemTranscriptionStatus = .ready(localeIdentifier: "fr_FR")
      model.isCheckingSpeechLanguages = false
      let code = try #require(Locale.current.language.languageCode)
      let name = try #require(Locale.current.localizedString(forLanguageCode: code.identifier))
      #expect(model.spokenLanguageName("") == "iPhone language (\(name))")
      #expect(
        model.spokenLanguageName("fr_FR")
          == TranscriptionLanguagePreference.displayName(for: "fr_FR"))
      model.transcriptionLocaleIdentifier = ""
      model.isCheckingSpeechLanguages = true
      #expect(model.spokenLanguageName("") == "iPhone language (\(name))")
    }

    @Test("A download observed in the system inventory leaves language selection available")
    func observedDownload() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.model.systemTranscriptionStatus = .downloading(localeIdentifier: "fr_FR")
      phone.model.isCheckingSpeechLanguages = false
      #expect(phone.model.canChooseSpeechLanguage)
      phone.model.systemAssetInstallTask = Task {}
      #expect(!phone.model.canChooseSpeechLanguage)
      phone.model.systemAssetInstallTask = nil
      phone.model.isCheckingSpeechLanguages = true
      #expect(!phone.model.canChooseSpeechLanguage)
    }

    @Test("Take numbers survive deletion, and the newest complete take is selected")
    func deletion() throws {
      let phone = try PhoneFixture()
      defer { phone.cleanUp() }
      phone.addTakes(fridayDB: [0, 0, 0])
      let takes = phone.session.takes
      phone.model.selectedTakeID = takes[1].id
      phone.model.removeTake(takes[1].id, from: phone.sessionID)
      #expect(phone.session.number(of: takes[2].id) == 3)
      #expect(phone.model.selectedTakeID == takes[2].id)
      phone.model.removeTake(takes[2].id, from: phone.sessionID)
      #expect(phone.session.nextTakeNumber == 4)
      #expect(try PhoneFixture(root: phone.root).session.nextTakeNumber == 4)

      phone.store.fails = true
      phone.model.removeTake(takes[0].id, from: phone.sessionID)
      #expect(phone.session.takes.map(\.id) == [takes[0].id])
    }
  }

  @Suite("Automatic practice names", .serialized)
  @MainActor
  struct PracticeTitleTests {
    private let key = AutoTitlePreference.storageKey
    private let defaults = UserDefaults.standard

    // Hold the result until the test has changed the library. Even a cancelled request can reply.
    @MainActor
    private final class Suggestion {
      var status: SmartTitleGenerator.Status = .available
      var checks = 0
      var transcript: String?
      var reply: CheckedContinuation<String?, Never>?

      func suggest(_ text: String) async -> String? {
        transcript = text
        return await withCheckedContinuation { reply = $0 }
      }

      func finish(_ title: String?) {
        reply?.resume(returning: title)
        reply = nil
      }
    }

    private func withTitles(
      _ action: (PhoneFixture, UUID, Suggestion) async throws -> Void
    ) async throws {
      let previous = defaults.object(forKey: key)
      let hidden = defaults.object(forKey: LibraryWords.key)
      defer {
        defaults.set(previous, forKey: key)
        defaults.set(hidden, forKey: LibraryWords.key)
      }
      defaults.set(true, forKey: key)
      defaults.set(false, forKey: LibraryWords.key)
      let suggestion = Suggestion()
      let phone = try PhoneFixture(
        titleStatus: {
          suggestion.checks += 1
          return suggestion.status
        },
        suggestTitle: { await suggestion.suggest($0) })
      defer {
        phone.model.cancelPendingTitles()
        suggestion.finish(nil)
        phone.cleanUp()
      }
      try await action(phone, UUID(), suggestion)
    }

    private func save(
      _ phone: PhoneFixture, _ id: UUID, _ suggestion: Suggestion
    ) async throws -> Task<Void, Never> {
      phone.recorder.record(TakeRequest(sessionID: id, newPractice: .freeSpeech))
      try await phone.finishRecording()
      let task = try #require(phone.model.pendingTitles[id])
      try await phone.until { _ in suggestion.reply != nil }
      #expect(suggestion.transcript == SamplePractice.text)
      return task
    }

    @Test("Smart Titles shows only the current issue and stays quiet when off or ready")
    func settingsDetail() {
      func detail(
        _ status: SmartTitleGenerator.Status?, enabled: Bool = true, hidesWords: Bool = false
      ) -> String? {
        SmartTitlesRow.detail(for: status, enabled: enabled, hidesWords: hidesWords)
      }

      #expect(detail(nil) == nil)
      #expect(detail(.available) == nil)
      #expect(detail(.modelNotReady, enabled: false) == nil)
      #expect(detail(.available, enabled: false, hidesWords: true) == nil)

      let paused = "Paused while words are hidden in Library."
      #expect(detail(.available, hidesWords: true) == paused)
      #expect(detail(.appleIntelligenceNotEnabled, hidesWords: true) == paused)

      #expect(detail(.modelNotReady) == "Apple Intelligence isn’t ready yet.")
      #expect(
        detail(.appleIntelligenceNotEnabled) == "Turn on Apple Intelligence in iPhone Settings.")
      #expect(detail(.deviceNotEligible) == "This iPhone doesn’t support Apple Intelligence.")
      #expect(detail(.unavailable) == "Apple Intelligence is unavailable.")
    }

    @Test("Only a preparing model gets a bounded wait")
    func readiness() async {
      var waits = 0
      let ready = await SmartTitleGenerator.waitForModel(
        status: { waits == 2 ? .available : .modelNotReady },
        pause: { waits += 1 }, eligible: { true })
      #expect(ready && waits == 2)
      waits = 0
      let timedOut = await SmartTitleGenerator.waitForModel(
        status: { .modelNotReady }, pause: { waits += 1 }, eligible: { true })
      #expect(!timedOut && waits == 30)
      var instant = ContinuousClock.now
      let afterSuspension = await SmartTitleGenerator.waitForModel(
        status: { waits == 30 ? .modelNotReady : .available },
        pause: { waits += 1; instant = instant.advanced(by: .seconds(3600)) },
        now: { instant }, eligible: { true })
      #expect(!afterSuspension && waits == 31)
      for status in [SmartTitleGenerator.Status.deviceNotEligible, .appleIntelligenceNotEnabled, .unavailable] {
        let usable = await SmartTitleGenerator.waitForModel(
          status: { status }, pause: { Issue.record("Unexpected retry") }, eligible: { true })
        #expect(!usable)
      }
    }

    @Test("Saving finishes during model preparation and late readiness respects edits",
      arguments: ["ready", "opt out", "rename", "hide", "hide in Library", "delete"])
    func preparing(_ change: String) async throws {
      try await withTitles { phone, id, suggestion in
        suggestion.status = .modelNotReady
        phone.recorder.record(TakeRequest(sessionID: id, newPractice: .freeSpeech))
        try await phone.finishRecording()
        let task = try #require(phone.model.pendingTitles[id])
        try await phone.until { _ in suggestion.checks > 0 }
        let practice = try #require(phone.model.selectedSession)
        let fallback = AppModel.freeSpeechName(date: practice.createdAt)
        #expect(practice.hasDefaultName && practice.name == fallback)
        #expect(phone.leftoverDrafts.isEmpty)
        #expect(try phone.store.load().first { $0.id == id }?.name == fallback)
        switch change {
        case "opt out": defaults.set(false, forKey: key)
        case "rename": phone.model.rename(id, to: fallback)
        case "hide": phone.model.setHidesWords(true, for: id)
        case "hide in Library": defaults.set(true, forKey: LibraryWords.key)
        case "delete": phone.model.deleteSession(id)
        default: break
        }
        suggestion.status = .available
        try await phone.until { _ in suggestion.reply != nil || phone.model.pendingTitles[id] == nil }
        #expect((suggestion.transcript != nil) == (change == "ready"))
        suggestion.finish("Friday Review")
        await task.value
        let saved = try phone.store.load().first { $0.id == id }
        #expect(saved?.name == (change == "delete" ? nil : change == "ready" ? "Friday Review" : fallback))
        #expect(phone.model.pendingTitles.isEmpty)
      }
    }

    @Test("A suggestion edits only the practice name and stays masked when words are hidden")
    func success() async throws {
      try await withTitles { phone, id, suggestion in
        let task = try await save(phone, id, suggestion)
        let practice = try #require(phone.model.selectedSession)
        let take = try #require(practice.takes.first)
        #expect(practice.name == AppModel.freeSpeechName(date: take.createdAt))
        let analysis = phone.store.analysisURL(sessionID: id, takeID: take.id)
        let before = try Data(contentsOf: analysis)
        suggestion.finish("Friday Review")
        await task.value
        let saved = try #require(phone.store.load().first { $0.id == id })
        #expect(practice.hasDefaultName && !saved.hasDefaultName)
        #expect(saved.name == "Friday Review")
        #expect(saved.name(of: take.id) == "Recording 1")
        #expect(saved.state?.isNamedByHand == false)
        #expect(try Data(contentsOf: analysis) == before)
        #expect(phone.model.pendingTitles.isEmpty)
        defaults.set(true, forKey: LibraryWords.key)
        #expect(phone.model.safeTitle(of: saved, inLibrary: true).hasPrefix("Practice "))
        #expect(phone.model.libraryPractices(filter: .all, query: "Friday").isEmpty)
        phone.model.setHidesWords(true, for: id)
        let hidden = try #require(phone.model.selectedSession)
        #expect(phone.model.safeTitle(of: hidden).hasPrefix("Practice "))
      }
    }

    @Test(
      "Failure, cancellation, privacy and manual edits keep the free speech name",
      arguments: [
        "failure", "cancel", "opt out", "off then on", "hide", "hide in Library", "rename",
        "rename away and back", "delete source", "write failure",
      ])
    func lateReply(_ change: String) async throws {
      try await withTitles { phone, id, suggestion in
        let task = try await save(phone, id, suggestion)
        let practice = try #require(phone.model.selectedSession)
        let fallback = AppModel.freeSpeechName(date: practice.createdAt)
        switch change {
        case "cancel": task.cancel()
        case "opt out": defaults.set(false, forKey: key)
        case "off then on":
          defaults.set(false, forKey: key)
          phone.model.cancelPendingTitles()
          defaults.set(true, forKey: key)
        case "hide": phone.model.setHidesWords(true, for: id)
        case "hide in Library": defaults.set(true, forKey: LibraryWords.key)
        case "rename": phone.model.rename(id, to: fallback)
        case "rename away and back":
          phone.model.rename(id, to: "My practice")
          phone.model.rename(id, to: fallback)
        case "delete source":
          phone.recorder.record(TakeRequest(sessionID: id))
          try await phone.finishRecording()
          phone.model.removeTake(try #require(practice.takes.first?.id), from: id)
          let retry = try #require(phone.model.selectedSession?.takes.first)
          #expect(phone.model.selectedSession?.name(of: retry.id) == "Recording 2")
        case "write failure": phone.store.fails = true
        default: break
        }
        suggestion.finish(change == "failure" ? nil : "Friday Review")
        await task.value
        #expect(phone.model.selectedSession?.name == fallback)
        #expect(try phone.store.load().first { $0.id == id }?.name == fallback)
        #expect(phone.model.pendingTitles.isEmpty)
      }
    }

    private func createSelection(
      _ phone: PhoneFixture, adjusted: Bool = false, short: Bool = false
    ) async throws {
      let model = phone.model
      let id = UUID()
      let source: TakeSource = adjusted ? .importedAudio : .systemAudio
      let url = try model.stageClip(id, source: source, name: "Full clip", fileName: "clip.wav")
      try FakeAudio.writeTone(to: url, seconds: 4)
      let full = TranscriptionResult(
        text: "Skip this. Trains leave after sunset.",
        words: [
          TranscriptWord(word: "Skip", start: 0.1, end: 0.6),
          TranscriptWord(word: "this.", start: 0.6, end: 1.2),
          TranscriptWord(word: "Trains", start: 2, end: 2.5),
          TranscriptWord(word: "leave", start: 2.5, end: 2.9),
          TranscriptWord(word: "after", start: 2.9, end: 3.3),
          TranscriptWord(word: "sunset.", start: 3.3, end: 3.8),
        ])
      model.mimicPreparationID = id
      await model.presentMimicDraft(
        id: id, url: url, sourceName: "Full clip", source: source, transcription: full
      ).value
      let clips = model.suggestedPracticeClips
      try #require(clips.count == 2)
      var selection = PracticeClipSelection(clips[short ? 0 : 1])
      if adjusted { selection.start -= 0.1 }  // Forces fresh recognition of just the trimmed audio.
      let creation = try #require(
        model.createPracticeSessions(draftID: id, selections: [selection]))
      await creation.value
    }

    @Test("Typing preserves the full layout and reveals whole characters in reading order")
    func typingTitle() {
      let characters: [Character] = ["👩🏽‍🚀", "e\u{301}", " ", "مَ", "ر", "ح", "ب", "ا"]
      let title = String(characters)
      for count in 0...characters.count {
        let frame = TypingPracticeTitle.frame(title, showing: count)
        #expect(Array(frame.characters) == characters)
        let visible = frame.runs.filter { $0.foregroundColor != .clear }
          .flatMap { frame[$0.range].characters }
        #expect(visible == Array(characters.prefix(count)))
      }
      let count = SmartTitleRules.maxTitleCharacters
      #expect(TypingPracticeTitle.interval(for: count) * count <= .milliseconds(560))
      #expect(TypingPracticeTitle.interval(for: 1) == .milliseconds(32))
    }

    @Test("A new reference title can reveal only where the suggestion was pending")
    func visibleTitle() async throws {
      try await withTitles { phone, _, suggestion in
        try await createSelection(phone)
        let model = phone.model
        let id = try #require(model.selectedSessionID)
        let task = try #require(model.pendingTitles[id])
        let app = AppState(model: model, access: phone.access)
        app.open(id)
        let waiting = try #require(
          PracticeTitleReveal(app: app, title: "Practice", waitingReference: nil))
        #expect(PracticeTitleReveal(app: app, title: "Other", waitingReference: nil) == nil)
        #expect(waiting.pending)
        let reference = waiting.referenceID
        var title = "Practice"
        @MainActor func reveal() -> PracticeTitleReveal? {
          PracticeTitleReveal(app: app, title: title, waitingReference: reference)
        }

        app.path.append(.referenceTranscript)
        #expect(reveal() == nil)
        app.path.removeLast()
        model.isRequestingPermission = true
        #expect(reveal() == nil)
        model.isRequestingPermission = false
        app.recorder.record(TakeRequest(sessionID: id))
        #expect(app.recorder.isBusy && reveal() == nil)
        app.recorder.cancel()
        try await phone.until { _ in suggestion.reply != nil }
        suggestion.finish("Evening Train Schedule")
        await task.value
        #expect(app.session?.name == "Evening Train Schedule")
        #expect(reveal() == nil)
        title = "Recording"
        #expect(reveal() == nil)
        title = "Evening Train Schedule"
        #expect(reveal()?.pending == false)
        #expect(PracticeTitleReveal(app: app, title: title, waitingReference: nil) == nil)
        #expect(PracticeTitleReveal(app: app, title: title, waitingReference: UUID()) == nil)

        app.setHidesWords(true)
        #expect(reveal() == nil)
        app.setHidesWords(false)
        #expect(PracticeTitleReveal(app: app, title: title, waitingReference: nil) == nil)
        model.rename(id, to: title)
        #expect(reveal() == nil)
      }
    }

    @Test("Only the saved selection names the practice in Library", arguments: [false, true])
    func selectedReference(adjusted: Bool) async throws {
      try await withTitles { phone, _, suggestion in
        try await createSelection(phone, adjusted: adjusted)
        let model = phone.model
        let id = try #require(model.selectedSessionID)
        let task = try #require(model.pendingTitles[id])
        try await phone.until { _ in suggestion.reply != nil }
        var expected = try #require(phone.store.load().first { $0.id == id })
        let transcript = adjusted ? SamplePractice.text : "Trains leave after sunset."
        let source: TakeSource = adjusted ? .importedAudio : .systemAudio
        let reference = try #require(expected.mimicReference)
        #expect(expected.name == transcript)
        #expect(reference.sourceName == transcript)
        #expect(reference.take.source == source)
        #expect(reference.take.transcription?.text == transcript)
        #expect(suggestion.transcript == transcript)
        #expect(model.mimicDraft == nil && model.workingClips.isEmpty)

        expected.name = "Evening Train Schedule"
        suggestion.finish(expected.name)
        await task.value
        let row = try #require(model.libraryPractices(filter: .all, query: "Evening").first)
        #expect(row.id == id && model.safeTitle(of: row, inLibrary: true) == expected.name)
        let saved = try #require(phone.store.load().first { $0.id == id })
        #expect(saved == expected)
        #expect(PracticeCatalog.title(of: saved) == expected.name)
        defaults.set(true, forKey: LibraryWords.key)
        #expect(model.safeTitle(of: saved, inLibrary: true).hasPrefix("Practice "))
        #expect(model.libraryPractices(filter: .all, query: "Evening").isEmpty)
      }
    }

    @Test(
      "An ineligible selection or failed save never requests a title",
      arguments: ["off", "hidden", "short", "save failed"])
    func referenceFallback(_ reason: String) async throws {
      try await withTitles { phone, _, suggestion in
        if reason == "off" { defaults.set(false, forKey: key) }
        if reason == "hidden" { defaults.set(true, forKey: LibraryWords.key) }
        phone.store.fails = reason == "save failed"
        try await createSelection(phone, short: reason == "short")
        #expect(phone.model.pendingTitles.isEmpty && suggestion.checks == 0)
        let saved = try phone.store.load().filter { $0.id != phone.sessionID }
        if phone.store.fails {
          #expect(saved.isEmpty && phone.model.openClip != nil)
        } else {
          let fallback = reason == "short" ? "Skip this." : "Trains leave after sunset."
          #expect(saved.first?.name == fallback)
        }
      }
    }

    @Test(
      "A late title cannot undo edits or name a changed reference",
      arguments: [
        "failure", "rename", "hide", "hide in Library", "opt out", "delete",
        "replace reference", "change transcript",
      ])
    func lateReferenceReply(_ change: String) async throws {
      try await withTitles { phone, _, suggestion in
        try await createSelection(phone)
        let model = phone.model
        let practice = try #require(model.selectedSession)
        let id = practice.id
        let task = try #require(model.pendingTitles[id])
        try await phone.until { _ in suggestion.reply != nil }
        switch change {
        case "rename": model.rename(id, to: "My name")
        case "hide": model.setHidesWords(true, for: id)
        case "hide in Library": defaults.set(true, forKey: LibraryWords.key)
        case "opt out": defaults.set(false, forKey: key)
        case "delete": model.deleteSession(id)
        case "replace reference", "change transcript":
          let old = try #require(practice.mimicReference?.take)
          let replacement = PracticeSession(
            id: change == "replace reference" ? UUID() : old.id,
            audioURL: old.audioURL, source: old.source, result: old.result,
            transcription: change == "change transcript"
              ? SamplePractice.transcription : old.transcription)
          let index = try #require(model.sessions.firstIndex { $0.id == id })
          model.sessions[index].mimicReference?.take = replacement
          try #require(model.persist(analysisTakeIDs: [replacement.id]))
        default: break
        }
        suggestion.finish(change == "failure" ? nil : "Evening Train Schedule")
        await task.value
        let saved = try phone.store.load().first { $0.id == id }
        let expected = change == "rename" ? "My name" : practice.name
        #expect(saved?.name == (change == "delete" ? nil : expected))
        #expect(model.pendingTitles.isEmpty)
      }
    }

    @Test("Recording requests a name only when it creates a complete free speech practice")
    func eligibility() async throws {
      try await withTitles { phone, id, _ in
        defaults.removeObject(forKey: key)
        #expect(!AutoTitlePreference.isEnabled)
        phone.recorder.record(TakeRequest(sessionID: id, newPractice: .freeSpeech))
        try await phone.finishRecording()
        #expect(phone.model.pendingTitles.isEmpty)
        defaults.set(true, forKey: key)
        phone.recorder.record(TakeRequest(sessionID: id))
        try await phone.finishRecording()
        phone.recorder.record(TakeRequest(sessionID: UUID(), newPractice: .line("My line")))
        try await phone.finishRecording()
        try await phone.recordTake()
        #expect(phone.model.pendingTitles.isEmpty)
        phone.recorder.record(TakeRequest(sessionID: UUID(), newPractice: .freeSpeech))
        try await phone.until { $0.phase == .recording }
        phone.recorder.tick(elapsed: 1)
        phone.recorder.systemStopped()
        try await phone.until { $0.phase == .ready }
        #expect(phone.model.pendingTitles.isEmpty)
        defaults.set(true, forKey: LibraryWords.key)
        phone.recorder.record(TakeRequest(sessionID: UUID(), newPractice: .freeSpeech))
        try await phone.finishRecording()
        #expect(phone.model.pendingTitles.isEmpty)
      }
    }
  }

  // MARK: - Fixtures

  /// A library with one reference practice, a pretend microphone and a store that can fail.
  @MainActor
  final class PhoneFixture {
    let root: URL
    let audio = FakeAudio()
    let store: FailingStore
    let model: AppModel
    let player: SoundPlayer
    private(set) var recorder: TakeRecorder!
    var permission = MicrophoneAccess.Status.granted

    static let sessionID = UUID(uuidString: "00000000-0000-0000-0000-0000000000AA")!
    var sessionID: UUID { Self.sessionID }
    var session: CoachingSession { model.sessions.first { $0.id == sessionID }! }
    var leftoverDrafts: [String] {
      (try? FileManager.default.contentsOfDirectory(
        atPath: root.appendingPathComponent("Drafts").path)) ?? []
    }

    init(
      root: URL? = nil, capture: any SystemAudioCapturing = NoSystemAudioCapture(),
      captureStatus: any CaptureStatusShowing = NoCaptureStatus(),
      titleStatus: @escaping @MainActor () -> SmartTitleGenerator.Status = { .available },
      suggestTitle: @escaping @Sendable (String) async -> String? = { _ in nil },
      transcribe: @escaping @Sendable (URL) async throws -> TranscriptionResult = { _ in
        SamplePractice.transcription
      }
    ) throws {
      self.root =
        root ?? FileManager.default.temporaryDirectory.appendingPathComponent("phone-\(UUID())")
      store = FailingStore(try SessionStore(rootURL: self.root))
      model = AppModel(
        dependencies: AppDependencies(
          recorder: audio, systemAudioCapture: capture, captureStatus: captureStatus,
          sessionStore: store,
          sessionChatResponder: LocalSessionChatResponder(),
          titleStatus: titleStatus,
          suggestTitle: suggestTitle,
          transcribe: { url, _, _ in
            TranscriptionOutcome(result: try await transcribe(url), engine: .system)
          }))
      player = SoundPlayer(output: audio)
      if model.sessions.isEmpty {
        let url = try store.referenceURL(sessionID: Self.sessionID)
        try FakeAudio.writeTone(to: url)
        model.sessions = [
          CoachingSession(
            id: Self.sessionID, name: SamplePractice.text, mode: .mimic, prompt: "",
            keepsRecordings: true,
            mimicReference: MimicReference(
              sourceName: "Clip", take: Self.take(url: url, fridayDB: 0), sourceStart: 0,
              sourceEnd: 2),
            transcriptionLocaleIdentifier: "en-US")
        ]
        try store.save(model.sessions, analysisTakeIDs: nil)
      }
      model.open(Self.sessionID)
      recorder = TakeRecorder(model: model, player: player, access: access)
    }

    var access: MicrophoneAccess {
      MicrophoneAccess(
        status: { [unowned self] in permission },
        request: { [unowned self] in
          permission = .granted
          return true
        })
    }

    func cleanUp() { try? FileManager.default.removeItem(at: root) }

    var request: TakeRequest { TakeRequest(sessionID: sessionID) }

    func recordTake() async throws {
      recorder.record(request)
      try await finishRecording()
    }

    func finishRecording(_ other: TakeRecorder? = nil) async throws {
      let recorder = other ?? recorder!
      try await until(recorder) { $0.phase == .recording }
      recorder.tick(elapsed: 1)
      recorder.stop()
      try await until(recorder) { $0.phase == .ready }
    }

    func until(_ other: TakeRecorder? = nil, _ condition: (TakeRecorder) -> Bool) async throws {
      let recorder = other ?? recorder!
      for _ in 0..<1000 where !condition(recorder) { try await Task.sleep(for: .milliseconds(5)) }
      try #require(condition(recorder))
    }

    /// Long enough for any late step of a cancelled run.
    func settle() async throws { try await Task.sleep(for: .milliseconds(150)) }

    func addTakes(
      fridayDB: [Double], semitones: Double = 0, target: TargetFocus? = nil, snrDB: Double = 40
    ) {
      for level in fridayDB {
        let id = UUID()
        let url = try! store.recordingURL(sessionID: sessionID, takeID: id)
        FileManager.default.createFile(atPath: url.path, contents: Data())
        model.update(sessionID) { session in
          session.takes.append(
            Self.take(
              id: id, url: url, fridayDB: level, semitones: semitones, target: target,
              snrDB: snrDB))
          session.assignTakeNumbers()
        }
      }
    }

    /// Gives a take a new transcript text, or none, the way transcribing again does.
    func retranscribe(takeAt index: Int, text: String?) {
      model.update(sessionID) { session in
        let old = session.takes[index]
        session.takes[index] = PracticeSession(
          id: old.id, createdAt: old.createdAt, audioURL: old.audioURL, source: old.source,
          result: old.result,
          transcription: text.map {
            TranscriptionResult(text: $0, words: old.transcription?.words ?? [])
          },
          words: text == nil ? [] : old.words, savedTarget: old.savedTarget)
      }
    }

    /// Six timed words with clean measurements. Only the last one differs, unless one is skipped.
    static func take(
      id: UUID = UUID(), url: URL, fridayDB: Double, semitones: Double = 0,
      target: TargetFocus? = nil, snrDB: Double = 40, skipping: Int? = nil,
      pitch: [TimePoint] = []
    ) -> PracticeSession {
      let full = SamplePractice.transcription
      let words = full.words.enumerated().filter { $0.offset != skipping }.map(\.element)
      let transcription = TranscriptionResult(
        text: words.map(\.word).joined(separator: " "), words: words)
      return PracticeSession(
        id: id, audioURL: url, source: .recorded, result: result(snrDB: snrDB, pitch: pitch),
        transcription: transcription,
        words: transcription.words.map { word in
          WordAnalysis(
            word: word.word, start: word.start, end: word.end,
            pitch: WordPitchMetrics(
              medianHz: 200,
              relativeMedianSemitones: word.word == "Friday." ? semitones : 0, rangeSemitones: 2,
              startToEndSemitones: 0, validPitchFrames: 20, pitchCoverage: 0.9),
            loudness: WordLoudnessMetrics(
              relativeMeanDB: word.word == "Friday." ? fridayDB : 0, startToEndDB: 0,
              activeFrameCoverage: 0.95))
        }, savedTarget: target)
    }

    private static func result(snrDB: Double, pitch: [TimePoint]) -> AnalysisResult {
      AnalysisResult(
        metrics: VoiceMetrics(
          duration: 2, activeSpeechDuration: 1.9, sampleRateHz: 48_000, noiseFloorDBFS: -70,
          snrDB: snrDB, clippingPercent: 0, nonSpeechRatio: 0.05, internalPauseCount: 0,
          internalPauseTotalMs: 0, meanInternalPauseMs: 0, medianInternalPauseMs: 0,
          longestInternalPauseMs: 0, leadingSilenceMs: 0, trailingSilenceMs: 0,
          meanLoudnessDBFS: -20, loudnessDynamicRangeDB: 20, loudnessStandardDeviationDB: 4,
          phraseStartDBFS: -20, phraseEndDBFS: -22, phraseDecayDB: -2, medianPitchHz: 200,
          pitchLowHz: 150, pitchHighHz: 250, pitchVariationHz: 20, pitchRangeSemitones: 6,
          pitchStandardDeviationSemitones: 2, pitchInstabilityPercent: 1, hnrDB: 15, cppDB: 12),
        loudnessContour: [], pitchContour: [],
        waveform: [WaveformPoint(minimum: -0.5, maximum: 0.5)],
        spectrogram: SpectrogramData(columns: 0, rows: 0, decibels: []),
        acousticFrames: AcousticFrameData(loudness: [], pitch: pitch))
    }
  }

  /// Records a tone into the file it is given and plays nothing.
  @MainActor
  final class FakeAudio: AudioRecording {
    var onPlaybackFinished: (() -> Void)?
    var onRecordingInterrupted: (() -> Void)?
    var onSystemStop: (() -> Void)?
    var currentTime: TimeInterval = 0
    var playbackVolume: Float = 1
    var playbackRate: Float = 1
    var recordedTime: TimeInterval? = 0
    var amplitude: Float = 0.3
    private(set) var recordings: [URL] = []
    private(set) var played: [URL] = []
    private(set) var startTimes: [TimeInterval] = []
    private(set) var endTimes: [TimeInterval] = []

    func start(url: URL) throws {
      try Self.writeTone(to: url, amplitude: amplitude)
      recordings.append(url)
      recordedTime = 0.01
    }
    func stop() { recordedTime = 0 }
    func peakLevel() -> Float { -20 }
    var failPlayback = false
    func play(url: URL, from time: TimeInterval) throws {
      if failPlayback { throw CocoaError(.fileReadNoSuchFile) }
      played.append(url)
      startTimes.append(time)
      currentTime = time
    }
    private(set) var silences: [TimeInterval] = []
    func play(
      url: URL, from start: TimeInterval, to end: TimeInterval, after silence: TimeInterval
    ) throws {
      try play(url: url, from: start)
      endTimes.append(end)
      silences.append(silence)
    }
    func pausePlayback() {}
    func stopPlayback() {}
    func seek(to time: TimeInterval) { currentTime = time }
    func finishPlayback() { onPlaybackFinished?() }

    /// What a crash leaves: the sound is there, but the file was never closed.
    static func writeUnclosedTone(to url: URL, seconds: Int = 1) throws {
      let open = url.appendingPathExtension("open.wav")
      try writeTone(to: open, seconds: seconds) {
        try FileManager.default.removeItem(at: url)
        try FileManager.default.copyItem(at: open, to: url)
      }
      try FileManager.default.removeItem(at: open)
    }

    static func writeTone(
      to url: URL, amplitude: Float = 0.3, seconds: Int = 1,
      beforeClosing: () throws -> Void = {}
    ) throws {
      let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1)!
      let file = try AVAudioFile(forWriting: url, settings: format.settings)
      let frames = 16_000 * seconds
      let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
      buffer.frameLength = AVAudioFrameCount(frames)
      for index in 0..<frames {
        buffer.floatChannelData![0][index] =
          amplitude * Float(sin(2 * .pi * 160 * Double(index) / 16_000))
      }
      try file.write(from: buffer)
      try beforeClosing()
    }
  }

  /// The real store, except that writing the library can be made to fail like a full disk.
  final class FailingStore: SessionStoring {
    private let store: SessionStore
    var fails = false
    /// Called right before the library is written and right after, like an app that is ended there.
    var onSave: ((_ isCommitted: Bool) -> Void)?

    init(_ store: SessionStore) { self.store = store }

    var rootURL: URL { store.rootURL }
    var lastLoadSkippedTakeCount: Int { store.lastLoadSkippedTakeCount }
    func load() throws -> [CoachingSession] { try store.load() }
    func save(_ sessions: [CoachingSession], analysisTakeIDs: Set<UUID>?) throws {
      if fails { throw CocoaError(.fileWriteOutOfSpace) }
      onSave?(false)
      try store.save(sessions, analysisTakeIDs: analysisTakeIDs)
      onSave?(true)
    }
    func recordingURL(sessionID: UUID, takeID: UUID) throws -> URL {
      try store.recordingURL(sessionID: sessionID, takeID: takeID)
    }
    func importedAudioURL(sessionID: UUID, takeID: UUID, fileExtension: String) throws -> URL {
      try store.importedAudioURL(
        sessionID: sessionID, takeID: takeID, fileExtension: fileExtension)
    }
    func referenceURL(sessionID: UUID) throws -> URL {
      try store.referenceURL(sessionID: sessionID)
    }
    func analysisURL(sessionID: UUID, takeID: UUID) -> URL {
      store.analysisURL(sessionID: sessionID, takeID: takeID)
    }
    func takeDirectory(sessionID: UUID) throws -> URL {
      try store.takeDirectory(sessionID: sessionID)
    }
    func deleteSessionData(sessionID: UUID) throws {
      try store.deleteSessionData(sessionID: sessionID)
    }
    func deleteTakeAnalysis(sessionID: UUID, takeID: UUID) throws {
      try store.deleteTakeAnalysis(sessionID: sessionID, takeID: takeID)
    }
    func removeOrphanedSessionDirectories(knownSessionIDs: Set<UUID>) throws -> Int {
      try store.removeOrphanedSessionDirectories(knownSessionIDs: knownSessionIDs)
    }
  }
#endif
