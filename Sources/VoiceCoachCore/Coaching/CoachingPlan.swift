import Foundation

/// Mimic practice targets, or a short notice when a take cannot support them.
/// This is a view model, never part of report JSON.
public struct CoachingPlan: Equatable, Sendable {
  public let signals: [CoachingSignal]
  public let notice: String?
  public let targetFocus: TargetFocus?
  public let retryEvaluation: RetryEvaluation?
  public let plainTakeCue: PlainTakeCue?

  public init(
    signals: [CoachingSignal] = [],
    notice: String? = nil,
    targetFocus: TargetFocus? = nil,
    retryEvaluation: RetryEvaluation? = nil,
    plainTakeCue: PlainTakeCue? = nil
  ) {
    self.signals = signals
    self.notice = notice
    self.targetFocus = targetFocus
    self.retryEvaluation = retryEvaluation
    self.plainTakeCue = plainTakeCue
  }

  /// Convenience accessor for the single target focus.
  public var focus: TargetFocus? { targetFocus ?? signals.first?.focus }
}

public struct CoachingSignal: Equatable, Sendable {
  public let id: String
  public let title: String
  public let observation: String
  public let action: String
  public let progress: String?
  /// Terms a model-written action must retain. The observed fact is never model-written.
  public let actionTerms: [String]
  public let focus: TargetFocus?

  public init(
    id: String, title: String, observation: String, action: String,
    progress: String? = nil, actionTerms: [String],
    focus: TargetFocus? = nil
  ) {
    self.id = id
    self.title = title
    self.observation = observation
    self.action = action
    self.progress = progress
    self.actionTerms = actionTerms
    self.focus = focus
  }
}

/// Selects Mimic practice targets from a reference comparison.
/// A free recording has no practice targets. It carries a notice only when clipping
/// or noise makes pitch and pause estimates hard to trust.
public enum CoachingPlanner {
  public static func recording(current: VoiceMetrics) -> CoachingPlan {
    CoachingPlan(notice: recordingNotice(current))
  }

  private static func recordingNotice(_ metrics: VoiceMetrics) -> String? {
    let clipping = metrics.clippingPercent
    let snr = metrics.snrDB
    let estimatesUnreliable = !snr.isFinite || snr < 6 || !clipping.isFinite || clipping >= 3
    if clipping.isFinite, clipping >= 1 {
      return qualityNotice(
        "Parts of this take were too loud. Move back from the mic and try again.",
        estimatesUnreliable: estimatesUnreliable)
    }
    if snr.isFinite, snr < 10 {
      return qualityNotice(
        "There’s a lot of background noise. Try a quieter spot.",
        estimatesUnreliable: estimatesUnreliable)
    }
    guard estimatesUnreliable else { return nil }
    if !clipping.isFinite, !snr.isFinite {
      return "We couldn’t check the sound quality of this take."
    }
    return "Tips may be off because of the sound quality."
  }

  private static func qualityNotice(_ measured: String, estimatesUnreliable: Bool) -> String {
    guard estimatesUnreliable else { return measured }
    return "\(measured) Tips may be off."
  }

  public static func isConfidenceAcceptable(_ word: TranscriptWord) -> Bool {
    guard let c = word.confidence else { return true }
    return c >= 0.5
  }

  public static func isConfidenceAcceptable(_ pair: MimicWordPair) -> Bool {
    isConfidenceAcceptable(pair.reference) && isConfidenceAcceptable(pair.attempt)
  }

