import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// At most one useful thing about the selected take, with the sound to judge it by.
struct InsightCard: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let session: CoachingSession

  var body: some View {
    if let take = app.take {
      if app.canUndo(.check) { undoRow("Check skipped", button: "Undo check", .check) }
      if app.canUndo(.suggestion) { undoRow("Suggestion skipped", button: "Undo", .suggestion) }
      switch app.insight {
      case .result(let result): resultCard(result, take)
      case .check(let check): checkCard(check, take)
      case .suggestion(let suggestion): suggestionCard(suggestion, take)
      case .observation(let text, let range): observationCard(text, range, take)
      case .notice(let text): NoticeCard(symbol: "info.circle", title: nil, text: text)
      case nil: missingText(take)
      }
    }
  }

  private var reference: SoundClip? { session.mimicReference.map { SoundClip(reference: $0) } }

  private func undoRow(_ title: String, button: String, _ skip: Skippable) -> some View {
    HStack {
      Text(title).foregroundStyle(Studio.secondary)
      Spacer()
      TextButton(title: button, symbol: "arrow.uturn.backward") { app.undoSkip(skip) }
        .padding(.vertical, -6)
    }
    .card()
    .id(skip)
  }

  private func suggestionCard(_ suggestion: WordSuggestion, _ take: PracticeSession) -> some View {
    let name = "Take \(suggestion.takeNumber)"
    return VStack(alignment: .leading, spacing: 4) {
      Eyebrow("Next take")
      Text(suggestion.title).font(.title3.weight(.semibold))
      // The compact layout keeps the action and drops the explanation.
      if session.mimicReference?.take.transcription.map({ $0.words.count <= 14 }) ?? true {
        Text(suggestion.reason).font(.subheadline).foregroundStyle(Studio.secondary)
      }
      Spread {
        if let reference {
          SequenceButton(
            title: "Play “\(suggestion.word)”",
            spokenTitle: "Play “\(suggestion.word)”, reference, then \(name)",
            caption: "Reference → \(name)", id: "suggestion",
            items: [
              .word(suggestion.target.referenceRange, in: reference),
              .word(suggestion.target.takeRange, in: SoundClip(take: take, in: session)),
            ])
        }
        Spacer(minLength: 0)
        TextButton(title: "Skip suggestion") { app.skip(.suggestion) }
      }
    }
    .card()
  }

  private func checkCard(_ check: MimicHeardDifference, _ take: PracticeSession) -> some View {
    let clip = SoundClip(take: take, in: session)
    return VStack(alignment: .leading, spacing: 4) {
      Eyebrow("Check the transcript")
      Spread {
        Text("Reference · “\(PracticeWords.clean(check.reference.word))”")
        Text("\(clip.name) · “\(PracticeWords.clean(check.attempt.word))”")
          .padding(.leading, size.isAccessibilitySize ? 0 : 10)
      }
      .font(.headline)
      Text("The transcript may be wrong. Listen to check.").font(.subheadline)
        .foregroundStyle(Studio.secondary)
      Spread {
        if let reference {
          SequenceButton(
            title: "Reference, then \(clip.name)", id: "check",
            items: [
              .word(
                check.reference.start...max(check.reference.start, check.reference.end),
                in: reference),
              .word(check.attempt.start...max(check.attempt.start, check.attempt.end), in: clip),
            ])
        }
        Spacer(minLength: 0)
        TextButton(title: "Skip check") { app.skip(.check) }
      }
    }
    .card()
  }

  private func resultCard(_ result: RetryResult, _ take: PracticeSession) -> some View {
    let source = app.clip(result.sourceID)
    let clip = SoundClip(take: take, in: session)
    // A word is played only when it was found in both takes. Otherwise both play in full.
    let ranges = result.sourceRange.flatMap { from in result.takeRange.map { (from, $0) } }
    return VStack(alignment: .leading, spacing: 4) {
      Eyebrow("\(source?.name ?? "") → \(clip.name)")
        .accessibilityLabel("\(source?.name ?? ""), then \(clip.name)")
      Text(result.title).font(.title3.weight(.semibold))
      if let detail = result.detail {
        Text(detail).font(.subheadline).foregroundStyle(Studio.secondary)
      }
      Spread {
        if let source {
          SequenceButton(
            title: ranges == nil ? "Hear both full takes" : "Hear “\(result.word)”",
            spokenTitle: ranges == nil
              ? "Play \(source.name), then \(clip.name)"
              : "Play “\(result.word)”, \(source.name), then \(clip.name)",
            caption: "\(source.name) → \(clip.name)", id: "result",
            items: ranges.map { [.word($0.0, in: source), .word($0.1, in: clip)] }
              ?? [SoundItem(clip: source), SoundItem(clip: clip)])
        }
        Spacer(minLength: 0)
        if let reference {
          SequenceButton(
            title: "Reference word", spokenTitle: "Play “\(result.word)” in the reference",
            id: "result-reference", items: [.word(result.referenceRange, in: reference)])
        }
      }
    }
    .card()
  }

  private func observationCard(
    _ text: String, _ range: ClosedRange<Double>, _ take: PracticeSession
  ) -> some View {
    let clip = SoundClip(take: take, in: session)
    return VStack(alignment: .leading, spacing: 4) {
      Eyebrow(clip.name)
      Text(text).font(.headline)
      SequenceButton(
        title: "Play this part", id: "observation", items: [.word(range, in: clip)])
    }
    .card()
  }

  /// Without text in the take, words can't be compared. Says so once, with the way to fix it.
  @ViewBuilder
  private func missingText(_ take: PracticeSession) -> some View {
    if !session.hidesWords, take.transcription == nil,
      session.mimicReference?.take.transcription != nil
    {
      VStack(alignment: .leading, spacing: 4) {
        Text("No transcript for \(session.name(of: take.id))").font(.headline)
        Text("You can still listen and compare by ear.").font(.subheadline)
          .foregroundStyle(Studio.secondary)
        TranscribeButton(take: take, session: session)
      }
      .card()
    }
  }
}
