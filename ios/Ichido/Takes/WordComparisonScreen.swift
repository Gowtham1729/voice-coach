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
        .environment(\.openURL, OpenURLAction { url in
          guard let index = Int(url.lastPathComponent), matched.contains(index) else {
            return .discarded
          }
          select(index)
          return .handled
        })
      Divider()
      LabeledContent("Emphasis") { Text(emphasis).fontWeight(.medium).foregroundStyle(Studio.ink) }
      LabeledContent("Length") { Text(length).fontWeight(.medium).foregroundStyle(Studio.ink) }
      Text("\(takeName) compared with the reference. Emphasis is relative to the other words in each clip.")
        .font(.footnote).foregroundStyle(Studio.secondary)
    }
    .card()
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

/// Both texts, and one longer replay for hearing a difference twice.
struct TranscriptsScreen: View {
  @Environment(AppState.self) private var app

  var body: some View {
    CardPage {
      if let session = app.session {
        let reference = session.mimicReference
        if let reference {
          TranscriptCard(title: "Reference", recording: reference.take, session: session)
        }
        if let take = app.inspectedTake {
          let clip = SoundClip(take: take, in: session)
          TranscriptCard(title: clip.name, recording: take, session: session)
          if let reference {
            replay(SoundClip(reference: reference), clip)
          }
        }
      }
    }
    .navigationTitle("Transcripts")
  }

  private func replay(_ reference: SoundClip, _ take: SoundClip) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      SequenceButton(
        title: "Reference, \(take.name), reference again", id: "replay",
        items: [reference, take, reference].map { SoundItem(clip: $0) })
      Text("Hear the reference before and after your recording.").font(.subheadline)
        .foregroundStyle(Studio.secondary)
    }
    .card()
  }
}