  public static func mimic(
    reference: PracticeSession,
    attempt: PracticeSession,
    previous: PracticeSession? = nil,
    pinnedTarget: TargetFocus? = nil,
    localeIdentifier: String? = nil
  ) -> CoachingPlan {
    guard supportsEnglishWordCues(
      reference: reference, attempt: attempt, localeIdentifier: localeIdentifier)
    else { return CoachingPlan() }
    // Older saved targets may contain phrase or timing focuses. Keep their
    // storage decoding compatible without showing a retired target type.
    if let pinnedTarget, pinnedTarget.kind == .timing || pinnedTarget.isPhrase {
      return CoachingPlan()
    }
    let comparison = MimicComparison.compare(reference: reference, attempt: attempt)
    guard comparison.correspondenceReliable, comparison.pairs.count >= 5 else {
      let notice: String?
      switch comparison.status {
      case .poorSnr, .clipping:
        notice = "This recording is noisy, so tips may be off. Try a quieter spot."
      case _ where attempt.transcription == nil || reference.transcription == nil:
        // There are no words to match, and the screen already says so.
        notice = nil
      default:
        notice = "Not enough of your words matched the reference to compare."
      }
      if let pinned = pinnedTarget {
        let eval = evaluateRetry(reference: reference, attempt: attempt, pinnedTarget: pinned)
        return CoachingPlan(notice: notice, targetFocus: pinned, retryEvaluation: eval)
      }
      return CoachingPlan(notice: notice)
    }

    if let pinned = pinnedTarget {
      let eval = evaluateRetry(reference: reference, attempt: attempt, pinnedTarget: pinned)
      return CoachingPlan(
        signals: [],
        notice: nil,
        targetFocus: pinned,
        retryEvaluation: eval
      )
    }

    let prior = previous.map { MimicComparison.compare(reference: reference, attempt: $0) }
    let previousComparison = prior?.correspondenceReliable == true ? prior : nil
    var candidates: [(priority: Double, signal: CoachingSignal)] = []

    if let timing = timingSummary(comparison.pairs) {
      let drift = timing.driftMs
      let substantial = abs(drift) >= 250 && abs(drift) >= timing.referenceSpanMs * 0.06
      let uneven = timing.largeTransitionCount >= 3 && timing.largeTransitionSpread >= 0.3
      let previousDrift = previousComparison.flatMap { previous -> Double? in
        guard previous.pairs.first?.referenceIndex == comparison.pairs.first?.referenceIndex,
          previous.pairs.last?.referenceIndex == comparison.pairs.last?.referenceIndex
        else { return nil }
        return timingSummary(previous.pairs)?.driftMs
      }
      let direction = drift > 0 ? "longer" : "shorter"
      let observation: String
      if substantial {
        observation = "From first to last matched word, this take ran \(number(abs(drift) / 1_000, 1)) s \(direction) than the reference."
      } else if uneven {
        observation = "Word-to-word timing differed by at least 180 ms at \(timing.largeTransitionCount) transitions, although the full matched span was within \(number(abs(drift), 0)) ms of the reference."
      } else {
        observation = "From first to last matched word, timing was within \(number(abs(drift), 0)) ms of the reference."
      }
      let transition = substantial ? timing.largestSlipWord : timing.largestVariationWord
      let action: String
      if (substantial || uneven), let transition {
        action = "Match the reference pace across the phrase, using the transition into “\(transition)” as a checkpoint."
      } else {
        action = "Repeat the phrase at the reference pace, then check where the last word lands."
      }
      let driftProgress = previousDrift.map {
        mimicProgress(previousGap: abs($0) / 1_000, currentGap: abs(drift) / 1_000,
          unit: "s", tolerance: 0.15)
      }
      let priority: Double
      let progress: String?
      if substantial {
        priority = 6 + abs(drift) / max(500, timing.referenceSpanMs)
        progress = driftProgress
      } else if uneven {
        priority = 5 + Double(timing.largeTransitionCount) / 10
        progress = unevenTimingProgress(current: timing, previous: previousComparison)
      } else {
        priority = 0.8
        progress = driftProgress
      }

      candidates.append((priority,
        CoachingSignal(
          id: "mimic.timing", title: "Phrase timing", observation: observation, action: action,
          progress: progress,
          actionTerms: transition.map {
            [normalized($0), "timing|pace|sooner|later", "phrase|across|throughout"]
          } ?? ["pace|timing", "phrase|across|throughout"],
          focus: nil
        )))
    }

    let pitchGaps = wordGaps(
      comparison.pairs, reference: reference, attempt: attempt, kind: .pitch)
    if let pattern = repeatedPattern(
      in: pitchGaps, matchedWordCount: comparison.pairs.count, threshold: 2.5) {
      let examples = Array(pattern.sorted { abs($0.delta) > abs($1.delta) }.prefix(2))
      let medianGap = median(pattern.map { abs($0.delta) })
      let anchor = examples[0].pair.word
      let exampleText = patternExampleText(examples, unit: "st")
      candidates.append((4.5 + medianGap / 3, CoachingSignal(
        id: "mimic.pitchPattern", title: "Pitch across the phrase",
        observation: "Relative pitch differed by at least 2.5 st on \(pattern.count) of \(pitchGaps.count) measured content words; \(exampleText).",
        action: "Follow the reference's pitch movement across the phrase, using “\(anchor)” as a checkpoint.",
        progress: patternProgress(
          pattern, previous: previous, previousComparison: previousComparison,
          reference: reference, kind: .pitch, unit: "st", tolerance: 0.5),
        actionTerms: [normalized(anchor), "pitch", "phrase|across|throughout"],
        focus: nil
      )))
    }
    if let pitch = pitchGaps.max(by: { abs($0.delta) < abs($1.delta) }) {
      let delta = pitch.delta
      let word = pitch.pair.word
      let needsAdjustment = abs(delta) >= RetryThresholds.selectionPitchSemitones
      let priorDelta = previous.flatMap { previous in
        previousComparison?.pairs.first(where: {
          $0.referenceIndex == pitch.pair.referenceIndex
        }).flatMap { validDelta($0, reference: reference, attempt: previous, kind: .pitch) }
      }
      let observation = needsAdjustment
        ? "On “\(word),” relative pitch was \(number(abs(delta), 1)) st \(delta < 0 ? "below" : "above") the reference."
        : "On “\(word),” relative pitch was within \(number(abs(delta), 1)) st of the reference."
      let action = needsAdjustment
        ? "Replay “\(word)” and \(delta < 0 ? "lift" : "lower") its pitch relative to the surrounding words."
        : "Keep the pitch shape around “\(word)” when you repeat the phrase."
      let actionTerms = needsAdjustment
        ? [normalized(word), "pitch", delta < 0 ? "lift|raise|higher" : "lower|drop"]
        : [normalized(word), "pitch"]
      let pitchFocus = needsAdjustment ? targetFocus(for: pitch, kind: .pitch) : nil
      candidates.append((needsAdjustment ? 4 + abs(delta) / 3 : 0.7, CoachingSignal(
        id: "mimic.pitch.\(pitch.pair.referenceIndex)", title: "Pitch on “\(word)”",
        observation: observation,
        action: action,
        progress: priorDelta.map {
          mimicProgress(previousGap: abs($0), currentGap: abs(delta), unit: "st",
            tolerance: 0.5)
        },
        actionTerms: actionTerms,
        focus: pitchFocus
      )))
    }

    let energyGaps = wordGaps(
      comparison.pairs, reference: reference, attempt: attempt, kind: .energy)
    if let pattern = repeatedPattern(
      in: energyGaps, matchedWordCount: comparison.pairs.count, threshold: 3.5) {
      let examples = Array(pattern.sorted { abs($0.delta) > abs($1.delta) }.prefix(2))
      let medianGap = median(pattern.map { abs($0.delta) })
      let anchor = examples[0].pair.word
      let exampleText = patternExampleText(examples, unit: "dB")
      candidates.append((3.5 + medianGap / 4, CoachingSignal(
        id: "mimic.emphasisPattern", title: "Emphasis across the phrase",
        observation: "Relative word energy differed by at least 3.5 dB on \(pattern.count) of \(energyGaps.count) measured content words; \(exampleText).",
        action: "Follow the reference's emphasis across the phrase, using “\(anchor)” as a checkpoint.",
        progress: patternProgress(
          pattern, previous: previous, previousComparison: previousComparison,
          reference: reference, kind: .energy, unit: "dB", tolerance: 1),
        actionTerms: [normalized(anchor), "emphasis|stress", "phrase|across|throughout"],
        focus: nil
      )))
    }
    if let energy = energyGaps.max(by: { abs($0.delta) < abs($1.delta) }) {
      let delta = energy.delta
      let word = energy.pair.word
      let needsAdjustment = abs(delta) >= RetryThresholds.selectionLoudnessDB
      let priorDelta = previous.flatMap { previous in
        previousComparison?.pairs.first(where: {
          $0.referenceIndex == energy.pair.referenceIndex
        }).flatMap { validDelta($0, reference: reference, attempt: previous, kind: .energy) }
      }
      let observation = needsAdjustment
        ? "On “\(word),” relative word energy was \(number(abs(delta), 1)) dB \(delta < 0 ? "below" : "above") the reference."
        : "On “\(word),” relative word energy was within \(number(abs(delta), 1)) dB of the reference."
      let action = needsAdjustment
        ? "Replay “\(word)” and \(delta < 0 ? "strengthen" : "soften") it relative to the surrounding words."
        : "Keep the emphasis on “\(word)” when you repeat the phrase."
      let actionTerms = needsAdjustment
        ? [normalized(word), delta < 0 ? "strengthen|stress|emphas" : "soften|less|reduce"]
        : [normalized(word), "emphasis|stress"]
      let energyFocus = needsAdjustment ? targetFocus(for: energy, kind: .loudness) : nil
      candidates.append((needsAdjustment ? 3 + abs(delta) / 4 : 0.6, CoachingSignal(
        id: "mimic.emphasis.\(energy.pair.referenceIndex)", title: "Emphasis on “\(word)”",
        observation: observation,
        action: action,
        progress: priorDelta.map {
          mimicProgress(previousGap: abs($0), currentGap: abs(delta), unit: "dB",
            tolerance: 1)
        },
        actionTerms: actionTerms,
        focus: energyFocus
      )))
    }

    candidates.sort { $0.priority > $1.priority }
    let targets = candidates.compactMap { $0.signal.focus }
    let verifiableTargets = targets.filter(\.isVerifiable)
    let pickerPool = verifiableTargets.isEmpty ? targets : verifiableTargets
    func gapRelativeToCloserBar(_ target: TargetFocus) -> Double {
      switch target.kind {
      case .pitch: target.gap / RetryThresholds.clearlyCloserPitchSemitones
      case .loudness: target.gap / RetryThresholds.clearlyCloserLoudnessDB
      case .timing: 0
      }
    }
    let topTarget = pickerPool.max {
      gapRelativeToCloserBar($0) < gapRelativeToCloserBar($1)
    }
    return CoachingPlan(
      signals: Array(candidates.prefix(2).map(\.signal)),
      targetFocus: topTarget
    )
  }

