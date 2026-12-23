import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// The single actionable coaching cue for the selected take.
struct OneTargetRetryCard: View {
  @EnvironmentObject private var model: AppModel

  let session: CoachingSession
  let take: PracticeSession

  private var isReference: Bool { session.isMimic }

  private func line(for plan: CoachingPlan) -> String {
    guard take.transcription != nil else {
      #if os(iOS)
        // The Mac app gives the reason in an alert when the take is saved.
        if let notice = model.transcriptionNotice { return notice }
      #endif
      return OneTargetRetryStrings.noTranscript
    }
    if isReference {
      if let evaluation = plan.retryEvaluation {
        if evaluation.verdict == .neutral {
          return OneTargetRetryStrings.neutralRetryLine(word: evaluation.target.word)
        }
        if evaluation.verdict == .unmeasured {
          return OneTargetRetryStrings.unmeasuredRetryLine(word: evaluation.target.word)
        }
        if evaluation.verdict == .otherWay || evaluation.verdict == .unreliable {
          return evaluation.cueCopy
        }
        return evaluation.verdictCopy ?? evaluation.cueCopy
      }
      guard let focus = plan.focus else {
        guard let reference = session.mimicReference?.take else {
          return OneTargetRetryStrings.noReferenceAlignment
        }
        guard
          CoachingPlanner.supportsEnglishWordCues(
            reference: reference, attempt: take,
            localeIdentifier: session.transcriptionLocaleIdentifier)
        else { return OneTargetRetryStrings.noNonEnglishWordCue }
        return MimicComparison.compare(reference: reference, attempt: take).correspondenceReliable
          ? OneTargetRetryStrings.noClearDifference : OneTargetRetryStrings.noReferenceAlignment
      }
      switch focus.kind {
      case .pitch: return OneTargetRetryStrings.pitchCue(word: focus.word)
      case .loudness: return OneTargetRetryStrings.loudnessCue(phrase: focus.word)
      case .timing: return OneTargetRetryStrings.timingCue(phrase: focus.word)
      }
    }
    return plan.plainTakeCue?.cueText ?? OneTargetRetryStrings.noLongPauses
  }

