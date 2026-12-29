import Testing

@testable import VoiceCoachCore

@Suite("Word excerpts")
struct WordExcerptTests {
  /// "if that works", said without a gap, then 0.4 silent seconds and "for".
  private let words = [
    TranscriptWord(word: "if", start: 2.19, end: 2.335),
    TranscriptWord(word: "that", start: 2.335, end: 2.54),
    TranscriptWord(word: "works", start: 2.54, end: 2.883),
    TranscriptWord(word: "for", start: 3.283, end: 3.4),
  ]

  private func excerpt(_ index: Int, silent: ClosedRange<Double>? = nil) -> ClosedRange<Double> {
    let frames = stride(from: 0.02, to: 4, by: 0.01).map { time in
      // Every value covers 40 ms, so one next to a word still holds some of it.
      let isSilent = silent.map { $0.lowerBound <= time - 0.019 && time + 0.019 <= $0.upperBound }
      return TimePoint(time: time, value: isSilent == true ? -70 : -20)
    }
    let result = AnalysisResult(
      metrics: CoreTestFixtures.metrics(duration: 4), loudnessContour: [], pitchContour: [],
      waveform: [], spectrogram: SpectrogramData(columns: 0, rows: 0, decibels: []),
      acousticFrames: AcousticFrameData(loudness: frames, pitch: []))
    let word = words[index]
    return WordExcerpt.range(of: word.start...word.end, words: words, result: result)
  }

  @Test("A word between two others plays exactly itself")
  func tight() {
    #expect(excerpt(1) == 2.335...2.54)
    #expect(excerpt(1, silent: 2.883...3.283) == 2.335...2.54)
    // Even a silent neighbor is another word.
    #expect(excerpt(1, silent: 0...4) == 2.335...2.54)
  }

  @Test("Room is added only on the side that was measured silent")
  func silence() {
    let works = excerpt(2, silent: 2.883...3.283)
    #expect(works.lowerBound == 2.54)
    #expect(works.upperBound > 3 && works.upperBound <= 2.883 + WordExcerpt.padding)
    let next = excerpt(3, silent: 2.883...3.283)
    #expect(next.lowerBound < 3.16 && next.lowerBound >= 3.283 - WordExcerpt.padding)
    #expect(next.upperBound == 3.4)
    // A sound right after the word ends the room there.
    #expect(excerpt(2, silent: 2.883...2.95).upperBound <= 2.95 + 0.001)
    #expect(excerpt(2, silent: 3...3.283).upperBound == 2.883)
  }
}