  // MARK: - Retry Evaluation

  public static func evaluateRetry(
    reference: PracticeSession,
    attempt: PracticeSession,
    pinnedTarget: TargetFocus
  ) -> RetryEvaluation {
    let comparison = MimicComparison.compare(reference: reference, attempt: attempt)

    let cueCopy: String
    switch pinnedTarget.kind {
    case .pitch:
      cueCopy = OneTargetRetryStrings.pitchCue(word: pinnedTarget.word)
    case .loudness:
      cueCopy = OneTargetRetryStrings.loudnessCue(phrase: pinnedTarget.word)
    case .timing:
      cueCopy = OneTargetRetryStrings.timingCue(phrase: pinnedTarget.word)
    }

    let missingWord = reference.transcription.flatMap { transcript in
      transcript.words.indices.contains(pinnedTarget.referenceWordIndex)
        ? transcript.words[pinnedTarget.referenceWordIndex].word : nil
    } ?? pinnedTarget.word
    guard comparison.correspondenceReliable, comparison.pairs.count >= 5 else {
      if comparison.pairs.count >= 5,
        !comparison.pairs.contains(where: {
          $0.referenceIndex == pinnedTarget.referenceWordIndex
        }) {
        switch recoverRetryWord(
          reference: reference, attempt: attempt, target: pinnedTarget,
          comparison: comparison) {
        case .byEar(let range):
          return RetryEvaluation(
            target: pinnedTarget, verdict: .unmeasured,
            newTakeRange: range, cueCopy: cueCopy)
        case .measured(let range, _):
          return RetryEvaluation(
            target: pinnedTarget, verdict: .unmeasured,
            newTakeRange: range, cueCopy: cueCopy)
        case .missingAnchors:
          break
        }
      }
      return RetryEvaluation(
        target: pinnedTarget, verdict: .unreliable, cueCopy: cueCopy)
    }
    let targetToken = normalized(pinnedTarget.word)
    let referenceOccurrences = reference.transcription?.words.filter {
      normalized($0.word) == targetToken
    }.count ?? 0
    let attemptOccurrences = attempt.transcription?.words.filter {
      normalized($0.word) == targetToken
    }.count ?? 0
    guard referenceOccurrences <= 1 || referenceOccurrences == attemptOccurrences else {
      return RetryEvaluation(
        target: pinnedTarget, verdict: .unreliable, cueCopy: cueCopy)
    }
    guard let pair = comparison.pairs.first(where: {
      $0.referenceIndex == pinnedTarget.referenceWordIndex
    }) else {
      switch recoverRetryWord(
        reference: reference, attempt: attempt, target: pinnedTarget,
        comparison: comparison) {
      case .missingAnchors:
        return RetryEvaluation(
          target: pinnedTarget,
          verdict: .notFound,
          verdictCopy: OneTargetRetryStrings.wordNotFound(word: missingWord),
          cueCopy: cueCopy)
      case .byEar(let range):
        return RetryEvaluation(
          target: pinnedTarget, verdict: .unmeasured,
          newTakeRange: range, cueCopy: cueCopy)
      case .measured(let range, let gap):
        return measuredRetry(
          target: pinnedTarget, cueCopy: cueCopy,
          newTakeRange: range, measuredGap: gap)
      }
    }
    guard isConfidenceAcceptable(pair) else {
      return RetryEvaluation(
        target: pinnedTarget, verdict: .unreliable, cueCopy: cueCopy)
    }

    let newTakeRange: ClosedRange<Double> = {
      if pinnedTarget.kind == .timing, pinnedTarget.isPhrase,
        let first = comparison.pairs.first, let last = comparison.pairs.last {
        return first.attempt.start...last.attempt.end
      }
      return pair.attempt.start...pair.attempt.end
    }()

    let currentGap: Double?
    switch pinnedTarget.kind {
    case .pitch:
      currentGap = validDelta(pair, reference: reference, attempt: attempt, kind: .pitch).map { abs($0) }
    case .loudness:
      currentGap = validDelta(pair, reference: reference, attempt: attempt, kind: .energy).map { abs($0) }
    case .timing:
      if pinnedTarget.isPhrase, let timing = timingSummary(comparison.pairs) {
        currentGap = abs(timing.driftMs) / 1_000.0
      } else {
        let refDur = pair.reference.end - pair.reference.start
        let attDur = pair.attempt.end - pair.attempt.start
        currentGap = abs(attDur - refDur)
      }
    }

    guard let measuredGap = currentGap else {
      return RetryEvaluation(
        target: pinnedTarget,
        verdict: .unreliable,
        newGap: nil,
        newTakeRange: newTakeRange,
        cueCopy: cueCopy
      )
    }

    return measuredRetry(
      target: pinnedTarget, cueCopy: cueCopy,
      newTakeRange: newTakeRange, measuredGap: measuredGap)
  }

