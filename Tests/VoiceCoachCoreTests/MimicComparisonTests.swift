import Foundation
import Testing
import VoiceCoachCore

@Suite("Mimic comparison")
struct MimicComparisonTests {
  @Test("Matching transcripts produce reliable aligned pairs")
  func matchingTranscripts() {
    let reference = CoreTestFixtures.session()
    let attempt = CoreTestFixtures.session()

    let comparison = MimicComparison.compare(reference: reference, attempt: attempt)

    #expect(comparison.status == .ok)
    #expect(comparison.correspondenceReliable)
    #expect(comparison.pairs.map(\.word) == ["clear", "steady", "voice"])
  }

  @Test("Switching recordings lands on the same part of the same word")
  func matchingTime() {
    func session(_ words: [(String, Double, Double)]) -> PracticeSession {
      let words = words.map { TranscriptWord(word: $0.0, start: $0.1, end: $0.2) }
      return PracticeSession(
        audioURL: URL(fileURLWithPath: "/tmp/take.wav"), result: CoreTestFixtures.analysis(),
        transcription: TranscriptionResult(
          text: words.map(\.word).joined(separator: " "), words: words))
    }
    let reference = session([("good", 1, 2), ("morning", 3, 4)])
    let attempt = session([("good", 0.5, 1), ("morning", 1.5, 3.5)])
    let comparison = MimicComparison.compare(reference: reference, attempt: attempt)

    #expect(comparison.matchingTime(3.5, fromReference: true) == 2.5)
    #expect(comparison.matchingTime(2.5, fromReference: false) == 3.5)
    #expect(comparison.matchingTime(2.5, fromReference: true) == 1.25)
    #expect(comparison.matchingTime(0, fromReference: true) == 0)
    #expect(comparison.matchingTime(4.2, fromReference: true) == 3.7)

    let unmatched = MimicComparison.compare(
      reference: reference, attempt: session([("something", 0, 1), ("else", 1, 2)]))
    #expect(unmatched.matchingTime(1.5, fromReference: true) == 1.5)
  }

  @Test("Missing transcripts are reported without fabricated pairs")
  func missingTranscript() {
    let reference = CoreTestFixtures.session()
    let attempt = PracticeSession(
      audioURL: reference.audioURL,
      result: CoreTestFixtures.analysis()
    )

    let comparison = MimicComparison.compare(reference: reference, attempt: attempt)

    #expect(comparison.status == .missingTranscript)
    #expect(comparison.pairs.isEmpty)
  }

  @Test(
    "Quality gates override otherwise matching alignment",
    arguments: [
      (snrDB: 5.0, clipping: 0.0, expected: MimicAlignmentStatus.poorSnr),
      (snrDB: 20.0, clipping: 3.5, expected: MimicAlignmentStatus.clipping),
    ]
  )
  func qualityGates(snrDB: Double, clipping: Double, expected: MimicAlignmentStatus) {
    let reference = CoreTestFixtures.session()
    let attempt = CoreTestFixtures.session(snrDB: snrDB, clippingPercent: clipping)

    #expect(MimicComparison.compare(reference: reference, attempt: attempt).status == expected)
  }

  @Test("Numerals and number words count as the same word")
  func numeralsMatchNumberWords() {
    let comparison = MimicComparison.compare(
      reference: CoreTestFixtures.session(words: ["the", "first", "folding", "phone", "2"]),
      attempt: CoreTestFixtures.session(words: ["the", "1st", "folding", "phone", "two"]))
    #expect(comparison.heardDifferently.isEmpty)
    #expect(comparison.pairs.count == 5)
  }

  @Test("One unmatched word each between two matched words is heard differently")
  func heardDifferently() {
    let reference = CoreTestFixtures.session(words: ["the", "ship", "sails", "away"])
    let heard = CoreTestFixtures.session(words: ["the", "sheep", "sails", "away"])
    let swapped = MimicComparison.compare(reference: reference, attempt: heard)
    #expect(
      swapped.heardDifferently.map { [$0.reference.word, $0.attempt.word] } == [["ship", "sheep"]])
    // Not a Practice next target on its own.
    #expect(
      CoachingPlanner.mimic(reference: reference, attempt: heard).focus?.referenceWordIndex != 1)

    let twoForOne = MimicComparison.compare(
      reference: CoreTestFixtures.session(
        words: ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"]),
      attempt: CoreTestFixtures.session(
        words: ["a", "x", "y", "c", "d", "e", "f", "g", "h", "i", "j"]))
    #expect(twoForOne.status == .ok)
    #expect(twoForOne.heardDifferently.isEmpty)

    let noisy = MimicComparison.compare(
      reference: reference,
      attempt: CoreTestFixtures.session(words: ["the", "sheep", "sails", "away"], snrDB: 3))
    #expect(noisy.heardDifferently.isEmpty)

    let anchors = (1...12).map { "w\($0)" }
    var left = anchors
    var right = anchors
    for slot in [1, 5, 9, 13] {  // after w1, w4, w7, w10
      left.insert("ref\(slot)", at: slot)
      right.insert("heard\(slot)", at: slot)
    }
    let many = MimicComparison.compare(
      reference: CoreTestFixtures.session(words: left),
      attempt: CoreTestFixtures.session(words: right))
    #expect(many.status == .ok)
    #expect(many.heardDifferently.map(\.reference.word) == ["ref1", "ref5", "ref9"])
  }
}
