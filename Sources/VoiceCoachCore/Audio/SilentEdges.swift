import Foundation

/// Finds the part of a recording to keep: everything from the first to the last speech, with room
/// around it so quiet first and last sounds stay.
public enum SilentEdges {
  /// Length of one level in `speechRange`.
  static let step = 0.02
  private static let padding = 0.25
  private static let shortestResult = 1.0

  /// `peaks`: the highest level, 0 to 1, of each `duration / peaks.count` seconds.
  /// Nil means keep the recording as it is.
  public static func speechRange(peaks: [Float], duration: Double) -> ClosedRange<Double>? {
    guard duration > shortestResult, let loudest = peaks.max(), loudest > 0.003 else { return nil }
    let levels = peaks.map { 20 * log10(Double(max($0, 1e-5))) }
    let top = levels.max() ?? 0
    let room = levels.sorted()[levels.count / 20]
    // 35 dB under the loudest sound, or a little over a noisy room.
    let threshold = min(max(top - 35, room + 8), top - 15)
    let seconds = duration / Double(peaks.count)

    var sounds: [ClosedRange<Double>] = []
    for (index, level) in levels.enumerated() where level > threshold {
      let start = Double(index) * seconds
      let end = start + seconds
      if let last = sounds.last, start - last.upperBound < 0.05 {
        sounds[sounds.count - 1] = last.lowerBound...end
      } else {
        sounds.append(start...end)
      }
    }
    // A tap on Stop is a short click. A final "t" is short too, but it follows speech closely.
    let speech = sounds.filter { $0.upperBound - $0.lowerBound >= 0.1 }
    guard var start = speech.first?.lowerBound, var end = speech.last?.upperBound else {
      return nil
    }
    for sound in sounds where sound.lowerBound > end && sound.lowerBound - end < 0.3 {
      end = sound.upperBound
    }
    for sound in sounds.reversed() where sound.upperBound < start && start - sound.upperBound < 0.3 {
      start = sound.lowerBound
    }
    start = max(0, start - padding)
    end = min(duration, end + padding)
    let missing = max(0, shortestResult - (end - start))
    end = min(duration, end + missing)
    start = max(0, min(start, end - shortestResult))
    guard start + duration - end > 0.15 else { return nil }
    return start...end
  }
}