  private enum RecoveredRetryWord {
    case missingAnchors
    case byEar(ClosedRange<Double>?)
    case measured(ClosedRange<Double>, Double)
  }

  /// A substitution is considered only in the slot between the target's two
  /// immediate reference neighbours. The exact-word LCS remains authoritative.
  private static func recoverRetryWord(
    reference: PracticeSession, attempt: PracticeSession,
    target: TargetFocus, comparison: MimicComparison
  ) -> RecoveredRetryWord {
    let index = target.referenceWordIndex
    guard let left = comparison.pairs.first(where: { $0.referenceIndex == index - 1 }),
      let right = comparison.pairs.first(where: { $0.referenceIndex == index + 1 })
    else { return .missingAnchors }
    guard isConfidenceAcceptable(left), isConfidenceAcceptable(right),
      left.attemptIndex < right.attemptIndex,
      let transcript = attempt.transcription,
      let referenceTranscript = reference.transcription,
      referenceTranscript.words.indices.contains(index)
    else { return .byEar(nil) }

    let expectedIndex = left.attemptIndex + 1
    guard abs(expectedIndex - index) <= 2 else { return .byEar(nil) }
    // First recover a near spelling among the one or two tokens between the
    // anchors. When there is exactly one token in the slot, the two exact
    // neighbours themselves resolve even a phonetically distant ASR error
    // such as "about" -> "good" or "got".
    let candidateIndices = (expectedIndex..<right.attemptIndex).filter {
      transcript.words.indices.contains($0) && abs($0 - index) <= 2
    }
    let targetToken = normalized(target.word)
    let fuzzyIndex = candidateIndices.first {
      editDistance(normalized(transcript.words[$0].word), targetToken) <= 1
    }
    let candidateIndex = fuzzyIndex ?? (candidateIndices.count == 1
      ? candidateIndices[0] : nil)
    let range: ClosedRange<Double>?
    let metrics: WordAnalysis?
    if let candidateIndex, transcript.words.indices.contains(candidateIndex),
      attempt.words.indices.contains(candidateIndex) {
      let candidate = transcript.words[candidateIndex]
      range = candidate.start...candidate.end
      metrics = attempt.words[candidateIndex]
    } else {
      // If ASR omitted the token, map its reference span between the two
      // aligned neighbours at the local speaking rate. Never borrow another
      // transcript word's acoustic measurement for this inferred interval.
      let refSpan = right.reference.start - left.reference.end
      let takeSpan = right.attempt.start - left.attempt.end
      guard refSpan > 0, takeSpan >= 0.15,
        target.referenceRange.lowerBound >= left.reference.end,
        target.referenceRange.upperBound <= right.reference.start
      else { return .byEar(nil) }
      let rate = takeSpan / refSpan
      let start = left.attempt.end
        + (target.referenceRange.lowerBound - left.reference.end) * rate
      let end = left.attempt.end
        + (target.referenceRange.upperBound - left.reference.end) * rate
      range = start...end
      let inferred = TranscriptionResult(
        text: target.word,
        words: [TranscriptWord(word: target.word, start: start, end: end)])
      metrics = WordAcousticAnalyzer().analyze(
        transcription: inferred, result: attempt.result).first
      // A time projection without any acoustic evidence is not a replayable
      // word location. Keep the by-ear state, with its current chip disabled.
      if metrics?.pitch.validPitchFrames == 0 { return .byEar(nil) }
    }

    guard let range, let metrics else { return .byEar(range) }
    // Anchors establish position, but a measured claim additionally needs a
    // voiced segment and clean audio. A weak or ambiguous location stays by ear.
    guard right.attemptIndex - left.attemptIndex <= 2 || fuzzyIndex != nil,
      reference.result.metrics.snrDB >= 10, attempt.result.metrics.snrDB >= 10,
      metrics.pitch.validPitchFrames >= 8,
      metrics.pitch.pitchCoverage >= 0.45,
      reference.words.indices.contains(index),
      range.upperBound - range.lowerBound >= 0.15
    else { return .byEar(range) }
    let referenceMetrics = reference.words[index]
    let gap: Double?
    switch target.kind {
    case .pitch:
      if let referencePitch = referenceMetrics.pitch.relativeMedianSemitones,
        let takePitch = metrics.pitch.relativeMedianSemitones {
        gap = abs(takePitch - referencePitch)
      } else { gap = nil }
    case .loudness:
      if let referenceDB = referenceMetrics.loudness.relativeMeanDB,
        let takeDB = metrics.loudness.relativeMeanDB,
        metrics.loudness.activeFrameCoverage >= 0.6 {
        gap = abs(takeDB - referenceDB)
      } else { gap = nil }
    case .timing:
      gap = nil
    }
    guard let gap, gap.isFinite else { return .byEar(range) }
    return .measured(range, gap)
  }

