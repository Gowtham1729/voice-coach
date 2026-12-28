import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Opens Compare for one recording, or says why its words can't be compared. The words are matched
/// only when it is tapped, so a long list stays quick.
struct CompareButton: View {
  @Environment(AppState.self) private var app
  let id: UUID
  /// The small one belongs in a list and names its recording for VoiceOver.
  var isCompact = false
  @State private var problem: CompareProblem?

  var body: some View {
    Group {
      if isCompact {
        TextButton(title: "Compare", action: compare)
          .font(.subheadline)
          .fixedSize()
          .accessibilityLabel("Compare \(app.clip(id)?.name ?? "") with reference")
      } else {
        SoftButton(title: "Compare", symbol: "waveform", action: compare)
      }
    }
    .alert(
      "Can’t compare",
      isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } }),
      presenting: problem
    ) { _ in
      Button("OK") {}
    } message: {
      Text($0.message)
    }
  }

  private func compare() {
    problem = app.compareProblem(for: id)
    if problem == nil { app.path.append(.compare(id, word: suggestedWord)) }
  }

  private var suggestedWord: Int? {
    guard let take = app.recording(id), case .suggestion(let suggestion) = app.insight(for: take)
    else { return nil }
    return suggestion.target.referenceWordIndex
  }
}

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
      self = .noTimedWords(isReference ? "the reference" : name)
    case .tooManyWords: self = .tooManyWords
    case .lowCoverage: self = .fewMatches(name)
    case .clipping:
      self = .distorted(theirs.clippingPercent > ours.clippingPercent ? "the reference" : name)
    case .poorSnr: self = .noisy(theirs.snrDB < ours.snrDB ? "the reference" : name)
    }
  }

  var message: String {
    switch self {
    case .stoppedEarly: "This recording stopped early, so it isn’t compared."
    case .hiddenWords: "Words are hidden in this practice. Show them to compare."
    case .noTimedWords(let clip): "Compare needs timed words, and \(clip) has none."
    case .tooManyWords: "There are too many words to compare."
    case .fewMatches(let clip): "Too few words in \(clip) match the reference."
    case .distorted(let clip): "The sound of \(clip) is too distorted to compare."
    case .noisy(let clip): "There is too much background noise in \(clip) to compare."
    }
  }
}
