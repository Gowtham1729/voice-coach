import Foundation
import VoiceCoachCore
import VoiceCoachSession

private struct CopiedAnalysis: Decodable {
  let schemaVersion: Int
  let result: AnalysisResult
  let transcription: TranscriptionResult?
  let words: [WordAnalysis]
}

/// Recounts persisted retry takes without reading audio or changing a copied library.
func printLiveRetryRecount(at root: URL) throws {
  let sessions = try SessionStore(rootURL: root).load().filter(\.isMimic)
  var counts: [RetryVerdict: Int] = [:]
  for session in sessions {
    guard let reference = session.mimicReference?.take else { continue }
    for take in session.takes {
      guard let target = take.savedTarget else { continue }
      let result = CoachingPlanner.evaluateRetry(
        reference: reference, attempt: take, pinnedTarget: target)
      counts[result.verdict, default: 0] += 1
      print("\(session.id.uuidString.prefix(8)) \(take.id.uuidString.prefix(8)) "
        + "target=\(target.word) index=\(target.referenceWordIndex) "
        + "verdict=\(result.verdict.rawValue) "
        + "newGap=\(result.newGap.map { String(format: "%.3f", $0) } ?? "nil")")
    }
  }
  let verdicts = [RetryVerdict.held, .closeEnough, .withinNoise]
    .reduce(0) { $0 + counts[$1, default: 0] }
  print("Live retries: verdict \(verdicts), by-ear \(counts[.neutral, default: 0] + counts[.unmeasured, default: 0]), "
    + "could-not-find \(counts[.notFound, default: 0]), "
    + "other-way \(counts[.otherWay, default: 0]), "
    + "unreliable \(counts[.unreliable, default: 0])")
}

#if canImport(AVFoundation)
/// Reanalyzes a transformed copy of one WAV against the copied reference.
/// The original transcript words are time-scaled, not re-transcribed; this
/// probes acoustic and quality gates, not ASR behavior.
func printTransformedRetryAudit(
  at root: URL, takeIDPrefix: String, transformedWAV: URL, timeScale: Double
) throws {
  guard timeScale.isFinite, timeScale > 0 else { throw CocoaError(.coderReadCorrupt) }
  let sessions = try SessionStore(rootURL: root).load().filter(\.isMimic)
  guard let session = sessions.first(where: {
    $0.takes.contains { $0.id.uuidString.hasPrefix(takeIDPrefix.uppercased()) }
  }),
    let reference = session.mimicReference?.take,
    let original = session.takes.first(where: {
      $0.id.uuidString.hasPrefix(takeIDPrefix.uppercased())
    }),
    let transcript = original.transcription,
    let target = CoachingPlanner.mimic(
      reference: reference, attempt: original,
      localeIdentifier: session.transcriptionLocaleIdentifier).focus
  else { throw CocoaError(.fileReadNoSuchFile) }

  let transformedTranscript = TranscriptionResult(
    text: transcript.text,
    words: transcript.words.map {
      TranscriptWord(word: $0.word, start: $0.start * timeScale,
        end: $0.end * timeScale, confidence: $0.confidence)
    },
    localeIdentifier: transcript.localeIdentifier, engine: transcript.engine)
  let analysis = try AudioAnalyzer().analyze(url: transformedWAV)
  let transformed = PracticeSession(
    audioURL: transformedWAV, result: analysis, transcription: transformedTranscript,
    words: WordAcousticAnalyzer().analyze(
      transcription: transformedTranscript, result: analysis))
  let comparison = MimicComparison.compare(reference: reference, attempt: transformed)
  let evaluation = CoachingPlanner.evaluateRetry(
    reference: reference, attempt: transformed, pinnedTarget: target)
  let gap = evaluation.newGap.map { String(format: "%.3f", $0) } ?? "nil"
  print("Transform \(transformedWAV.lastPathComponent): target=\(target.kind.rawValue) "
    + "\(target.word) old=\(String(format: "%.3f", target.gap)) "
    + "new=\(gap) verdict=\(evaluation.verdict.rawValue) "
    + "alignment=\(comparison.status.rawValue) "
    + "SNR=\(String(format: "%.2f", analysis.metrics.snrDB))dB "
    + "clipping=\(String(format: "%.2f", analysis.metrics.clippingPercent))% "
    + "timeScale=\(timeScale)")
}
#endif

