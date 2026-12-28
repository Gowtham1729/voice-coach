#if os(iOS)
  import Foundation
  import Testing
  import VoiceCoachCore
  import VoiceCoachSession

  @testable import Ichido

  @Suite("Sharing a recording")
  @MainActor
  struct SharingTests {
    @Test("The prompt is exactly the visible question and measurements of the opened recording")
    func oneRecording() throws {
      let take = CoreTestFixtures.session(words: ["PrivateTranscript"]).replacingSavedTarget(
        TargetFocus(
          referenceWordIndex: 0, word: "PrivateTarget", kind: .pitch, gap: 42,
          referenceRange: 0...1, takeRange: 0...1))
      let newer = CoreTestFixtures.session(words: ["PrivateNeighbor"], snrDB: 2)
      let reference = PhoneFixture.take(
        url: URL(fileURLWithPath: "/PrivateSource.wav"), fridayDB: 2)
      var session = CoachingSession(
        name: "PrivateName", mode: .mimic, prompt: "PrivateLine", keepsRecordings: true,
        takes: [take, newer],
        mimicReference: MimicReference(
          sourceName: "PrivateSource", take: reference, sourceStart: 0, sourceEnd: 2))

      let sheet = ShareTakeSheet(take: take, session: session)
      let prompt = try #require(sheet.feedbackPrompt)
      #expect(prompt.text == "\(prompt.question)\n\n\(prompt.measurements)")
      #expect(prompt.measurements.contains("Pitch range 8 semitones"))
      #expect(!prompt.measurements.contains("longest"))
      for value in ["Private", "Friday", "42", take.id.uuidString, take.audioURL.path] {
        #expect(!prompt.text.contains(value))
      }
      #expect(prompt.question.contains("only if attached and audible"))
      #expect(prompt.question.contains("a replay cue"))
      #expect(ShareTakeSheet(take: newer, session: session).feedbackPrompt == nil)

      let report = try #require(SharedReport(take: take, in: session))
      #expect(report.take.id == take.id)
      #expect(report.name == "Ichido Recording 1 report")
      #expect(report.detail.contains("transcript and words"))
      #expect(SharedReport(take: reference, in: session) == nil)
      session.state = PracticeState()
      session.state?.hidesWords = true
      #expect(SharedReport(take: take, in: session) == nil)
      #expect(ShareTakeSheet(take: take, session: session).feedbackPrompt?.text == prompt.text)
    }

    @Test("Missing words and audio do not block a measured prompt, but an interruption does")
    func measurementsOnly() throws {
      let take = PracticeSession(
        audioURL: URL(fileURLWithPath: "/missing.wav"), result: CoreTestFixtures.analysis())
      var session = CoachingSession(
        name: "", mode: .general, prompt: "", keepsRecordings: true, takes: [take])
      let prompt = try #require(ShareTakeSheet(take: take, session: session).feedbackPrompt)
      #expect(!prompt.text.contains("missing.wav"))
      #expect(SharedReport(take: take, in: session)?.detail == "JSON · Analysis only")
      session.state = PracticeState()
      session.state?.partialTakeIDs = [take.id]
      #expect(ShareTakeSheet(take: take, session: session).feedbackPrompt == nil)
    }

    @Test("A measured pause survives missing pitch and an invalid level without inventing zeros")
    func sparseMeasurements() throws {
      let metrics = CoreTestFixtures.metrics(
        duration: 5, internalPauseCount: 1, meanInternalPauseMs: 800, pitchRangeSemitones: nil,
        phraseDecayDB: .nan)
      let prompt = try #require(FeedbackPrompt(metrics, isPartial: false))
      #expect(prompt.measurements.contains("1 internal pause"))
      #expect(prompt.measurements.contains("longest 800 ms"))
      #expect(!prompt.measurements.contains("Pitch"))
      #expect(!prompt.measurements.contains("dB"))
      #expect(!prompt.text.lowercased().contains("nan"))
    }

    @Test("Clipping, noise and unusable durations suppress the coaching request")
    func quality() {
      for metrics in [
        CoreTestFixtures.metrics(clippingPercent: 3), CoreTestFixtures.metrics(snrDB: 4),
        CoreTestFixtures.metrics(duration: 0), CoreTestFixtures.metrics(duration: .infinity),
      ] {
        #expect(FeedbackPrompt(metrics, isPartial: false) == nil)
      }
    }
  }
#endif