  private static func editDistance(_ left: String, _ right: String) -> Int {
    let a = Array(left)
    let b = Array(right)
    guard abs(a.count - b.count) <= 1 else { return 2 }
    var previous = Array(0...b.count)
    for (i, character) in a.enumerated() {
      var current = [i + 1] + Array(repeating: 0, count: b.count)
      for (j, other) in b.enumerated() {
        current[j + 1] = min(
          previous[j + 1] + 1, current[j] + 1,
          previous[j] + (character == other ? 0 : 1))
      }
      previous = current
    }
    return previous[b.count]
  }

  private static func measuredRetry(
    target pinnedTarget: TargetFocus, cueCopy: String,
    newTakeRange: ClosedRange<Double>, measuredGap: Double
  ) -> RetryEvaluation {
    if !pinnedTarget.isVerifiable {
      return RetryEvaluation(
        target: pinnedTarget, verdict: .neutral, newGap: measuredGap,
        newTakeRange: newTakeRange, verdictCopy: nil, cueCopy: cueCopy)
    }

    let targetThreshold: Double
    let retryThreshold: Double
    let closeMargin: Double
    switch pinnedTarget.kind {
    case .pitch:
      targetThreshold = RetryThresholds.targetPitchSemitones
      retryThreshold = RetryThresholds.clearlyCloserPitchSemitones
      closeMargin = RetryThresholds.closePitchMarginSemitones
    case .loudness:
      targetThreshold = RetryThresholds.targetLoudnessDB
      retryThreshold = RetryThresholds.clearlyCloserLoudnessDB
      closeMargin = RetryThresholds.closeLoudnessMarginDB
    case .timing:
      if pinnedTarget.isPhrase {
        targetThreshold = RetryThresholds.targetPhraseTimingSeconds
        retryThreshold = RetryThresholds.clearlyCloserPhraseTimingSeconds
        closeMargin = 0
      } else {
        targetThreshold = RetryThresholds.targetWordTimingSeconds
        retryThreshold = RetryThresholds.clearlyCloserWordTimingSeconds
        closeMargin = RetryThresholds.closeWordTimingMarginSeconds
      }
    }

    if measuredGap <= targetThreshold - closeMargin {
      if pinnedTarget.consecutiveCloseTakes >= 1 {
        return RetryEvaluation(
          target: pinnedTarget,
          verdict: .closeEnough,
          newGap: measuredGap,
          newTakeRange: newTakeRange,
          verdictCopy: OneTargetRetryStrings.closeEnoughVerdict(target: pinnedTarget.word),
          cueCopy: cueCopy,
          nextConsecutiveCloseTakes: 2
        )
      }
      // The first close-band take still starts the close streak, but a gap that
      // shrank by the "closer" bar is reported as closer rather than "about the same".
      let shrankClearly = pinnedTarget.gap - measuredGap >= retryThreshold
      return RetryEvaluation(
        target: pinnedTarget,
        verdict: shrankClearly ? .held : .withinNoise,
        newGap: measuredGap,
        newTakeRange: newTakeRange,
        verdictCopy: shrankClearly
          ? OneTargetRetryStrings.closerVerdict(target: pinnedTarget.word)
          : OneTargetRetryStrings.withinNoiseVerdict,
        cueCopy: cueCopy,
        nextConsecutiveCloseTakes: 1
      )
    }

    // A target that was previously close can recur. Show its cue without a
    // regression verdict when the next take crosses the correction threshold.
    if pinnedTarget.gap <= targetThreshold - closeMargin && measuredGap > targetThreshold {
      return RetryEvaluation(
        target: pinnedTarget, verdict: .otherWay, newGap: measuredGap,
        newTakeRange: newTakeRange, verdictCopy: nil, cueCopy: cueCopy)
    }

    let shrink = pinnedTarget.gap - measuredGap
    if shrink >= retryThreshold {
      return RetryEvaluation(
        target: pinnedTarget,
        verdict: .held,
        newGap: measuredGap,
        newTakeRange: newTakeRange,
        verdictCopy: OneTargetRetryStrings.closerVerdict(target: pinnedTarget.word),
        cueCopy: cueCopy
      )
    } else if (measuredGap - pinnedTarget.gap) >= retryThreshold {
      return RetryEvaluation(
        target: pinnedTarget,
        verdict: .otherWay,
        newGap: measuredGap,
        newTakeRange: newTakeRange,
        verdictCopy: nil,
        cueCopy: cueCopy
      )
    } else {
      return RetryEvaluation(
        target: pinnedTarget,
        verdict: .withinNoise,
        newGap: measuredGap,
        newTakeRange: newTakeRange,
        verdictCopy: OneTargetRetryStrings.withinNoiseVerdict,
        cueCopy: cueCopy
      )
    }
  }

