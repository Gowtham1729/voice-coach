#if os(iOS)
  import Foundation
  import Testing
  import UIKit
  import VoiceCoachCore
  import VoiceCoachSession

  @testable import Ichido

  @Suite("Sharing a recording")
  @MainActor
  struct SharingTests {
    @Test("Review, copy and sharing use only the opened recording, even with words hidden")
    func oneRecording() throws {
      let take = CoreTestFixtures.session(words: ["PrivateTranscript"]).replacingSavedTarget(
        TargetFocus(
          referenceWordIndex: 0, word: "PrivateTarget", kind: .pitch, gap: 42,
          referenceRange: 0...1, takeRange: 0...1))
      let newer = PracticeSession(
        audioURL: URL(fileURLWithPath: "/PrivateNeighbor.wav"),
        result: CoreTestFixtures.analysis(duration: 9))
      let reference = PhoneFixture.take(
        url: URL(fileURLWithPath: "/PrivateSource.wav"), fridayDB: 2)
      var session = CoachingSession(
        name: "PrivateName", mode: .mimic, prompt: "PrivateLine", keepsRecordings: true,
        takes: [take, newer],
        mimicReference: MimicReference(
          sourceName: "PrivateSource", take: reference, sourceStart: 0, sourceEnd: 2))

      let prompt = try #require(FeedbackPrompt(recordingID: take.id, in: session))
      let other = try #require(FeedbackPrompt(recordingID: newer.id, in: session))
      #expect(other.text.contains("9 s total"))
      #expect(prompt.activityItems == [prompt.text])
      #expect(prompt.text.contains("Pitch range 8 semitones"))
      #expect(!prompt.text.contains("longest"))
      for value in [
        "9 s total", "Private", "Friday", "42", take.id.uuidString, take.audioURL.path,
        session.id.uuidString, newer.id.uuidString, reference.id.uuidString, "://",
      ] {
        #expect(!prompt.text.contains(value))
      }
      #expect(FeedbackPrompt(recordingID: reference.id, in: session) == nil)
      #expect(FeedbackPrompt(recordingID: UUID(), in: session) == nil)

      let report = try #require(SharedReport(take: take, in: session))
      #expect(report.take.id == take.id)
      #expect(report.name == "Ichido Recording 1 report")
      #expect(report.detail.contains("transcript and words"))
      #expect(SharedReport(take: reference, in: session) == nil)
      session.state = PracticeState()
      session.state?.hidesWords = true
      #expect(SharedReport(take: take, in: session) == nil)
      #expect(FeedbackPrompt(recordingID: take.id, in: session)?.text == prompt.text)
    }

    @Test("The native picker excludes system Copy and offers local copy for just this question")
    func picker() throws {
      let prompt = try #require(FeedbackPrompt(CoreTestFixtures.metrics()))
      let controller = QuestionSheet(question: prompt) { _ in }.makeController()
      #expect(controller.excludedActivityTypes?.contains(.copyToPasteboard) == true)
      #expect(controller.excludedActivitySectionTypes.contains(.peopleSuggestions))
      #expect(!controller.allowsProminentActivity)
      let copy = CopyQuestionActivity(question: prompt)
      #expect(copy.activityTitle == "Copy question")
      #expect(copy.canPerform(withActivityItems: prompt.activityItems))
      #expect(!copy.canPerform(withActivityItems: ["different"]))
      #expect(!copy.canPerform(withActivityItems: [prompt.text, "extra"]))
      #expect(!copy.canPerform(withActivityItems: [URL(fileURLWithPath: "/sample.wav")]))
    }

    @Test("Missing words and audio do not block a measured prompt, but an interruption does")
    func measurementsOnly() throws {
      let take = PracticeSession(
        audioURL: URL(fileURLWithPath: "/missing.wav"), result: CoreTestFixtures.analysis())
      var session = CoachingSession(
        name: "", mode: .general, prompt: "", keepsRecordings: true, takes: [take])
      let prompt = try #require(FeedbackPrompt(recordingID: take.id, in: session))
      #expect(!prompt.text.contains("missing.wav"))
      #expect(SharedReport(take: take, in: session)?.detail == "JSON · Analysis only")
      session.state = PracticeState()
      session.state?.partialTakeIDs = [take.id]
      #expect(FeedbackPrompt(recordingID: take.id, in: session) == nil)
    }

    @Test("A measured pause survives missing pitch and an invalid level without inventing zeros")
    func sparseMeasurements() throws {
      let metrics = CoreTestFixtures.metrics(
        duration: 5, internalPauseCount: 1, meanInternalPauseMs: 800, pitchRangeSemitones: nil,
        phraseDecayDB: .nan)
      let prompt = try #require(FeedbackPrompt(metrics))
      #expect(prompt.text == """
        Give me a 10-second speaking drill. Use only these estimates. In under 60 words, cite one \
        supplied number with its unit, say what to try and explain what to listen for on replay when \
        I repeat it. If evidence is weak, say so. Don’t infer pronunciation, accent, fluency or health.

        5 s total · 5 s speaking · 1 internal pause · longest 800 ms
        """)
    }

    @Test("Clipping, noise and unusable durations suppress the coaching request")
    func quality() {
      for metrics in [
        CoreTestFixtures.metrics(clippingPercent: 3), CoreTestFixtures.metrics(snrDB: 4),
        CoreTestFixtures.metrics(duration: 0), CoreTestFixtures.metrics(duration: .infinity),
        CoreTestFixtures.metrics(internalPauseCount: -1),
      ] {
        #expect(FeedbackPrompt(metrics) == nil)
      }
    }
  }
#endif
