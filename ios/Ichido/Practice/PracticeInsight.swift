import Foundation
import VoiceCoachCore
import VoiceCoachSession

/// One word in one direction, taken from a take that can be trusted.
struct WordSuggestion: Equatable {
  let target: TargetFocus
  /// Take minus reference, in semitones or dB. Its sign decides "more" or "less".
  let difference: Double
  let takeNumber: Int

  var word: String { PracticeWords.clean(target.word) }

  var title: String {
    switch (target.kind, difference < 0) {
    case (.pitch, true): "Raise your pitch a little on “\(word)”."
    case (.pitch, false): "Lower your pitch a little on “\(word)”."
    case (_, true): "Emphasize “\(word)” a little more."
    case (_, false): "Say “\(word)” a little more softly."
    }
  }

  var reason: String {
    switch (target.kind, difference < 0) {
    case (.pitch, true):
      "For your voice, it was lower in Recording \(takeNumber) than in the reference."
    case (.pitch, false):
      "For your voice, it was higher in Recording \(takeNumber) than in the reference."
    // Measured against the rest of each clip, so the volume of the whole take doesn't matter.
    case (_, true): "Next to your other words, it was quieter than in the reference."
    case (_, false): "Next to your other words, it was louder than in the reference."
    }
  }
}

/// What changed between the take a suggestion came from and the take that followed it.
struct RetryResult: Equatable {
  let title: String
  let detail: String?
  let sourceID: UUID
  let word: String
  let referenceRange: ClosedRange<Double>
  let sourceRange: ClosedRange<Double>?
  let takeRange: ClosedRange<Double>?
}

/// The one thing the details of a recording show about it.
enum PracticeInsight: Equatable {
  case result(RetryResult)
  case check(MimicHeardDifference)
  case suggestion(WordSuggestion)
  /// Something true about a take with no reference, with the part to listen to.
  case observation(String, ClosedRange<Double>)
  /// Why nothing more can be said, when the person can do something about it.
  case notice(String)
}

/// Picks the first case that has enough evidence. Weak evidence leaves the space empty.
enum InsightPicker {
  static func insight(
    for take: PracticeSession, in session: CoachingSession, skipsCheck: Bool = false,
    skipsSuggestion: Bool = false
  ) -> PracticeInsight? {
    guard !session.isPartial(take.id) else { return nil }

    // Clipping or noise makes any judgment about this take doubtful, a retry result included.
    if let notice = CoachingPlanner.recording(current: take.result.metrics).notice {
      return .notice(notice)
    }
    // Any word-level feedback would give the hidden sentence away.
    guard !session.hidesWords else { return nil }
    guard let reference = session.mimicReference?.take else { return plain(take) }
    if let result = result(for: take, in: session, reference: reference) {
      return .result(result)
    }
    // Recordings from Speak Along, in an earlier version, don't fit advice for speaking alone.
    guard style(of: take, in: session) == PracticeStart.direct.style else { return nil }
    let comparison = MimicComparison.compare(reference: reference, attempt: take)
    guard comparison.correspondenceReliable else { return nil }
    if !skipsCheck, let check = comparison.heardDifferently.first(where: isReplayable) {
      return .check(check)
    }
    if skipsSuggestion { return nil }
    return suggestion(for: take, in: session, reference: reference, comparison: comparison)
      .map { .suggestion($0) }
  }

  private static func style(of take: PracticeSession, in session: CoachingSession) -> MimicStyle {
    session.mimicAttemptStyles?[take.id] ?? session.mimicStyle ?? .listenAndRepeat
  }

  /// The two readings are only worth comparing when both can be played.
  private static func isReplayable(_ difference: MimicHeardDifference) -> Bool {
    [difference.reference, difference.attempt].allSatisfy {
      $0.end - $0.start >= 0.08 && CoachingPlanner.isConfidenceAcceptable($0)
    }
  }

  private static func plain(_ take: PracticeSession) -> PracticeInsight? {
    CoachingPlanner.recording(take: take).plainTakeCue
      .map { .observation($0.cueText, $0.playbackRange) }
  }

  // MARK: - Suggestion