  // MARK: - Plain Take Pause Cue

  public static func plainTakeCue(
    words: [TranscriptWord],
    takeDuration: Double? = nil
  ) -> PlainTakeCue? {
    guard words.count >= 2 else { return nil }

    var longestGap: Double = 0
    var bestIndex: Int?
    let hasPunctuation = words.contains { word in
      guard let last = word.word.last else { return false }
      return ".,?!;:".contains(last)
    }

    for i in 0..<(words.count - 1) {
      let gap = words[i + 1].start - words[i].end
      if let last = words[i].word.last, ".,?!;:".contains(last) { continue }
      if !hasPunctuation, let takeDuration, takeDuration > 0 {
        let position = (words[i].end + words[i + 1].start) / (2 * takeDuration)
        if position <= 0.15 || position >= 0.85 { continue }
      }
      if gap > longestGap {
        longestGap = gap
        bestIndex = i
      }
    }

    guard longestGap >= RetryThresholds.plainPauseFloorSeconds, let idx = bestIndex else {
      return nil
    }

    let prevWord = words[idx]
    let nextWord = words[idx + 1]
    var quoteEndIndex = idx + 1
    for index in (idx + 1)..<min(words.count, idx + 4) {
      quoteEndIndex = index
      if isPracticeWord(words[index].word) { break }
    }
    let followingWords = words[(idx + 1)...quoteEndIndex].map(\.word).joined(separator: " ")
    let pauseRange = prevWord.end...nextWord.start
    let spanRange = prevWord.end...words[quoteEndIndex].end

    let pad = 0.150
    let playStart = max(0, prevWord.end - pad)
    let maxEnd = takeDuration ?? (words[quoteEndIndex].end + pad)
    let playEnd = min(maxEnd, words[quoteEndIndex].end + pad)
    guard playStart < playEnd else { return nil }
    let playbackRange = playStart...playEnd

    let text = OneTargetRetryStrings.plainPauseCue(word: followingWords)

    return PlainTakeCue(
      followingWord: followingWords,
      followingWordIndex: idx + 1,
      pauseDurationSeconds: longestGap,
      pauseRange: pauseRange,
      cueSpanRange: spanRange,
      playbackRange: playbackRange,
      cueText: text
    )
  }

