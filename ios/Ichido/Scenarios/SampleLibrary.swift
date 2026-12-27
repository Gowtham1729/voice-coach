#if ICHIDO_SCENARIOS
  import AVFoundation
  import VoiceCoachCore
  import VoiceCoachSession

  /// Made-up practices. Their sound is generated here (tones shaped like words), and analysed by
  /// the real code, so the charts and suggestions behave as they would for a voice.
  @MainActor
  enum SampleLibrary {
    private struct Word {
      var text: String
      var duration: Double
      var pitch: Double
      var gain: Double
    }

    private static let sampleRate = 16_000.0

    static func write(to folder: URL) throws {
      let store = try SessionStore(rootURL: folder)
      let review = "We can move the review to Thursday."
      // The takes end lower than the reference, which earns a suggestion on “Thursday.”
      let sessions = [
        try practice(
          store, name: "Moving the review", reference: line(review),
          takes: [line(review, lastPitch: 128), line(review, lastPitch: 132)], hoursAgo: 1),
        try practice(
          store, name: "Ordering coffee",
          reference: line("Could I get an oat latte to go, please?"), takes: [], hoursAgo: 3),
        try practice(
          store, name: "Au café", locale: "fr_FR",
          reference: line("Je voudrais un café et un croissant, s’il vous plaît."),
          takes: [line("Je voudrais un café et un croissant, s’il vous plaît.", lastPitch: 150)],
          hoursAgo: 26),
        try practice(
          store, name: "Opening statement for the quarterly review", reference: nil,
          takes: [
            line(
              """
              When you explain a complicated idea in five minutes, the hardest part is deciding \
              what to leave out. Start by naming the problem in plain words. Then slow down on \
              the turning point, give the key number a pause of its own, and finish with the \
              next step you want the team to approve today.
              """)
          ], hoursAgo: 50),
      ]
      try store.save(sessions, analysisTakeIDs: nil)
    }

    private static func line(_ text: String, lastPitch: Double? = nil) -> [Word] {
      let shape: [(Double, Double, Double)] = [
        (0.24, 162, 0.25), (0.24, 164, 0.25), (0.34, 170, 0.30), (0.20, 160, 0.22),
        (0.44, 174, 0.32), (0.20, 162, 0.22), (0.54, 186, 0.36),
      ]
      var words = text.split(whereSeparator: \.isWhitespace).enumerated().map { index, word in
        let (duration, pitch, gain) = shape[index % shape.count]
        return Word(text: String(word), duration: duration, pitch: pitch, gain: gain)
      }
      if let lastPitch { words[words.count - 1].pitch = lastPitch }
      return words
    }

    private static func practice(
      _ store: SessionStore, name: String, locale: String = "en_US",
      reference: [Word]?, takes: [[Word]], hoursAgo: Double
    ) throws -> CoachingSession {
      let id = UUID()
      let updated = Date.now.addingTimeInterval(-hoursAgo * 3600)
      let referenceTake = try reference.map {
        try take(
          $0, at: store.referenceURL(sessionID: id), locale: locale,
          date: updated.addingTimeInterval(-3600), source: .importedAudio)
      }
      let recorded = try takes.enumerated().map { index, words in
        let takeID = UUID()
        return try take(
          words, id: takeID, at: store.recordingURL(sessionID: id, takeID: takeID), locale: locale,
          date: updated.addingTimeInterval(Double(index + 1 - takes.count) * 600),
          source: .recorded)
      }
      var session = CoachingSession(
        id: id,
        name: name,
        createdAt: referenceTake?.createdAt ?? updated,
        updatedAt: updated,
        mode: referenceTake == nil ? .general : .mimic,
        prompt: "",
        keepsRecordings: true,
        takes: recorded,
        mimicReference: referenceTake.map {
          MimicReference(
            sourceName: "Sample clip", take: $0, sourceStart: 0,
            sourceEnd: $0.result.metrics.duration)
        },
        transcriptionLocaleIdentifier: locale
      )
      session.assignTakeNumbers()
      return session
    }

    private static func take(
      _ words: [Word], id: UUID = UUID(), at url: URL, locale: String, date: Date,
      source: TakeSource
    ) throws -> PracticeSession {
      let pause = 0.08
      var timed: [TranscriptWord] = []
      var time = 0.14
      for word in words {
        timed.append(
          TranscriptWord(word: word.text, start: time, end: time + word.duration, confidence: 0.96))
        time += word.duration + pause
      }
      var samples = [Float](repeating: 0.0001, count: Int((time + 0.14) * sampleRate))
      for (word, timing) in zip(words, timed) {
        let range = Int(timing.start * sampleRate)..<Int(timing.end * sampleRate)
        var phase = 0.0
        for index in range {
          let progress = Double(index - range.lowerBound) / Double(range.count)
          let envelope = min(1, progress / 0.12) * min(1, (1 - progress) / 0.14)
          phase += 2 * .pi * word.pitch * (1 + 0.025 * sin(.pi * progress)) / sampleRate
          let tone =
            sin(phase) + 0.4 * sin(2 * phase) + 0.2 * sin(3 * phase) + 0.08 * sin(4 * phase)
          samples[index] = Float(word.gain * envelope * tone / 1.68)
        }
      }
      try writeWAV(samples, to: url)

      let result = AudioAnalyzer().analyze(samples: samples, sampleRate: sampleRate)
      let transcription = TranscriptionResult(
        text: words.map(\.text).joined(separator: " "), words: timed, localeIdentifier: locale,
        engine: .system)
      return PracticeSession(
        id: id,
        createdAt: date,
        audioURL: url,
        source: source,
        result: result,
        transcription: transcription,
        words: WordAcousticAnalyzer().analyze(transcription: transcription, result: result)
      )
    }

    private static func writeWAV(_ samples: [Float], to url: URL) throws {
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
        let buffer = AVAudioPCMBuffer(
          pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
        let channel = buffer.floatChannelData?[0]
      else { throw CocoaError(.fileWriteUnknown) }
      buffer.frameLength = AVAudioFrameCount(samples.count)
      channel.update(from: samples, count: samples.count)
      try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
    }
  }
#endif
