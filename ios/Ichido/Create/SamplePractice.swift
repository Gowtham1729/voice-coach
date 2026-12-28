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

  /// True only on the first launch, before anything was ever saved. The index stays after its last
  /// practice is deleted, so a deleted sample never comes back.
  var isNewLibrary: Bool {
    guard !libraryLoadFailed, sessions.isEmpty else { return false }
    let files = try? FileManager.default.contentsOfDirectory(atPath: storageLocation.path)
    // An unreadable folder isn't known to be new.
    guard let files, !files.contains(where: { $0.hasSuffix(".json") }) else { return false }
    return ["Sessions", "Drafts", "WorkingClips"].allSatisfy { name in
      let folder = storageLocation.appendingPathComponent(name)
      guard files.contains(name) else { return true }
      return (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.isEmpty == true
    }
  }

  /// Puts the sample in the library, untrimmed. It never holds up a recording that starts in the
  /// meantime. When it can't be made nothing is left behind, and the next launch tries again.
  func addSample() async {
    guard !libraryLoadFailed, samplePractice == nil,
      let bundled = Bundle.main.url(forResource: "Sample sentence", withExtension: "caf")
    else { return }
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
      sessions.append(
        CoachingSession(
          id: id, name: SamplePractice.text, mode: .mimic, prompt: "", keepsRecordings: true,
          mimicReference: MimicReference(
            sourceName: "Sample", take: take, sourceStart: 0,
            sourceEnd: result.metrics.duration),
          mimicStyle: .listenAndRepeat, mimicAttemptStyles: [:],
          transcriptionLocaleIdentifier: "en-US", state: state))
      do {
        try store.save(sessions, analysisTakeIDs: [take.id])
      } catch {
        sessions = previous
        throw error
      }
    } catch {
      try? store.deleteSessionData(sessionID: id)
    }
  }
}
