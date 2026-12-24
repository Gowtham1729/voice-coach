import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// One word in the reference and the current take.
struct WordComparisonScreen: View {
  @Environment(AppState.self) private var app
  @State private var selected: Int?

  init(word: Int?) { _selected = State(initialValue: word) }

  var body: some View {
    CardPage {
      if let session = app.session, !session.hidesWords, let take = app.inspectedTake,
        let reference = session.mimicReference,
        let data = app.comparisonData,
        let word = data.words.first(where: { $0.id == selected }) ?? data.words.first
      {
        let clips = [SoundClip(reference: reference), SoundClip(take: take, in: session)]
        let text = reference.take.transcription
        header(word, in: data, sentence: text?.text ?? "", total: text?.words.count ?? 0)
        excerpts(word, clips: clips)
        differences(word, takeName: clips[1].name)
        LinkRow(title: "Transcripts", symbol: "text.alignleft") { app.path.append(.transcripts) }
          .card()
      } else {
        NoticeCard(
          symbol: "info.circle", title: "Words can’t be compared",
          text: "This needs clear, timed words in both clips.")
      }
    }
    .navigationTitle("Word comparison")
  }

  private func header(
    _ word: ComparisonData.Word, in data: ComparisonData, sentence: String, total: Int
  ) -> some View {
    let index = data.words.firstIndex(of: word) ?? 0
    return VStack(alignment: .leading, spacing: 6) {
      Eyebrow("Word \(word.id + 1) of \(total)")
      Text(word.text).font(.title.weight(.semibold))
      Text(sentence).foregroundStyle(Studio.secondary)
      Spread {
        step("Previous word", symbol: "chevron.left", to: index - 1, in: data)
        Spacer(minLength: 0)
        step("Next word", symbol: "chevron.right", to: index + 1, in: data)
      }
    }
    .card()
  }

  private func step(
    _ title: String, symbol: String, to index: Int, in data: ComparisonData
  ) -> some View {
    let isPossible = data.words.indices.contains(index)
    return Button {
      app.player.stop()
      selected = data.words[index].id
      app.exploredInComparison(selected)
    } label: {
      HStack(spacing: 8) {
        if symbol == "chevron.left" { Image(systemName: symbol) }
        Text(title)
        if symbol == "chevron.right" { Image(systemName: symbol) }
      }
      .fontWeight(.medium)
      .foregroundStyle(isPossible ? Studio.accent : Studio.secondary)
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityValue(data.words.first { $0.id == selected }?.text ?? "")
    .disabled(!isPossible)
  }

  private func excerpts(_ word: ComparisonData.Word, clips: [SoundClip]) -> some View {
    let items = clips.map { SoundItem.word($0.isReference ? word.reference : word.take, in: $0) }
    return VStack(spacing: 0) {
      ForEach(items, id: \.clip.id) { item in
        ExcerptRow(item: item, word: word.text)
        Divider()
      }
      Spread {
        SequenceButton(
          title: "Play both excerpts",
          spokenTitle: "Play “\(word.text)”, \(clips[0].name), then \(clips[1].name)",
          id: "excerpts", items: items)
        Spacer(minLength: 0)
        Text("Reference first").font(.subheadline).foregroundStyle(Studio.secondary)
          .accessibilityHidden(true)
      }
      .frame(minHeight: 46)
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 6)
    .studioCard(cornerRadius: Phone.cardRadius)
  }

  private func differences(_ word: ComparisonData.Word, takeName: String) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Emphasis").font(.headline)
      Text(emphasis(word, takeName: takeName))
      Text("Length").font(.headline).padding(.top, 6)
      Text(WordDifference.length(word, name: "“\(word.text)”"))
      Button {
        app.path.append(.charts(.emphasis, word: word.id))
      } label: {
        HStack(spacing: 8) {
          Label("Charts", systemImage: "chart.xyaxis.line").fontWeight(.medium)
            .foregroundStyle(Studio.accent)
          Chevron()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
    }
    .card()
  }

  private func emphasis(_ word: ComparisonData.Word, takeName: String) -> String {
    guard let reference = word.referenceEmphasis, let take = word.takeEmphasis else {
      return "The emphasis of this word couldn’t be measured."
    }
    let change = Int(take.rounded()) - Int(reference.rounded())
    if change == 0 { return "Relative to each clip’s speech level, “\(word.text)” was the same." }
    return
      "Relative to each clip’s speech level, “\(word.text)” was \(abs(change)) dB \(change < 0 ? "quieter" : "louder") in \(takeName)."
  }
}

private struct ExcerptRow: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let item: SoundItem
  let word: String

  var body: some View {
    let id = "excerpt-\(item.clip.id)"
    let isPlaying = app.player.isPlaying(label: id)
    HStack(spacing: 8) {
      Button {
        app.player.toggle([item], label: id)
      } label: {
        PlaySymbol(name: isPlaying ? "stop.fill" : "play.fill")
      }
      .buttonStyle(.plain)
      .disabled(!item.clip.isAvailable)
      .accessibilityLabel(isPlaying ? "Stop playback" : "Play “\(word)”, \(item.clip.name)")
      VStack(alignment: .leading, spacing: 2) {
        Text(item.clip.name).fontWeight(.medium)
        Text(Phone.clock(item.end - item.start)).font(.subheadline.monospacedDigit())
          .foregroundStyle(Studio.secondary)
      }
      Spacer(minLength: 12)
      if !size.isAccessibilitySize {
        WaveBars(
          levels: excerpt, color: item.clip.isReference ? Phone.reference : Studio.accent
        )
        .frame(maxWidth: 180).frame(height: 28)
        .accessibilityHidden(true)
      }
    }
    .frame(minHeight: 54)
  }

  private var excerpt: [Float] {
    let levels = app.levels(item.clip.id)
    guard item.clip.duration > 0, !levels.isEmpty else { return [] }
    let count = Double(levels.count)
    let first = max(0, min(Int(item.start / item.clip.duration * count), levels.count - 1))
    let last = min(Int((item.end / item.clip.duration * count).rounded(.up)), levels.count)
    return Array(levels[first..<max(first + 1, last)])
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
      Text("Hear the reference before and after your take.").font(.subheadline)
        .foregroundStyle(Studio.secondary)
    }
    .card()
  }
}
