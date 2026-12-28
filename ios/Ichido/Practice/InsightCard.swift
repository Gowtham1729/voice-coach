import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// At most one useful thing about a recording, with the sound to judge it by.
struct InsightCard: View {
  @Environment(AppState.self) private var app
  let take: PracticeSession
  let session: CoachingSession

  var body: some View {
    if app.canUndo(.check, for: take) { undoRow("Check skipped", .check) }
    if app.canUndo(.suggestion, for: take) { undoRow("Suggestion skipped", .suggestion) }
    switch app.insight(for: take) {
    case .result(let result): resultCard(result)
    case .check(let check): checkCard(check)
    case .suggestion(let suggestion):
      suggestionCard(suggestion).onAppear { app.sawSuggestion(for: take.id) }
    case .observation(let text, let range): observationCard(text, range)
    case .notice(let text): NoticeCard(symbol: "info.circle", title: nil, text: text)
    case nil: EmptyView()
    }
  }

  private var clip: SoundClip { SoundClip(take: take, in: session) }
  private var reference: SoundClip? { session.mimicReference.map { SoundClip(reference: $0) } }

  private func undoRow(_ title: String, _ skip: Skippable) -> some View {
    HStack {
      Text(title).foregroundStyle(Studio.secondary)
      Spacer()
      TextButton(title: "Undo", symbol: "arrow.uturn.backward") { app.undoSkip(skip) }
        .padding(.vertical, -6)
    }
    .card()
  }

  private func suggestionCard(_ suggestion: WordSuggestion) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(suggestion.title).font(.title3.weight(.semibold))
      Text(suggestion.reason).font(.subheadline).foregroundStyle(Studio.secondary)
      Spread {
        if let reference {
          SequenceButton(
            title: "Compare “\(suggestion.word)”",
            spokenTitle: "Play “\(suggestion.word)”, reference, then \(clip.name)",
            id: "suggestion",
            items: [
              .word(suggestion.target.referenceRange, in: reference),
              .word(suggestion.target.takeRange, in: clip),
            ])
        }
        Spacer(minLength: 0)
        TextButton(title: "Skip suggestion") { app.skip(.suggestion, for: take) }
      }
    }
    .card()
  }

  private func checkCard(_ check: MimicHeardDifference) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Eyebrow("Check the transcript")
      Spread {
        Text("Reference · “\(PracticeWords.clean(check.reference.word))”")
        Text("\(clip.name) · “\(PracticeWords.clean(check.attempt.word))”")
      }
      .font(.headline)
      Text("The transcript may be wrong. Listen to check.").font(.subheadline)
        .foregroundStyle(Studio.secondary)
      Spread {
        if let reference {
          SequenceButton(
            title: "Compare the two words", spokenTitle: "Reference, then \(clip.name)",
            id: "check",
            items: [
              .word(
                check.reference.start...max(check.reference.start, check.reference.end),
                in: reference),
              .word(check.attempt.start...max(check.attempt.start, check.attempt.end), in: clip),
            ])
        }
        Spacer(minLength: 0)
        TextButton(title: "Skip check") { app.skip(.check, for: take) }
      }
    }
    .card()
  }

  private func resultCard(_ result: RetryResult) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Eyebrow("Recordings \(session.number(of: result.sourceID)) → \(session.number(of: take.id))")
        .accessibilityLabel("\(session.name(of: result.sourceID)), then \(clip.name)")
      Text(result.title).font(.title3.weight(.semibold))
      if let detail = result.detail {
        Text(detail).font(.subheadline).foregroundStyle(Studio.secondary)
      }
      // Only a word that was found in both recordings can be played.
      if let source = app.clip(result.sourceID), let from = result.sourceRange,
        let range = result.takeRange
      {
        SequenceButton(
          title: "Compare “\(result.word)”",
          spokenTitle: "Play “\(result.word)”, \(source.name), then \(clip.name)",
          id: "result", items: [.word(from, in: source), .word(range, in: clip)])
      }
    }
    .card()
  }

  private func observationCard(_ text: String, _ range: ClosedRange<Double>) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(text).font(.headline)
      SequenceButton(title: "Hear this part", id: "observation", items: [.word(range, in: clip)])
    }
    .card()
  }
}
