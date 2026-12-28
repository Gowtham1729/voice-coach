import Foundation

public enum SmartTitleRules {
  public static let minTranscriptCharacters = 12
  public static let minTranscriptWords = 3
  public static let maxTranscriptCharacters = 1_800
  public static let maxTitleCharacters = 56
  public static let maxTitleWords = 8

  private static let forbiddenSubstrings = [
    "baseline", "throat", "please", "diagnos", "medical", "diaphragm", "therapy", "disorder",
  ]

  private static let wrappingCharacters = CharacterSet(charactersIn: "\"'“”‘’.!?")

  public static func transcriptPassesGates(_ text: String) -> Bool {
    let letters = text.lowercased().filter(\.isLetter)
    // Japanese and Chinese often have no spaces between words.
    let unspaced = letters.filter { character in
      guard let scalar = character.unicodeScalars.first else { return false }
      return (0x3040...0x30FF).contains(scalar.value) || (0x3400...0x9FFF).contains(scalar.value)
    }
    if unspaced.count >= 8, Set(unspaced).count >= 5 { return true }
    guard letters.count >= minTranscriptCharacters else { return false }
    let words = text.lowercased().split(whereSeparator: \.isWhitespace)
      .map { $0.filter(\.isLetter) }.filter { !$0.isEmpty }
    return Set(words).count >= minTranscriptWords
  }

  public static func clipTranscript(_ text: String) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count > maxTranscriptCharacters else { return trimmed }
    let end = trimmed.index(trimmed.startIndex, offsetBy: maxTranscriptCharacters)
    return String(trimmed[..<end])
  }

  public static func sanitize(_ raw: String) -> String? {
    let title =
      raw
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .trimmingCharacters(in: wrappingCharacters)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard title.contains(where: \.isLetter), !title.contains(where: \.isNewline) else { return nil }
    guard title.count <= maxTitleCharacters else { return nil }

    let words = wordCount(title)
    guard words >= 1, words <= maxTitleWords else { return nil }

    let lower = title.lowercased()
    for token in forbiddenSubstrings where lower.contains(token) {
      return nil
    }
    return title
  }

  private static func wordCount(_ text: String) -> Int {
    text.split { $0.isWhitespace || $0.isNewline }.count
  }
}
