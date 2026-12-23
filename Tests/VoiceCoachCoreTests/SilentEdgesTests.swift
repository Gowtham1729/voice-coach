import Testing
import VoiceCoachCore

@Suite("Trimming silent edges")
struct SilentEdgesTests {
  /// 20 ms levels from `(seconds, level)` parts.
  private func range(_ parts: [(Double, Float)]) -> ClosedRange<Double>? {
    let peaks = parts.flatMap { seconds, level in
      [Float](repeating: level, count: Int((seconds / 0.02).rounded()))
    }
    return SilentEdges.speechRange(peaks: peaks, duration: Double(peaks.count) * 0.02)
  }

  @Test("Silence and the tap on Stop go, with room left around the speech")
  func cutsEdges() throws {
    let range = try #require(
      range([(2, 0.001), (1.5, 0.4), (0.5, 0.001), (1, 0.3), (1, 0.001), (0.04, 0.5), (0.2, 0.001)]))
    #expect(abs(range.lowerBound - 1.75) < 0.03)
    #expect(abs(range.upperBound - 5.25) < 0.03)
  }

  @Test("A quiet last word and its final consonant stay")
  func keepsQuietEnding() throws {
    let range = try #require(
      range([(1, 0.001), (1, 0.5), (0.3, 0.02), (0.12, 0.001), (0.04, 0.03), (2, 0.001)]))
    #expect(range.upperBound > 2.46)
  }

  @Test("A recording that is all speech, all noise or silent is left alone")
  func leavesOthers() {
    #expect(range([(2, 0.4)]) == nil)
    #expect(range([(3, 0.001)]) == nil)
    #expect(range([(0.4, 0.001), (0.3, 0.4)]) == nil)
  }
}
