#if ICHIDO_SCENARIOS
  import Foundation
  import VoiceCoachCore
  import VoiceCoachSession

  /// Owns the temporary directory and ephemeral `UserDefaults` suite for one active scenario run.
  struct ScenarioEnvironment {
    let scenario: TestScenario
    let storageRoot: URL
    let userDefaults: UserDefaults
    let defaultsSuiteName: String
    let model: AppModel

    func tearDown() {
      userDefaults.removePersistentDomain(forName: defaultsSuiteName)
      try? FileManager.default.removeItem(at: storageRoot)
    }
  }

  /// Builds isolated fake libraries, preferences, and fake `AppDependencies` for every scenario.
  /// Never reads or writes the real `Application Support/VoiceCoach` folder or `.standard` defaults.
  @MainActor
  enum ScenarioFactory {
    /// Cached acoustic analyses keyed by "(duration)-(frequency)-(shortPauses)" so switching
    /// scenarios and building the 200-practice library stay fast.
    private static var analysisCache: [String: (samples: [Float], result: AnalysisResult)] = [:]

    static func makeEnvironment(for scenario: TestScenario) throws -> ScenarioEnvironment {
      let runID = UUID().uuidString
      let storageRoot = FileManager.default.temporaryDirectory
        .appendingPathComponent("IchidoScenarios", isDirectory: true)
        .appendingPathComponent("\(scenario.rawValue)-\(runID)", isDirectory: true)
      try FileManager.default.createDirectory(at: storageRoot, withIntermediateDirectories: true)

      let suiteName = "com.gowtham1729.ichido.scenario.\(runID)"
      guard let defaults = UserDefaults(suiteName: suiteName) else {
        throw CocoaError(.fileWriteUnknown)
      }
      defaults.removePersistentDomain(forName: suiteName)
      defaults.set(scenario != .firstLaunch, forKey: "ichido.welcomeSeen")
      defaults.set(true, forKey: "voiceCoach.confirmBeforeDelete")
      defaults.set(false, forKey: "voiceCoach.hideTranscriptSnippets")
      defaults.set(false, forKey: "voiceCoach.autoGenerateTitles")

      let realStore = try SessionStore(rootURL: storageRoot)
      let spec = try seed(scenario: scenario, store: realStore, root: storageRoot)

      let sessionStore: any SessionStoring =
        spec.failsOnSave ? FailingSaveSessionStore(wrapped: realStore) : realStore
      let dependencies = AppDependencies(
        recorder: spec.recorder,
        systemAudioCapture: NoSystemAudioCapture(),
        sessionStore: sessionStore,
        sessionChatResponder: LocalSessionChatResponder(),
        transcribe: spec.transcribe,
        soundComparison: NoSoundComparison(),
        microphoneAccess: spec.microphoneAccess,
        userDefaults: defaults
      )

      let model = AppModel(loadPersistedData: true, dependencies: dependencies)
      spec.open(model)

      return ScenarioEnvironment(
        scenario: scenario,
        storageRoot: storageRoot,
        userDefaults: defaults,
        defaultsSuiteName: suiteName,
        model: model
      )
    }

    // MARK: - Seeding

    @MainActor
    private struct ScenarioSpec {
      var recorder: any AudioRecording
      var microphoneAccess: MicrophoneAuthorization = .fixed(.authorized)
      var failsOnSave = false
      var transcribe:
        @Sendable (URL, TranscriptionEnginePreference, Locale?) async throws -> TranscriptionOutcome
      var open: @MainActor (AppModel) -> Void = { _ in }

      init() {
        recorder = ScenarioAudioRecorder()
        transcribe = ScenarioFactory.defaultTranscribe
      }
    }

    private nonisolated static let defaultTranscribe:
      @Sendable (URL, TranscriptionEnginePreference, Locale?) async throws -> TranscriptionOutcome =
        { _, _, _ in
          makeOutcome(
            text: "A steady pace gives each idea room to land.",
            duration: 1.5
          )
        }

    private static func seed(
      scenario: TestScenario, store: SessionStore, root: URL
    ) throws -> ScenarioSpec {
      var spec = ScenarioSpec()

      switch scenario {
      case .firstLaunch, .emptyLibrary:
        break

      case .practiceNoTakes:
        let session = try makeReferenceSession(
          store: store,
          name: "A confident answer",
          referenceText: "I really don’t think that’s a good idea.",
          sourceName: "Interview excerpt",
          takes: []
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.open = { model in
          model.resumeSession(session.id)
          model.mimicWorkspaceMode = .practice
        }

      case .oneTake:
        let session = try makePlainSession(
          store: store,
          name: "Morning warm-up",
          prompt: "",
          takeSpecs: [
            (
              text: "Today I will make the recommendation clear, calm, and easy to follow.",
              duration: 4.2, frequency: 164, hoursAgo: 1
            )
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.open = { model in model.resumeSession(session.id) }

      case .severalTakes:
        let session = try makePlainSession(
          store: store,
          name: "Opening pitch",
          prompt: "Explain the decision in one clear sentence and pause before the result.",
          takeSpecs: [
            (
              text: "We cut the steps in half so people finish their first practice faster.",
              duration: 3.8, frequency: 148, hoursAgo: 6
            ),
            (
              text: "We cut the steps in half so people can finish their first practice right away.",
              duration: 4.1, frequency: 156, hoursAgo: 4
            ),
            (
              text: "We simplified the start so anyone can hear their own voice in seconds.",
              duration: 4.3, frequency: 164, hoursAgo: 2
            ),
            (
              text: "We simplified the start, and now anyone hears their own voice in seconds.",
              duration: 4.5, frequency: 171, hoursAgo: 0
            ),
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.open = { model in model.resumeSession(session.id) }

      case .referenceWithTakes:
        let session = try makeReferenceSession(
          store: store,
          name: "A confident answer",
          referenceText: "I really don’t think that’s a good idea.",
          sourceName: "Interview excerpt",
          takes: [
            (text: "I really don’t think that’s a good idea.", duration: 4.3, frequency: 150, hoursAgo: 3),
            (text: "I really don’t think that’s a good idea.", duration: 4.0, frequency: 158, hoursAgo: 2),
            // One word heard differently so Compare also exercises the "We heard" difference row.
            (text: "I really don’t sink that’s a good idea.", duration: 3.9, frequency: 166, hoursAgo: 1),
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.open = { model in
          model.resumeSession(session.id)
          model.mimicWorkspaceMode = .compare
        }

      case .largeLibrary:
        let sessions = try makeLargeLibrary(store: store, root: root, count: 200)
        try store.save(sessions, analysisTakeIDs: nil)

      case .longText:
        let longTranscript = [
          "When you present a complicated idea to a room that only has five minutes, the hardest part is deciding what to leave out so the one point that matters actually stays with people after the meeting ends.",
          "Start by naming the problem in plain words rather than warming up with three slides of background history that everyone already remembers.",
          "Then slow down slightly on the turning point, give the key number a brief pause of its own, and finish with the exact next step you want the team to approve today.",
          "If a sentence feels breathless when you read it aloud, split it into two shorter ones until your voice sounds unhurried, steady, and natural from the first word to the last.",
          "Record one more take right away while the rhythm is still fresh, listen back for the single phrase that rushed ahead, and let that phrase carry the weight of the whole explanation.",
        ].joined(separator: " ")
        let primary = try makePlainSession(
          store: store,
          name:
            "Quarterly Architecture & Customer Reliability Review — Executive Summary Opening Statement (Draft 4)",
          prompt:
            "Deliver the entire opening statement without rushing the turning point, keeping each clause distinct and letting the closing recommendation land cleanly.",
          takeSpecs: [
            (text: longTranscript, duration: 14.0, frequency: 162, hoursAgo: 0)
          ]
        )
        let secondary = try makePlainSession(
          store: store,
          name:
            "Multilingual Pronunciation Check: Donaudampfschifffahrtsgesellschaftskapitän & International Conference Welcome Remarks",
          prompt: "",
          takeSpecs: [
            (
              text: "Welcome everyone joining from Tokyo, Zurich, Toronto, and Bengaluru today.",
              duration: 3.6, frequency: 168, hoursAgo: 5
            )
          ]
        )
        try store.save([primary, secondary], analysisTakeIDs: nil)
        spec.open = { model in model.resumeSession(primary.id) }

      case .microphoneDenied:
        let session = try makePlainSession(
          store: store,
          name: "Quick check",
          prompt: "",
          takeSpecs: [
            (text: "Tap Record take to test denied microphone access.", duration: 3.0, frequency: 160, hoursAgo: 1)
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.microphoneAccess = .fixed(.denied)
        spec.open = { model in model.resumeSession(session.id) }

      case .noSpeech:
        let session = try makePlainSession(
          store: store,
          name: "Silent room check",
          prompt: "",
          takeSpecs: [
            (text: "Record and stop to trigger the no-speech save rejection.", duration: 3.0, frequency: 160, hoursAgo: 1)
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.transcribe = { _, _, _ in
          throw TranscriptionError.noSpeechRecognized
        }
        spec.open = { model in model.resumeSession(session.id) }

      case .transcriptionFailed:
        let session = try makePlainSession(
          store: store,
          name: "Offline practice",
          prompt: "",
          takeSpecs: [
            (text: "Record and stop to save audio when transcription fails.", duration: 3.0, frequency: 160, hoursAgo: 1)
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.transcribe = { _, _, _ in
          throw TranscriptionError.recognitionFailed(
            "Speech recognition isn’t available right now.")
        }
        spec.open = { model in model.resumeSession(session.id) }

      case .storageFull:
        let session = try makeReferenceSession(
          store: store,
          name: "Save retry check",
          referenceText: "Let’s keep the opening clear and unhurried.",
          sourceName: "Studio clip",
          takes: [
            (text: "Let’s keep the opening clear and unhurried.", duration: 3.2, frequency: 160, hoursAgo: 2)
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.failsOnSave = true
        spec.open = { model in
          model.resumeSession(session.id)
          model.mimicWorkspaceMode = .practice
        }

      case .interruption:
        let session = try makePlainSession(
          store: store,
          name: "Interruption check",
          prompt: "",
          takeSpecs: [
            (text: "Tap Record take to simulate an incoming call.", duration: 3.0, frequency: 160, hoursAgo: 1)
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        spec.recorder = ScenarioAudioRecorder(recordingDuration: 1.4, interruptAfter: 1.1)
        spec.transcribe = { _, _, _ in
          // Brief pause so the real "Recording interrupted. Saving…" toast is readable before save completes.
          try? await Task.sleep(for: .milliseconds(700))
          return makeOutcome(
            text: "Recorded right before the call came in.",
            duration: 1.4
          )
        }
        spec.open = { model in model.resumeSession(session.id) }

      case .missingAudio:
        let session = try makeReferenceSession(
          store: store,
          name: "Missing clip",
          referenceText: "Good morning, thanks for making time today.",
          sourceName: "Meeting intro",
          takes: [
            (text: "Good morning, thanks for making time today.", duration: 3.2, frequency: 162, hoursAgo: 2)
          ]
        )
        try store.save([session], analysisTakeIDs: nil)
        // Delete both WAV files while leaving index + analysis JSON intact.
        if let refURL = session.mimicReference?.take.audioURL {
          try? FileManager.default.removeItem(at: refURL)
        }
        for take in session.takes {
          try? FileManager.default.removeItem(at: take.audioURL)
        }
        spec.open = { model in
          model.resumeSession(session.id)
          model.mimicWorkspaceMode = .practice
        }

      case .damagedLibrary:
        let libraryURL = root.appendingPathComponent("session-library.json")
        try Data("{ \"schemaVersion\": 3, \"sessions\": [ corrupted".utf8).write(
          to: libraryURL, options: .atomic)
      }

      return spec
    }

    // MARK: - Helpers

    private static func cachedAnalysis(
      duration: Double, frequency: Double, shortPauses: Bool = false
    ) -> (samples: [Float], result: AnalysisResult) {
      let key = "\(String(format: "%.1f", duration))-\(Int(frequency))-\(shortPauses)"
      if let cached = analysisCache[key] { return cached }
      let samples = ScenarioAudioGenerator.samples(
        duration: duration, baseFrequency: frequency, shortPauses: shortPauses)
      let result = AudioAnalyzer().analyze(
        samples: samples, sampleRate: ScenarioAudioGenerator.sampleRate)
      let entry = (samples, result)
      analysisCache[key] = entry
      return entry
    }

    private nonisolated static func makeTranscription(text: String, duration: Double)
      -> TranscriptionResult
    {
      let tokens = text.split(whereSeparator: \.isWhitespace).map(String.init)
      let usable = max(duration - 0.3, 0.2)
      let step = usable / Double(max(tokens.count, 1))
      let words = tokens.enumerated().map { index, token in
        let start = 0.15 + Double(index) * step
        let end = min(duration - 0.05, start + max(0.05, step * 0.85))
        return TranscriptWord(word: token, start: start, end: end)
      }
      return TranscriptionResult(
        text: text, words: words, localeIdentifier: "en_US", engine: .system)
    }

    private nonisolated static func makeOutcome(text: String, duration: Double)
      -> TranscriptionOutcome
    {
      TranscriptionOutcome(result: makeTranscription(text: text, duration: duration), engine: .system)
    }

    private static func makeTake(
      url: URL,
      text: String,
      duration: Double,
      frequency: Double,
      date: Date,
      source: TakeSource = .recorded,
      shortPauses: Bool = false,
      masterWAV: URL? = nil
    ) throws -> PracticeSession {
      let (samples, result) = cachedAnalysis(
        duration: duration, frequency: frequency, shortPauses: shortPauses)
      if let masterWAV {
        try FileManager.default.createDirectory(
          at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path) {
          try FileManager.default.copyItem(at: masterWAV, to: url)
        }
      } else {
        try ScenarioAudioGenerator.writeWAV(samples: samples, to: url)
      }
      let transcription = makeTranscription(text: text, duration: duration)
      let words = WordAcousticAnalyzer().analyze(transcription: transcription, result: result)
      return PracticeSession(
        id: UUID(),
        createdAt: date,
        audioURL: url,
        source: source,
        result: result,
        transcription: transcription,
        words: words
      )
    }

    private static func makePlainSession(
      store: SessionStore,
      name: String,
      prompt: String,
      takeSpecs: [(text: String, duration: Double, frequency: Double, hoursAgo: Int)]
    ) throws -> CoachingSession {
      let sessionID = UUID()
      let now = Date()
      var takes: [PracticeSession] = []
      for item in takeSpecs {
        let takeID = UUID()
        let url = try store.recordingURL(sessionID: sessionID, takeID: takeID)
        let date = now.addingTimeInterval(-Double(item.hoursAgo) * 3600)
        let take = try makeTake(
          url: url, text: item.text, duration: item.duration, frequency: item.frequency, date: date)
        takes.append(
          PracticeSession(
            id: takeID, createdAt: take.createdAt, audioURL: url, source: take.source,
            result: take.result, transcription: take.transcription, words: take.words))
      }
      let created = takes.first?.createdAt ?? now
      let updated = takes.last?.createdAt ?? now
      return CoachingSession(
        id: sessionID,
        name: name,
        createdAt: created,
        updatedAt: updated,
        mode: .general,
        prompt: prompt,
        keepsRecordings: true,
        takes: takes,
        transcriptionLocaleIdentifier: "en_US"
      )
    }

    private static func makeReferenceSession(
      store: SessionStore,
      name: String,
      referenceText: String,
      sourceName: String,
      takes takeSpecs: [(text: String, duration: Double, frequency: Double, hoursAgo: Int)]
    ) throws -> CoachingSession {
      let sessionID = UUID()
      let now = Date()
      let refURL = try store.referenceURL(sessionID: sessionID)
      let refTake = try makeTake(
        url: refURL, text: referenceText, duration: 4.0, frequency: 170,
        date: now.addingTimeInterval(-8 * 3600), source: .importedAudio, shortPauses: true)

      var takes: [PracticeSession] = []
      var attemptStyles: [UUID: MimicStyle] = [:]
      for item in takeSpecs {
        let takeID = UUID()
        let url = try store.recordingURL(sessionID: sessionID, takeID: takeID)
        let date = now.addingTimeInterval(-Double(item.hoursAgo) * 3600)
        let generated = try makeTake(
          url: url, text: item.text, duration: item.duration, frequency: item.frequency,
          date: date, shortPauses: true)
        takes.append(
          PracticeSession(
            id: takeID, createdAt: generated.createdAt, audioURL: url, source: .recorded,
            result: generated.result, transcription: generated.transcription, words: generated.words
          ))
        attemptStyles[takeID] = .listenAndRepeat
      }

      return CoachingSession(
        id: sessionID,
        name: name,
        createdAt: refTake.createdAt,
        updatedAt: takes.last?.createdAt ?? refTake.createdAt,
        mode: .mimic,
        prompt: "",
        keepsRecordings: true,
        takes: takes,
        mimicReference: MimicReference(
          sourceName: sourceName, take: refTake, sourceStart: 0, sourceEnd: 4.0),
        mimicStyle: .listenAndRepeat,
        mimicAttemptStyles: attemptStyles.isEmpty ? nil : attemptStyles,
        transcriptionLocaleIdentifier: "en_US"
      )
    }

    private static func makeLargeLibrary(
      store: SessionStore, root: URL, count: Int
    ) throws -> [CoachingSession] {
      let topics = [
        "Team stand-up update", "Customer call opener", "Pronunciation warm-up",
        "Keynote transition", "Coffee shop request", "Design critique summary",
        "Interview follow-up", "Weekly demo intro", "Podcast sign-off", "Pacing drill",
      ]
      let phrases = [
        "Let’s walk through the changes we shipped this week.",
        "Could I get a medium oat latte to go, please?",
        "The biggest win was cutting startup time in half.",
        "Before we jump into details, here is the one takeaway.",
        "Thanks for listening; let me know what stands out.",
      ]

      // Generate one compact master WAV and clone it via APFS copy-on-write so 200 practices stay
      // fast to build and remain playable.
      let masterWAV = root.appendingPathComponent("_master.wav")
      let (samples, result) = cachedAnalysis(duration: 1.4, frequency: 162, shortPauses: true)
      try ScenarioAudioGenerator.writeWAV(samples: samples, to: masterWAV)
      defer { try? FileManager.default.removeItem(at: masterWAV) }

      let now = Date()
      var sessions: [CoachingSession] = []
      sessions.reserveCapacity(count)

      for index in 0..<count {
        let sessionID = UUID()
        let ageHours = index < 4 ? index * 2 : 12 + index * 14
        let date = now.addingTimeInterval(-Double(ageHours) * 3600)
        let title = "\(topics[index % topics.count]) #\(index + 1)"
        let phrase = phrases[index % phrases.count]
        let isMimic = index % 4 == 0
        let isArchived = index >= count - 15
        let transcription = makeTranscription(text: phrase, duration: 1.4)
        let words = WordAcousticAnalyzer().analyze(transcription: transcription, result: result)

        let takeID = UUID()
        let takeURL = try store.recordingURL(sessionID: sessionID, takeID: takeID)
        try FileManager.default.copyItem(at: masterWAV, to: takeURL)
        let take = PracticeSession(
          id: takeID, createdAt: date, audioURL: takeURL, source: .recorded,
          result: result, transcription: transcription, words: words)

        if isMimic {
          let refURL = try store.referenceURL(sessionID: sessionID)
          try FileManager.default.copyItem(at: masterWAV, to: refURL)
          let refTake = PracticeSession(
            id: UUID(), createdAt: date.addingTimeInterval(-600), audioURL: refURL,
            source: .importedAudio, result: result, transcription: transcription, words: words)
          sessions.append(
            CoachingSession(
              id: sessionID,
              name: title,
              createdAt: refTake.createdAt,
              updatedAt: date,
              mode: .mimic,
              prompt: "",
              keepsRecordings: true,
              takes: [take],
              mimicReference: MimicReference(
                sourceName: "Clip \(index + 1)", take: refTake, sourceStart: 0, sourceEnd: 1.4),
              mimicStyle: .listenAndRepeat,
              mimicAttemptStyles: [takeID: .listenAndRepeat],
              transcriptionLocaleIdentifier: "en_US",
              archived: isArchived
            ))
        } else {
          sessions.append(
            CoachingSession(
              id: sessionID,
              name: title,
              createdAt: date,
              updatedAt: date,
              mode: .general,
              prompt: index % 3 == 0 ? phrase : "",
              keepsRecordings: true,
              takes: [take],
              transcriptionLocaleIdentifier: "en_US",
              archived: isArchived
            ))
        }
      }
      return sessions
    }
  }
#endif
