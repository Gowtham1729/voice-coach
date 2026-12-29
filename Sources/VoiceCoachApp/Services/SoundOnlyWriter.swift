import AVFoundation

/// Writes captured sound to a mono file. The clip starts at the first sound, so time spent
/// finding something to play in another app is not part of it, and it ends at 90 seconds.
final class SoundOnlyWriter: @unchecked Sendable {
  static let maximumDuration: TimeInterval = 90
  /// The same near-silence floor as Mac audio capture.
  private static let silence: Float = 1e-4

  let url: URL
  /// The first sound was written, or the recording is full.
  private let onProgress: @Sendable () -> Void
  private let lock = NSLock()
  private var file: AVAudioFile?
  private var frames: AVAudioFramePosition = 0
  private var sampleRate = 48_000.0
  private var peak: Float = 0
  private var isOpen = true

  init(url: URL, onProgress: @escaping @Sendable () -> Void = {}) {
    self.url = url
    self.onProgress = onProgress
  }

  var heardAudio: Bool { lock.withLock { frames > 0 } }
  var duration: TimeInterval { lock.withLock { Double(frames) / sampleRate } }
  /// Peak of the latest buffer in dBFS.
  var level: Float { lock.withLock { isOpen && peak > Self.silence ? 20 * log10(peak) : -80 } }

  func append(_ buffer: AVAudioPCMBuffer) throws {
    let isMilestone = try lock.withLock {
      guard isOpen, let mono = Self.mono(buffer), let samples = mono.floatChannelData?[0] else {
        return false
      }
      peak = (0..<Int(mono.frameLength)).reduce(0) { max($0, abs(samples[$1])) }
      if file == nil {
        guard peak > Self.silence else { return false }
        sampleRate = mono.format.sampleRate
        file = try AVAudioFile(forWriting: url, settings: mono.format.settings)
      }
      let room = AVAudioFramePosition(Self.maximumDuration * sampleRate) - frames
      guard room > 0 else { return false }
      mono.frameLength = min(mono.frameLength, AVAudioFrameCount(room))
      try file?.write(from: mono)
      let isFirst = frames == 0
      frames += AVAudioFramePosition(mono.frameLength)
      return isFirst || AVAudioFramePosition(mono.frameLength) == room
    }
    if isMilestone { onProgress() }
  }

  /// Finishes the file. Sound that arrives later is ignored.
  func close() {
    lock.withLock {
      isOpen = false
      file = nil
    }
  }

  private static func mono(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
    let channels = Int(buffer.format.channelCount)
    guard buffer.frameLength > 0, channels > 0, let source = buffer.floatChannelData,
      let format = AVAudioFormat(
        standardFormatWithSampleRate: buffer.format.sampleRate, channels: 1),
      let mono = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: buffer.frameLength),
      let output = mono.floatChannelData?[0]
    else { return nil }
    mono.frameLength = buffer.frameLength
    let interleaved = buffer.format.isInterleaved
    for frame in 0..<Int(buffer.frameLength) {
      var sum: Float = 0
      for channel in 0..<channels {
        sum += interleaved ? source[0][frame * channels + channel] : source[channel][frame]
      }
      output[frame] = sum / Float(channels)
    }
    return mono
  }
}