  private static func suggestion(
    for take: PracticeSession, in session: CoachingSession, reference: PracticeSession,
    comparison: MimicComparison
  ) -> WordSuggestion? {
    let plan = CoachingPlanner.mimic(
      reference: reference, attempt: take,
      localeIdentifier: session.transcriptionLocaleIdentifier)
    // A smaller difference couldn't be checked in the next take.
    guard let focus = plan.targetFocus, focus.isVerifiable,
      let difference = difference(focus, in: comparison), abs(abs(difference) - focus.gap) < 0.01
    else { return nil }
    return WordSuggestion(
      target: TargetFocus(
        referenceWordIndex: focus.referenceWordIndex, word: focus.word, kind: focus.kind,
        gap: focus.gap, referenceRange: focus.referenceRange, takeRange: focus.takeRange,
        previousTakeID: take.id, previousTakeRange: focus.takeRange),
      difference: difference, takeNumber: session.number(of: take.id))
  }

  private static func difference(_ target: TargetFocus, in comparison: MimicComparison) -> Double? {
    guard
      let pair = comparison.pairs.first(where: { $0.referenceIndex == target.referenceWordIndex })
    else { return nil }
    let values =
      target.kind == .pitch
      ? (pair.attemptPitch, pair.referencePitch) : (pair.attemptEnergy, pair.referenceEnergy)
    guard let own = values.0, let other = values.1, own != other else { return nil }
    return own - other
  }

  // MARK: - Result

  private static func result(
    for take: PracticeSession, in session: CoachingSession, reference: PracticeSession
  ) -> RetryResult? {
    // Without a transcript, Practice offers to try transcription again.
    guard take.transcription != nil,
      let target = take.savedTarget, target.kind != .timing, !target.isPhrase,
      let words = reference.transcription?.words, target.matches(referenceWords: words),
      let source = session.takes.first(where: { $0.id == target.previousTakeID }),
      !session.isPartial(source.id)
    else { return nil }
    let word = PracticeWords.clean(target.word)
    let sourceName = session.name(of: source.id)
    let name = session.name(of: take.id)
    let evaluation = CoachingPlanner.evaluateRetry(
      reference: reference, attempt: take, pinnedTarget: target)
    let sameStyle = style(of: source, in: session) == style(of: take, in: session)

    let before = difference(
      target, in: MimicComparison.compare(reference: reference, attempt: source))
    let after = difference(target, in: MimicComparison.compare(reference: reference, attempt: take))
    let step =
      target.kind == .pitch
      ? RetryThresholds.clearlyCloserPitchSemitones : RetryThresholds.clearlyCloserLoudnessDB
    // Too low before and too high now. The distance alone would call that the same.
    let overshot =
      if let before, let after { before * after < 0 && abs(after - before) >= step } else { false }
    let isCloser = evaluation.newGap.map { target.gap - $0 >= step } ?? false

    let title: String
    let detail: String?
    switch sameStyle ? evaluation.verdict : .unreliable {
    case .held:
      title = improvement(word: word, kind: target.kind, before: before)
      detail = "In \(name), it was closer to the reference."
    case .closeEnough where isCloser:
      title = improvement(word: word, kind: target.kind, before: before)
      detail = "In \(name), it was closer to the reference."
    case .closeEnough,
      .withinNoise where evaluation.nextConsecutiveCloseTakes > 0:
      title = "“\(word)” is close to the reference."
      detail = nil
    case .withinNoise where overshot, .otherWay where overshot:
      title = "“\(word)” changed, and went past the reference."
      detail = "Try something between \(sourceName) and \(name)."
    case .withinNoise:
      title =
        target.kind == .pitch ? "Similar pitch on “\(word)”" : "Similar emphasis on “\(word)”"
      detail = nil
    case .otherWay:
      title = "“\(word)” changed, but not toward the reference."
      detail = "Listen to both recordings to hear the change."
    case .neutral, .unmeasured, .unreliable, .notFound:
      title = "We couldn’t compare “\(word)” this time."
      detail = nil
    }
    return RetryResult(
      title: title, detail: detail, sourceID: source.id, word: word,
      referenceRange: target.referenceRange, sourceRange: target.previousTakeRange,
      takeRange: evaluation.newTakeRange)
  }

  private static func improvement(word: String, kind: TargetKind, before: Double?) -> String {
    guard let before else { return "“\(word)” was closer to the reference." }
    switch (kind, before < 0) {
    case (.pitch, true): return "Higher pitch on “\(word)”"
    case (.pitch, false): return "Lower pitch on “\(word)”"
    case (_, true): return "More emphasis on “\(word)”"
    case (_, false): return "Less emphasis on “\(word)”"
    }
  }
}

enum PracticeWords {
  /// Transcript words carry sentence punctuation, which reads wrongly inside quotes.
  static func clean(_ word: String) -> String {
    let trimmed = word.trimmingCharacters(
      in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,;:!?…\"“”")))
    return trimmed.isEmpty ? word : trimmed
  }
}