func printRetryVerdicts(at input: URL) throws {
  let manager = FileManager.default
  let sessions: [CoachingSession]
  if manager.fileExists(atPath: input.appendingPathComponent("session-library.json").path) {
    sessions = try SessionStore(rootURL: input).load().filter(\.isMimic)
  } else {
    // A copied Sessions/<UUID> folder has no thin index. The reference is the
    // analysis file without a matching take WAV. Style metadata is unavailable,
    // so all practice WAVs in this folder are treated as one style.
    let files = try manager.contentsOfDirectory(at: input, includingPropertiesForKeys: nil)
    let analyses = files.filter { $0.lastPathComponent.hasSuffix(".analysis.json") }
    let decoded: [(URL, UUID, CopiedAnalysis)] = try analyses.map { url in
      let name = url.lastPathComponent
      let idText = String(name.dropFirst("take-".count).dropLast(".analysis.json".count))
      guard let id = UUID(uuidString: idText) else { throw CocoaError(.coderReadCorrupt) }
      let document = try JSONDecoder().decode(CopiedAnalysis.self, from: Data(contentsOf: url))
      guard document.schemaVersion == 1 else { throw CocoaError(.coderReadCorrupt) }
      return (url, id, document)
    }
    func matchingWAV(_ id: UUID) -> URL? {
      files.first { $0.lastPathComponent.hasPrefix("take-\(id.uuidString)")
        && $0.pathExtension.lowercased() == "wav" }
    }
    guard let referenceEntry = decoded.first(where: { matchingWAV($0.1) == nil }),
      let referenceWAV = files.first(where: { $0.lastPathComponent == "reference.wav" })
    else { throw CocoaError(.fileReadNoSuchFile) }
    func take(_ item: (URL, UUID, CopiedAnalysis), audio: URL) -> PracticeSession {
      PracticeSession(id: item.1, audioURL: audio, result: item.2.result,
        transcription: item.2.transcription, words: item.2.words)
    }
    let reference = take(referenceEntry, audio: referenceWAV)
    let attempts = decoded.filter { $0.1 != referenceEntry.1 }.compactMap { entry in
      matchingWAV(entry.1).map { take(entry, audio: $0) }
    }.sorted { $0.audioURL.lastPathComponent < $1.audioURL.lastPathComponent }
    let session = CoachingSession(
      id: UUID(), name: input.lastPathComponent, mode: .mimic, prompt: "",
      keepsRecordings: true, takes: attempts,
      mimicReference: MimicReference(sourceName: "Copied reference", take: reference,
        sourceStart: 0, sourceEnd: reference.result.metrics.duration),
      mimicStyle: .listenAndRepeat, mimicAttemptStyles: [:])
    sessions = [session]
    print("Session folder has no style metadata; treating all WAV takes as one style.")
  }

  var pairCount = 0
  var identicalCount = 0
  var noTargetTakeCount = 0
  var verifiableTakeCount = 0
  var neutralTakeCount = 0
  for session in sessions {
    guard let reference = session.mimicReference?.take else { continue }
    for first in session.takes {
      let firstStyle = session.mimicAttemptStyles?[first.id] ?? session.mimicStyle
      let target = CoachingPlanner.mimic(reference: reference, attempt: first).focus
      if let target {
        if target.isVerifiable { verifiableTakeCount += 1 }
        else { neutralTakeCount += 1 }
      } else { noTargetTakeCount += 1 }
      for second in session.takes where second.id != first.id {
        let secondStyle = session.mimicAttemptStyles?[second.id] ?? session.mimicStyle
        guard firstStyle == secondStyle else { continue }
        pairCount += 1
        guard let target else {
          print("\(session.id) \(first.id) -> \(second.id): no-target")
          continue
        }
        let result = CoachingPlanner.evaluateRetry(
          reference: reference, attempt: second, pinnedTarget: target)
        let newGap = result.newGap.map { String(format: "%.3f", $0) } ?? "nil"
        print("\(session.id) \(first.id) -> \(second.id): \(target.kind.rawValue) \(target.word) "
          + "\(target.isVerifiable ? "verifiable" : "neutral") "
          + "old=\(String(format: "%.3f", target.gap)) new=\(newGap) \(result.verdict.rawValue)")
      }
      if let target {
        let identical = CoachingPlanner.evaluateRetry(
          reference: reference, attempt: first, pinnedTarget: target)
        guard target.isVerifiable
          ? (identical.verdict == .withinNoise
              && identical.verdictCopy == OneTargetRetryStrings.withinNoiseVerdict)
          : (identical.verdict == .neutral && identical.verdictCopy == nil)
        else {
          throw RetryVerdictCLIError.identicalTake(first.id, identical.verdict.rawValue)
        }
        if target.isVerifiable { identicalCount += 1 }
      }
    }
  }
  print("Ordered same-style pairs: \(pairCount)")
  print("Identical takes: \(identicalCount) about-the-same")
  print("Takes without target: \(noTargetTakeCount)")
  print("Cue takes: verifiable \(verifiableTakeCount), neutral \(neutralTakeCount), none \(noTargetTakeCount)")
}

private enum RetryVerdictCLIError: Error {
  case identicalTake(UUID, String)
}

