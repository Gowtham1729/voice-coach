import Foundation
import VoiceCoachCore
import VoiceCoachSession

/// The bundled sentence. Its words are known, so it opens with text on every iPhone, before any
/// speech model is downloaded.
enum SamplePractice {
  static let id = "sample-review-friday"
  static let text = "The review can move to Friday."

  static var transcription: TranscriptionResult {
    TranscriptionResult(text: text, words: words, localeIdentifier: "en-US")
  }

  private static let words: [TranscriptWord] = [
    TranscriptWord(word: "The", start: 0, end: 0.30),
    TranscriptWord(word: "review", start: 0.30, end: 0.66),
    TranscriptWord(word: "can", start: 0.66, end: 0.96),
    TranscriptWord(word: "move", start: 0.96, end: 1.14),
    TranscriptWord(word: "to", start: 1.14, end: 1.32),
    TranscriptWord(word: "Friday.", start: 1.32, end: 1.98),
  ]
}

extension AppModel {
  /// The practice made from the sample earlier, also when it is hidden or archived.
  var samplePractice: CoachingSession? {
    sessions.first { $0.state?.sampleID == SamplePractice.id }
  }

  /// Opens the sample silently and untrimmed. Returns nil, with an error, when it can't be made.
  func openSample() async -> UUID? {
    if let existing = samplePractice { return existing.id }
    guard canRecordTake, requireWritableLibrary(),
      let bundled = Bundle.main.url(forResource: "Sample sentence", withExtension: "caf")
    else { return nil }
    isAnalyzing = true
    defer { isAnalyzing = false }
    let id = UUID()
    do {
      let url = try store.referenceURL(sessionID: id)
      try await AudioImportService.prepareAudio(from: bundled, to: url)
      let result = try await Task.detached(priority: .userInitiated) {
        try AudioAnalyzer().analyze(url: url)
      }.value
      let transcription = SamplePractice.transcription
      let take = PracticeSession(
        audioURL: url, source: .importedAudio, result: result, transcription: transcription,
        words: WordAcousticAnalyzer().analyze(transcription: transcription, result: result))
      var state = PracticeState()
      state.start = .direct
      state.sampleID = SamplePractice.id
      let previous = sessions
      sessions.insert(
        CoachingSession(
          id: id, name: SamplePractice.text, mode: .mimic, prompt: "", keepsRecordings: true,
          mimicReference: MimicReference(
            sourceName: "Sample", take: take, sourceStart: 0,
            sourceEnd: result.metrics.duration),
          mimicStyle: .listenAndRepeat, mimicAttemptStyles: [:],
          transcriptionLocaleIdentifier: "en-US", state: state), at: 0)
      guard persist(analysisTakeIDs: [take.id]) else {
        sessions = previous
        try? store.deleteSessionData(sessionID: id)
        return nil
      }
      return id
    } catch {
      try? store.deleteSessionData(sessionID: id)
      presentError(
        title: "Couldn’t open the sample", message: "Check the space left on this iPhone.")
      return nil
    }
  }
}
