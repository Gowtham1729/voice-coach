import AVFoundation
import Foundation
import Testing


#if os(iOS)
  @testable import Ichido
#else
  @testable import VoiceCoachApp
#endif

@Suite("Device audio clip")
struct SoundOnlyWriterTests {
  @Test("The clip starts at the first sound and stops at 90 seconds")
  func trimsAndCaps() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).wav")
    defer { try? FileManager.default.removeItem(at: url) }
    let reports = Counter()
    let writer = SoundOnlyWriter(url: url) { reports.add() }
    try writer.append(second(amplitude: 0))
    #expect(!writer.heardAudio)
    #expect(!FileManager.default.fileExists(atPath: url.path))

    try writer.append(second(amplitude: 0.5))
    try writer.append(second(amplitude: 0))
    #expect(writer.heardAudio)
    #expect(writer.duration == 2)
    #expect(reports.count == 1)

    for _ in 0..<95 { try writer.append(second(amplitude: 0.5)) }
    writer.close()
    try writer.append(second(amplitude: 0.5))
    // Once at the first sound and once when it is full, however much comes after.
    #expect(reports.count == 2)
    let file = try AVAudioFile(forReading: url)
    #expect(file.length == 90 * 48_000)
    #expect(file.fileFormat.channelCount == 1)
  }

  private func second(amplitude: Float) throws -> AVAudioPCMBuffer {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 48_000))
    buffer.frameLength = 48_000
    let channels = try #require(buffer.floatChannelData)
    for channel in 0..<2 {
      channels[channel].update(repeating: amplitude, count: 48_000)
    }
    return buffer
  }
}

private final class Counter: @unchecked Sendable {
  private let lock = NSLock()
  private var value = 0
  var count: Int { lock.withLock { value } }
  func add() { lock.withLock { value += 1 } }
}
