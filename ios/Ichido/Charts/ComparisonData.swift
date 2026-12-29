import Foundation
import VoiceCoachCore

/// One of the two clips a recording can be heard and read in.
enum Voice: Hashable { case reference, recording }

/// A reference and one take, word by word, ready to draw.
struct ComparisonData {
  struct Word: Identifiable, Equatable {
    /// Position in the reference sentence, from 0.
    let id: Int
    /// Position in the recording’s own transcript, from 0.
    let takeID: Int
    let text: String
    /// What the recording’s transcript says here. It can only be listened to when it differs.
    let takeText: String
    var isDifferent = false
    let reference: ClosedRange<Double>
    let take: ClosedRange<Double>
    let referenceEmphasis: Double?
    let takeEmphasis: Double?
    /// Typical pitch in semitones around the speaker’s own middle.
    let referencePitch: Double?
    let takePitch: Double?
    /// Silence before the next word in the reference and the take, when both words were matched.
    var pause: (reference: Double, take: Double)?

    func text(in voice: Voice) -> String { voice == .reference ? text : takeText }
    func token(in voice: Voice) -> Int { voice == .reference ? id : takeID }
    func range(in voice: Voice) -> ClosedRange<Double> { voice == .reference ? reference : take }

    var referenceLength: Double { reference.upperBound - reference.lowerBound }
    var takeLength: Double { take.upperBound - take.lowerBound }

    /// Round each displayed value before subtraction so the summaries agree with the bars.
    var lengthChange: Int {
      Int((takeLength * 1000).rounded()) - Int((referenceLength * 1000).rounded())
    }

    var emphasisChange: Int? {
      guard let referenceEmphasis, let takeEmphasis else { return nil }
      return Int(takeEmphasis.rounded()) - Int(referenceEmphasis.rounded())
    }

    static func == (left: Word, right: Word) -> Bool { left.id == right.id }
  }

  /// The words both clips say. Only these are measured against each other.
  let words: [Word]
  /// `words`, and the places where the two transcripts read differently, in order.
  let places: [Word]
  let alignment: MimicComparison

  func word(at time: Double, in voice: Voice) -> Word? {
    places.last { $0.range(in: voice).lowerBound <= time + 0.0001 } ?? places.first
  }

  func time(_ seconds: Double, from voice: Voice) -> Double {
    alignment.matchingTime(seconds, fromReference: voice == .reference)
  }

  /// A moment in this word that shows its pitch: near its middle, where both voices have one.
  func focus(of word: Word) -> Double {
    let middle = (word.reference.lowerBound + word.reference.upperBound) / 2
    let voiced = referencePitch.joined().filter { word.reference.contains($0.time) }.map(\.time)
    let take = takePitch.joined().map(\.time)
    let shared = voiced.filter { time in take.contains { abs($0 - time) < 0.02 } }
    return (shared.isEmpty ? voiced : shared).min { abs($0 - middle) < abs($1 - middle) } ?? middle
  }
  let referencePitch: [[TimePoint]]
  /// On the reference's timeline, so both lines are at the same word.
  let takePitch: [[TimePoint]]
  let pitchScale: PlotScale
  let duration: Double

  /// Nil when the words of the two recordings can't be matched reliably.
  init?(reference: PracticeSession, take: PracticeSession, comparison: MimicComparison) {
    guard comparison.correspondenceReliable else { return nil }
    alignment = comparison
    let pairs = comparison.pairs
    words = pairs.enumerated().map { index, pair in
      var word = Word(
        id: pair.referenceIndex, takeID: pair.attemptIndex, text: PracticeWords.clean(pair.word),
        takeText: PracticeWords.clean(pair.attempt.word),
        reference: Self.range(pair.reference), take: Self.range(pair.attempt),
        referenceEmphasis: pair.referenceEnergy, takeEmphasis: pair.attemptEnergy,
        referencePitch: pair.referencePitch, takePitch: pair.attemptPitch)
      if index + 1 < pairs.count {
        let next = pairs[index + 1]
        if next.referenceIndex == pair.referenceIndex + 1,
          next.attemptIndex == pair.attemptIndex + 1
        {
          word.pause = (
            max(0, next.reference.start - pair.reference.end),
            max(0, next.attempt.start - pair.attempt.end)
          )
        }
      }
      return word
    }
    let differences = comparison.heardDifferently.filter(\.isReplayable).map {
      Word(
        id: $0.referenceIndex, takeID: $0.attemptIndex,
        text: PracticeWords.clean($0.reference.word),
        takeText: PracticeWords.clean($0.attempt.word),
        isDifferent: true, reference: Self.range($0.reference), take: Self.range($0.attempt),
        referenceEmphasis: nil, takeEmphasis: nil, referencePitch: nil, takePitch: nil)
    }
    places = (words + differences).sorted { $0.id < $1.id }
    duration = reference.result.metrics.duration
    referencePitch = words.flatMap { Self.pitch(of: reference, in: $0.reference) { $0 } }
    takePitch = words.flatMap {
      Self.pitch(of: take, in: $0.take) { comparison.matchingTime($0, fromReference: false) }
    }
    let highest = (referencePitch + takePitch).joined().map { abs($0.value) }.max() ?? 0
    let limit = max(3, min(12, highest.rounded(.up)))
    pitchScale = PlotScale(low: -limit, high: limit, lines: 9)
  }

  private static func range(_ word: TranscriptWord) -> ClosedRange<Double> {
    word.start...max(word.start, word.end)
  }

  /// Semitones around the speaker's own middle pitch. The line breaks at a sudden jump, which a
  /// voice can't make, and keeps a wide glide whole.
  private static func pitch(
    of recording: PracticeSession, in range: ClosedRange<Double>, time: (Double) -> Double
  ) -> [[TimePoint]] {
    guard let center = recording.result.metrics.medianPitchHz, center > 0 else { return [] }
    let points = recording.result.acousticFrames.pitch
      .filter { range.contains($0.time) && $0.value > 0 }
      .map { TimePoint(time: $0.time, value: 12 * log2($0.value / center)) }
    return PlotLine.split(points, maxGap: 0.05) { abs($1 - $0) > 5 }
      .filter { $0.count > 1 }
      .map { $0.map { TimePoint(time: time($0.time), value: $0.value) } }
  }
}