  public static func plainTakeCue(for take: PracticeSession) -> PlainTakeCue? {
    guard let words = take.transcription?.words else { return nil }
    return plainTakeCue(words: words, takeDuration: take.result.metrics.duration)
  }

  public static func recording(take: PracticeSession) -> CoachingPlan {
    let basePlan = recording(current: take.result.metrics)
    let cue = plainTakeCue(for: take)
    return CoachingPlan(
      signals: basePlan.signals,
      notice: basePlan.notice,
      plainTakeCue: cue
    )
  }

  private enum WordGapKind { case pitch, energy }
  private struct WordGap {
    let pair: MimicWordPair
    let delta: Double
  }

  private static func targetFocus(for gap: WordGap, kind: TargetKind) -> TargetFocus {
    TargetFocus(
      referenceWordIndex: gap.pair.referenceIndex,
      word: gap.pair.word,
      kind: kind,
      gap: abs(gap.delta),
      referenceRange: gap.pair.reference.start...gap.pair.reference.end,
      takeRange: gap.pair.attempt.start...gap.pair.attempt.end)
  }

  private static func wordGaps(
    _ pairs: [MimicWordPair], reference: PracticeSession, attempt: PracticeSession,
    kind: WordGapKind
  ) -> [WordGap] {
    pairs.compactMap { pair -> WordGap? in
      guard isPracticeWord(pair.word),
        isConfidenceAcceptable(pair),
        let delta = validDelta(pair, reference: reference, attempt: attempt, kind: kind)
      else { return nil }
      return WordGap(pair: pair, delta: delta)
    }
  }

  /// A phrase-level claim needs several eligible words spread across the matched phrase.
  private static func repeatedPattern(
    in gaps: [WordGap], matchedWordCount: Int, threshold: Double
  ) -> [WordGap]? {
    let strong = gaps.filter { abs($0.delta) >= threshold }
    guard strong.count >= 3, strong.count * 2 >= gaps.count,
      let first = strong.first, let last = strong.last
    else { return nil }
    let spread = Double(last.pair.referenceIndex - first.pair.referenceIndex)
      / Double(max(1, matchedWordCount - 1))
    return spread >= 0.4 ? strong : nil
  }

  private static func patternExampleText(_ gaps: [WordGap], unit: String) -> String {
    gaps.map { gap in
      "“\(gap.pair.word)” was \(number(abs(gap.delta), 1)) \(unit) \(gap.delta < 0 ? "below" : "above") the reference"
    }.joined(separator: "; ")
  }

  private static func patternProgress(
    _ pattern: [WordGap], previous: PracticeSession?, previousComparison: MimicComparison?,
    reference: PracticeSession, kind: WordGapKind, unit: String, tolerance: Double
  ) -> String? {
    guard let previous, let previousComparison else { return nil }
    let priorByIndex = Dictionary(
      uniqueKeysWithValues: previousComparison.pairs.map { ($0.referenceIndex, $0) })
    let matched = pattern.compactMap { current -> (Double, Double)? in
      guard let pair = priorByIndex[current.pair.referenceIndex],
        let priorDelta = validDelta(pair, reference: reference, attempt: previous, kind: kind)
      else { return nil }
      return (abs(priorDelta), abs(current.delta))
    }
    guard matched.count >= 2, matched.count * 2 >= pattern.count else { return nil }
    let priorGap = median(matched.map(\.0))
    let currentGap = median(matched.map(\.1))
    let trend: String
    if priorGap - currentGap >= tolerance {
      trend = "Closer than the previous take"
    } else if currentGap - priorGap >= tolerance {
      trend = "Farther from the reference than the previous take"
    } else {
      trend = "Similar to the previous take"
    }
    return "\(trend): median gap across \(matched.count) words \(number(priorGap, 1)) → \(number(currentGap, 1)) \(unit)."
  }

  private static func median(_ values: [Double]) -> Double {
    let sorted = values.sorted()
    let middle = sorted.count / 2
    return sorted.count.isMultiple(of: 2)
      ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
  }

  private static func validDelta(
    _ pair: MimicWordPair, reference: PracticeSession, attempt: PracticeSession,
    kind: WordGapKind
  ) -> Double? {
    guard reference.words.indices.contains(pair.referenceIndex),
      attempt.words.indices.contains(pair.attemptIndex),
      min(pair.reference.end - pair.reference.start, pair.attempt.end - pair.attempt.start) >= 0.15
    else { return nil }
    let left = reference.words[pair.referenceIndex]
    let right = attempt.words[pair.attemptIndex]
    switch kind {
    case .pitch:
      guard left.pitch.pitchCoverage >= 0.45, right.pitch.pitchCoverage >= 0.45,
        left.pitch.validPitchFrames >= 8, right.pitch.validPitchFrames >= 8,
        let referencePitch = pair.referencePitch,
        let attemptPitch = pair.attemptPitch
      else { return nil }
      let delta = attemptPitch - referencePitch
      guard delta.isFinite else { return nil }
      return delta
    case .energy:
      guard left.loudness.activeFrameCoverage >= 0.6,
        right.loudness.activeFrameCoverage >= 0.6,
        let referenceEnergy = pair.referenceEnergy,
        let attemptEnergy = pair.attemptEnergy
      else { return nil }
      let delta = attemptEnergy - referenceEnergy
      guard delta.isFinite else { return nil }
      return delta
    }
  }

