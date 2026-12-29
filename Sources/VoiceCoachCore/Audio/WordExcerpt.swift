import Foundation

/// The part of a clip that plays when someone listens to one word.
public enum WordExcerpt {
  /// The most room before and after a word.
  static let padding = 0.15
  /// Half of the 40 ms each loudness value was measured over.
  private static let halfFrame = 0.02

  /// The word itself, with room around it only where the clip was measured to be silent. It never
  /// reaches into the word before or after.
  public static func range(
    of word: ClosedRange<Double>, words: [TranscriptWord], result: AnalysisResult
  ) -> ClosedRange<Double> {
    let threshold = activeSpeechThreshold(noiseFloorDBFS: result.metrics.noiseFloorDBFS)
    let frames = result.acousticFrames.loudness
    let earliest = max(
      0, word.lowerBound - padding,
      words.filter { $0.start < word.lowerBound }.map(\.end).max() ?? 0)
    let latest = min(
      result.metrics.duration, word.upperBound + padding,
      words.filter { $0.start > word.lowerBound }.map(\.start).min() ?? .infinity)

    // Every silent value next to the word proves the time it was measured over.
    var start = word.lowerBound
    for frame in frames.reversed() where frame.time + halfFrame <= word.lowerBound + 0.001 {
      guard start > earliest, frame.value < threshold else { break }
      start = max(earliest, min(start, frame.time - halfFrame))
    }
    var end = word.upperBound
    for frame in frames where frame.time - halfFrame >= word.upperBound - 0.001 {
      guard end < latest, frame.value < threshold else { break }
      end = min(latest, max(end, frame.time + halfFrame))
    }
    return start...end
  }
}
