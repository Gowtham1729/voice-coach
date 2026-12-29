import VoiceCoachCore
import VoiceCoachSession

/// Why a recording and its reference can't be compared. It never repeats their words.
enum CompareProblem: Equatable {
  case stoppedEarly
  case hiddenWords
  /// The rest name the clip at fault, “the reference” or “Recording 2”.
  case noTimedWords(String)
  case tooManyWords
  case fewMatches(String)
  case distorted(String)
  case noisy(String)

  /// Nil when the words line up for certain.
  init?(
    _ status: MimicAlignmentStatus, reference: PracticeSession, take: PracticeSession, name: String
  ) {
    let ours = take.result.metrics
    let theirs = reference.result.metrics
    switch status {
    case .ok: return nil
    case .missingTranscript:
      let isReference = reference.transcription?.words.isEmpty ?? true
      self = .noTimedWords(isReference ? Self.reference : name)
    case .tooManyWords: self = .tooManyWords
    case .lowCoverage: self = .fewMatches(name)
    case .clipping:
      self = .distorted(theirs.clippingPercent > ours.clippingPercent ? Self.reference : name)
    case .poorSnr: self = .noisy(theirs.snrDB < ours.snrDB ? Self.reference : name)
    }
  }

  var message: String {
    switch self {
    case .stoppedEarly: "This recording stopped early, so it isn’t compared."
    case .hiddenWords: "Words are hidden. Show them in Practice to compare."
    case .noTimedWords(let clip): "Compare needs timed words, and \(clip) has none."
    case .tooManyWords: "There are too many words to compare."
    case .fewMatches(let clip): "Too few words in \(clip) match the reference."
    case .distorted(let clip):
      "The sound of \(clip) is too distorted to compare."
        + (clip == Self.reference ? "" : " Move back from the mic and try again.")
    case .noisy(let clip):
      "There is too much background noise in \(clip) to compare."
        + (clip == Self.reference ? "" : " Try a quieter spot.")
    }
  }

  private static let reference = "the reference"
}