  var body: some View {
    let plan = model.coachingPlan(for: take, in: session)
    let focus = plan.focus
    let evaluation = plan.retryEvaluation
    let hasCue = take.transcription != nil && (isReference ? focus != nil : plan.plainTakeCue != nil)
    let focusPair: MimicWordPair? = {
      guard let focus, let reference = session.mimicReference?.take else { return nil }
      return MimicComparison.compare(reference: reference, attempt: take).pairs.first {
        $0.referenceIndex == focus.referenceWordIndex
      }
    }()
    Group {
      if model.skippedRetryCardTakeIDs.contains(take.id) {
        HStack(spacing: 4) {
          Text(OneTargetRetryStrings.skipped)
            .foregroundStyle(Studio.secondary)
          Text(OneTargetRetryStrings.skippedSeparator)
            .foregroundStyle(Studio.secondary)
          Button(OneTargetRetryStrings.show) { model.showRetryCard(for: take.id) }
            .buttonStyle(.plain)
            .foregroundStyle(Studio.accent)
        }
        .font(.callout)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
      } else if !model.dismissedRetryCardTakeIDs.contains(take.id) {
        VStack(alignment: .leading, spacing: 14) {
          Text(line(for: plan))
            .font(.body.weight(.medium))
            .foregroundStyle(Studio.ink)
            .fixedSize(horizontal: false, vertical: true)

          if hasCue {
            if isReference, let focus {
              WrappingRow(spacing: 8) {
                if let spans = evaluation?.neutralReplaySpans {
                  if session.takes.contains(where: { $0.id == spans.previousTakeID }) {
                    if let previous = spans.previous {
                      Button {
                        model.playPreviousFocusSegment(
                          takeID: spans.previousTakeID, range: previous)
                      } label: {
                        playLabel(OneTargetRetryStrings.previousTake)
                      }
                      .buttonStyle(.bordered)
                      .disabled(model.isRecording || model.isAnalyzing)
                    } else {
                      Button {} label: { playLabel(OneTargetRetryStrings.previousTake) }
                        .buttonStyle(.bordered)
                        .disabled(true)
                    }
                  }
                  if let current = spans.current {
                    replayChip(OneTargetRetryStrings.thisTake, word: focus.word,
                      source: .attempt, span: current, focusWordRange: current)
                  } else {
                    Button {} label: { playLabel(OneTargetRetryStrings.thisTake) }
                      .buttonStyle(.bordered)
                      .disabled(true)
                  }
                  replayChip(OneTargetRetryStrings.referenceChip, word: focus.word,
                    source: .reference, span: spans.reference, focusWordRange: spans.reference)
                } else {
                  if evaluation?.verdict != .notFound,
                    let currentRange = evaluation == nil
                      ? focus.takeRange : evaluation?.currentReplayRange {
                    replayChip(OneTargetRetryStrings.yourTake, word: focus.word,
                      source: .attempt, span: currentRange, focusWordRange: currentRange)
                  }
                  replayChip(OneTargetRetryStrings.referenceChip, word: focus.word, source: .reference,
                    span: focus.referenceRange,
                    focusWordRange: focusPair.map { $0.reference.start...$0.reference.end }
                      ?? focus.referenceRange)
                }
              }
              #if os(iOS)
                .font(.subheadline)
              #endif
            } else if let pause = plan.plainTakeCue {
              Button("Play") {
                model.playFocusSegment(
                  source: .attempt, range: pause.cueSpanRange,
                  focusWordRange: pause.pauseRange.upperBound...pause.cueSpanRange.upperBound)
              }
              .buttonStyle(.plain)
              .foregroundStyle(Studio.accent)
              .accessibilityLabel(OneTargetRetryStrings.playPauseBefore(word: pause.followingWord))
            }
          }

          #if os(macOS)
            HStack(spacing: 16) {
              mainButton(hasCue: hasCue, verdict: evaluation?.verdict)
              dismissButtons(hasCue: hasCue, verdict: evaluation?.verdict)
            }
          #else
            // The main action fills the card, so the others never squeeze it.
            mainButton(hasCue: hasCue, verdict: evaluation?.verdict)
              .buttonSizing(.flexible)
              .controlSize(.large)
            WrappingRow(spacing: 8) {
              dismissButtons(hasCue: hasCue, verdict: evaluation?.verdict)
            }
            .font(.subheadline)
          #endif
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .studioCard()
      }
    }
  }

  @ViewBuilder
  private func mainButton(hasCue: Bool, verdict: RetryVerdict?) -> some View {
    if isReference && hasCue && verdict != .closeEnough {
      Button(OneTargetRetryStrings.tryAgain) {
        model.tryAgain(take: take, in: session)
      }
      .studioGlassButton(prominent: true)
      .disabled(model.isRecording || model.isAnalyzing || model.isPlaying)
    } else if isReference {
      Button(OneTargetRetryStrings.replayBoth) { model.replayBoth() }
        .studioGlassButton(prominent: true)
        .disabled(model.isRecording || model.isAnalyzing)
    } else if !hasCue {
      Button(OneTargetRetryStrings.addReference) {
        model.useCurrentRecordingAsMimicReference()
      }
      .buttonStyle(.bordered)
      .disabled(model.isRecording || model.isAnalyzing)
    }
  }

  @ViewBuilder
  private func dismissButtons(hasCue: Bool, verdict: RetryVerdict?) -> some View {
    if hasCue && verdict != .closeEnough {
      Button(OneTargetRetryStrings.skip) { model.skipRetryCard(for: take.id) }
        .buttonStyle(.bordered)
      Button(OneTargetRetryStrings.thatWasOnPurpose) {
        model.dismissRetryCard(for: take.id)
      }
      .buttonStyle(.bordered)
    }
  }

  /// A play icon so these read as playback, not as tabs.
  private func playLabel(_ title: String) -> some View {
    Label(title, systemImage: "play.fill").lineLimit(1)
  }

  private func replayChip(
    _ title: String, word: String, source: MimicPlaybackSource, span: ClosedRange<Double>,
    focusWordRange: ClosedRange<Double>
  ) -> some View {
    Button {
      model.playFocusSegment(
        source: source, range: span, focusWordRange: focusWordRange)
    } label: {
      playLabel(title)
    }
    .buttonStyle(.bordered)
    .accessibilityLabel(source == .attempt
      ? OneTargetRetryStrings.playWordInYourTake(word)
      : OneTargetRetryStrings.playWordInClip(word))
    .disabled(model.isRecording || model.isAnalyzing)
  }
}