/// Exercises SessionStore migration in disposable support roots. Accepts either
/// historical backup files or a current copied library for generated fixtures.
func verifyCopiedLegacyLibraries(at input: URL) throws {
  if FileManager.default.fileExists(
    atPath: input.appendingPathComponent("session-library-v1-backup.json").path) {
    try verifyHistoricalLegacyCopies(at: input)
    return
  }
  struct LegacyDocument: Encodable {
    let schemaVersion: Int
    let sessions: [CoachingSession]
  }
  let manager = FileManager.default
  let source = try SessionStore(rootURL: input).load()
  guard !source.isEmpty else { throw CocoaError(.fileReadNoSuchFile) }
  for version in [1, 2] {
    let root = URL(fileURLWithPath: "/tmp", isDirectory: true)
      .appendingPathComponent("voicecoach-legacy-\(version)-\(UUID().uuidString)")
    try manager.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? manager.removeItem(at: root) }
    let sourceSessions = input.appendingPathComponent("Sessions", isDirectory: true)
    if manager.fileExists(atPath: sourceSessions.path) {
      try manager.copyItem(
        at: sourceSessions, to: root.appendingPathComponent("Sessions", isDirectory: true))
    }
    let backup = root.appendingPathComponent("session-library-v\(version)-backup.json")
    try JSONEncoder().encode(LegacyDocument(schemaVersion: version, sessions: source))
      .write(to: backup)
    let library = root.appendingPathComponent("session-library.json")
    try manager.copyItem(at: backup, to: library)
    let store = try SessionStore(rootURL: root)
    _ = try store.load()
    let loaded = try store.load()
    guard loaded.count == source.count,
      loaded.flatMap(\.takes).count == source.flatMap(\.takes).count,
      loaded.flatMap(\.takes).allSatisfy({
        $0.savedTarget == nil && manager.fileExists(atPath: $0.audioURL.path)
      }),
      loaded.allSatisfy({
        $0.mimicReference.map { manager.fileExists(atPath: $0.take.audioURL.path) } ?? true
      })
    else { throw CocoaError(.coderReadCorrupt) }
    print("v\(version) copied backup: loaded \(loaded.count) sessions, "
      + "\(loaded.flatMap(\.takes).count) takes, savedTarget=nil")
  }
  let current = try SessionStore(rootURL: input).load()
  guard current.flatMap(\.takes).allSatisfy({ $0.savedTarget == nil }) else {
    throw CocoaError(.coderReadCorrupt)
  }
  print("v3 current copy: loaded \(current.count) sessions, "
    + "\(current.flatMap(\.takes).count) takes, savedTarget=nil")
}

private func verifyHistoricalLegacyCopies(at input: URL) throws {
  let manager = FileManager.default
  for version in [1, 2] {
    let name = "session-library-v\(version)-backup.json"
    let root = URL(fileURLWithPath: "/tmp", isDirectory: true)
      .appendingPathComponent("voicecoach-historical-v\(version)-\(UUID().uuidString)")
    try manager.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? manager.removeItem(at: root) }
    try manager.copyItem(
      at: input.appendingPathComponent(name),
      to: root.appendingPathComponent("session-library.json"))
    let store = try SessionStore(rootURL: root)
    let migrated = try store.load()
    let reloaded = try store.load()
    guard migrated.count == reloaded.count,
      migrated.flatMap(\.takes).count == reloaded.flatMap(\.takes).count,
      reloaded.flatMap(\.takes).allSatisfy({ $0.savedTarget == nil }),
      reloaded.compactMap(\.mimicReference).allSatisfy({ $0.take.savedTarget == nil })
    else { throw CocoaError(.coderReadCorrupt) }
    print("\(name): migrated and reloaded \(reloaded.count) sessions, "
      + "\(reloaded.flatMap(\.takes).count) takes, "
      + "\(reloaded.compactMap(\.mimicReference).count) references, savedTarget=nil")
  }

  // The supplied v3 backup is a thin index. Decode its real StoredTake stubs;
  // full SessionStore hydration requires the absent per-take analysis files.
  let name = "session-library.json.bak"
  let data = try Data(contentsOf: input.appendingPathComponent(name))
  let document = try JSONDecoder().decode(ThinLibraryDocument.self, from: data)
  guard document.schemaVersion == SessionStore.currentSchemaVersion,
    document.sessions.flatMap(\.takes).allSatisfy({ $0.savedTarget == nil }),
    document.sessions.compactMap(\.mimicReference).allSatisfy({ $0.take.savedTarget == nil })
  else { throw CocoaError(.coderReadCorrupt) }
  print("\(name): decoded \(document.sessions.count) sessions, "
    + "\(document.sessions.flatMap(\.takes).count) take stubs, "
    + "\(document.sessions.compactMap(\.mimicReference).count) references, savedTarget=nil; "
    + "analysis sidecars not supplied, so full hydration was not run")
}