  private struct TimingSummary {
    let driftMs: Double
    let referenceSpanMs: Double
    let largestSlipWord: String?
    let largestVariationWord: String?
    let largeTransitionCount: Int
    let largeTransitionSpread: Double
    let referenceIndices: [Int]
  }

  private static func timingSummary(_ pairs: [MimicWordPair]) -> TimingSummary? {
    guard let first = pairs.first, let last = pairs.last else { return nil }
    let referenceSpan = (last.reference.end - first.reference.start) * 1_000
    let attemptSpan = (last.attempt.end - first.attempt.start) * 1_000
    guard referenceSpan.isFinite, attemptSpan.isFinite, referenceSpan >= 2_000 else { return nil }
    let offsets = pairs.map { ($0.attempt.start - $0.reference.start) * 1_000 }
    let drift = attemptSpan - referenceSpan
    func directionalSlip(at index: Int) -> Double {
      let step = offsets[index] - offsets[index - 1]
      return drift >= 0 ? step : -step
    }
    let largest = offsets.indices.dropFirst().filter {
      isConfidenceAcceptable(pairs[$0])
    }.max {
      directionalSlip(at: $0) < directionalSlip(at: $1)
    }
    let slipWord = largest.flatMap {
      directionalSlip(at: $0) >= 180 ? pairs[$0].word : nil
    }
    let largeTransitions = offsets.indices.dropFirst().filter {
      abs(offsets[$0] - offsets[$0 - 1]) >= 180
    }
    let largestVariation = offsets.indices.dropFirst().filter {
      isConfidenceAcceptable(pairs[$0])
    }.max {
      abs(offsets[$0] - offsets[$0 - 1]) < abs(offsets[$1] - offsets[$1 - 1])
    }
    let spread = largeTransitions.first.flatMap { first in
      largeTransitions.last.map { Double($0 - first) / Double(max(1, pairs.count - 1)) }
    } ?? 0
    return TimingSummary(
      driftMs: drift, referenceSpanMs: referenceSpan,
      largestSlipWord: slipWord,
      largestVariationWord: largestVariation.map { pairs[$0].word },
      largeTransitionCount: largeTransitions.count, largeTransitionSpread: spread,
      referenceIndices: pairs.map(\.referenceIndex))
  }

  private static func unevenTimingProgress(
    current: TimingSummary, previous: MimicComparison?
  ) -> String? {
    guard let previous, previous.pairs.map(\.referenceIndex) == current.referenceIndices,
      let priorTiming = timingSummary(previous.pairs)
    else { return nil }
    return "Previous attempt: \(priorTiming.largeTransitionCount) large timing transitions; now \(current.largeTransitionCount)."
  }

  private static let functionWords: Set<String> = [
    "a", "an", "and", "are", "as", "at", "be", "for", "from", "had", "has", "in", "is",
    "it", "its", "of", "on", "or", "over", "the", "this", "to", "was", "were", "what",
  ]

  private static func isPracticeWord(_ word: String) -> Bool {
    let cleaned = normalized(word)
    let digits = cleaned.prefix { $0 >= "0" && $0 <= "9" }
    if !digits.isEmpty {
      let suffix = String(cleaned.dropFirst(digits.count))
      if suffix.isEmpty || ["st", "nd", "rd", "th"].contains(suffix) { return true }
    }
    return cleaned.count >= 4 && cleaned.unicodeScalars.allSatisfy { $0.isASCII }
      && !functionWords.contains(cleaned)
  }

  private static func isEnglishLocale(_ identifier: String?) -> Bool {
    guard let identifier else { return true }
    return Locale(identifier: identifier).language.languageCode?.identifier == "en"
  }

  public static func supportsEnglishWordCues(
    reference: PracticeSession, attempt: PracticeSession,
    localeIdentifier: String? = nil
  ) -> Bool {
    isEnglishLocale(localeIdentifier)
      && isEnglishLocale(reference.transcription?.localeIdentifier)
      && isEnglishLocale(attempt.transcription?.localeIdentifier)
  }

  private static func normalized(_ word: String) -> String {
    word.lowercased().unicodeScalars.filter {
      CharacterSet.letters.contains($0) || CharacterSet.decimalDigits.contains($0)
    }.map(String.init).joined()
  }

  private static func number(_ value: Double, _ digits: Int) -> String {
    String(format: "%.*f", digits, value)
  }

  private static func mimicProgress(
    previousGap: Double, currentGap: Double, unit: String, tolerance: Double
  ) -> String {
    let direction: String
    if previousGap - currentGap >= tolerance {
      direction = "Closer than the previous take"
    } else if currentGap - previousGap >= tolerance {
      direction = "Farther from the reference than the previous take"
    } else {
      direction = "Similar to the previous take"
    }
    return "\(direction): \(number(previousGap, 1)) → \(number(currentGap, 1)) \(unit) apart."
  }
}
