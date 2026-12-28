import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Words is a view of the same pair and playhead as the three charts.
struct WordComparison: View {
  let word: ComparisonData.Word
  let transcript: TranscriptionResult
  let takeName: String
  let select: (Int) -> Void
  let matched: Set<Int>

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(sentence)
        .font(.title3.weight(.semibold))
        .lineSpacing(6)
        .fixedSize(horizontal: false, vertical: true)
        .environment(
          \.openURL,
          OpenURLAction { url in
            guard let index = Int(url.lastPathComponent), matched.contains(index) else {
              return .discarded
            }
            select(index)
            return .handled
          })
      Divider()
      difference("Emphasis", emphasis)
      difference("Length", length)
      Text(
        "\(takeName) compared with the reference. Emphasis is relative to the other words in each clip."
      )
      .font(.footnote).foregroundStyle(Studio.secondary)
    }
    .card()
  }

  private func difference(_ name: String, _ value: String) -> some View {
    Spread {
      Text(name)
      Spacer(minLength: 8)
      Text(value).fontWeight(.medium)
    }
    .fixedSize(horizontal: false, vertical: true)
    .accessibilityElement(children: .combine)
  }

  private var sentence: AttributedString {
    var result = AttributedString()
    for (index, token) in transcript.words.enumerated() {
      if index > 0 { result += " " }
      var part = AttributedString(token.word)
      if matched.contains(index) { part.link = URL(string: "ichido-word://word/\(index)") }
      part.foregroundColor = index == word.id ? Studio.accent : Studio.ink
      if index == word.id {
        part.underlineStyle = .single
        part.backgroundColor = Phone.soft
      }
      result += part
    }
    return result
  }

  private var length: String {
    let change = word.lengthChange
    if change == 0 { return "Same length" }
    return "\(abs(change)) ms \(change < 0 ? "shorter" : "longer")"
  }

  private var emphasis: String {
    guard let change = word.emphasisChange else { return "Unavailable" }
    if change == 0 { return "Same level" }
    return "\(abs(change)) dB \(change < 0 ? "quieter" : "louder")"
  }
}
