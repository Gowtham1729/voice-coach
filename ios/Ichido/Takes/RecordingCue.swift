import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// At most one useful thing about a recording, under its words, with the sound to judge it by.
struct RecordingCue: View {
  @Environment(AppState.self) private var app
  let take: PracticeSession
  let session: CoachingSession
  let listening: RecordingListening

  var body: some View {
    switch app.insight(for: take) {
    case .check(let check): checkCue(check)
    case .suggestion(let suggestion): suggestionCue(suggestion)
    case .result(let result): resultNote(result)
    case .observation(let text, let range):
      VStack(alignment: .leading, spacing: 4) {
        note(text)
        PreviewButton(title: "Hear this part", id: "observation", items: [.part(range, in: clip)])
      }
    case .notice(let text): note(text)
    case nil: EmptyView()
    }
  }

  private var clip: SoundClip { SoundClip(take: take, in: session) }

  private func note(_ text: String) -> some View {
    Text(text).foregroundStyle(Studio.secondary).fixedSize(horizontal: false, vertical: true)
  }

  /// Names what the other transcript says, because this one is on screen.
  @ViewBuilder
  private func checkCue(_ check: MimicHeardDifference) -> some View {
    if let word = listening.data?.places.first(where: { $0.id == check.referenceIndex }) {
      CueButton(
        symbol: "text.quote",
        text: listening.voice == .reference
          ? "Your transcript reads “\(word.takeText)”."
          : "The reference reads “\(word.text)”.",
        hint: "The transcript may be wrong. Plays “\(word.text)”, then “\(word.takeText)”."
      ) {
        listening.compare(word)
      } menu: {
        SkipButton(listening: listening, word: word)
      }
    }
  }

  private func suggestionCue(_ suggestion: WordSuggestion) -> some View {
    CueButton(
      symbol: "chart.xyaxis.line", text: suggestion.title, showsChevron: true,
      hint: "\(suggestion.reason) Shows the chart."
    ) {
      listening.showSuggestion(suggestion)
    } menu: {
      Button("Skip suggestion", systemImage: "minus.circle") { app.skip(.suggestion, for: take) }
    }
    .onAppear { app.sawSuggestion(for: take.id) }
  }

  private func resultNote(_ result: RetryResult) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      note(sentences(result))
      // Only a word that was found in both recordings can be played.
      if let earlier = app.recording(result.sourceID),
        let source = app.clip(result.sourceID), let from = result.sourceRange,
        let range = result.takeRange
      {
        PreviewButton(
          title: "Compare “\(result.word)” with \(source.name)",
          spokenTitle: "Play “\(result.word)”, \(source.name), then \(clip.name)",
          id: "result",
          items: [.word(from, in: source, of: earlier), .word(range, in: clip, of: take)])
      }
    }
  }
}

private func sentences(_ result: RetryResult) -> String {
  guard let detail = result.detail else { return result.title }
  return result.title + (result.title.hasSuffix(".") ? " " : ". ") + detail
}

/// Skips the one piece of advice about a word, or brings it back.
struct SkipButton: View {
  @Environment(AppState.self) private var app
  let listening: RecordingListening
  let word: ComparisonData.Word?

  var body: some View {
    if let take = app.recording(listening.id) {
      if let skip = app.undoable(for: take) {
        Button(
          skip == .check ? "Show check" : "Show suggestion", systemImage: "arrow.uturn.backward"
        ) {
          listening.menuClosed()
          app.undoSkip(skip)
        }
      } else if let word {
        switch app.insight(for: take) {
        case .check(let check) where check.referenceIndex == word.id:
          skipButton("Skip check", .check, take)
        case .suggestion(let suggestion) where suggestion.target.referenceWordIndex == word.id:
          skipButton("Skip suggestion", .suggestion, take)
        default: EmptyView()
        }
      }
    }
  }

  private func skipButton(_ title: String, _ skip: Skippable, _ take: PracticeSession) -> some View
  {
    Button(title, systemImage: "minus.circle") {
      listening.menuClosed()
      app.skip(skip, for: take)
    }
  }
}

/// One quiet line that does what it says. Holding it offers to skip it.
private struct CueButton<Actions: View>: View {
  let symbol: String
  let text: String
  var showsChevron = false
  let hint: String
  let action: () -> Void
  @ViewBuilder let menu: Actions

  var body: some View {
    Menu {
      menu
    } label: {
      HStack(alignment: .firstTextBaseline, spacing: 9) {
        Image(systemName: symbol).foregroundStyle(Studio.accent).accessibilityHidden(true)
          .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        Text(text).foregroundStyle(Studio.secondary)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        if showsChevron { Chevron() }
      }
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    } primaryAction: {
      action()
    }
    .buttonStyle(.plain)
    .accessibilityHint(hint)
    .accessibilityActions { menu }
  }
}

/// Plays one part of a clip, or one word in two of them, and leaves the full clip where it was.
struct PreviewButton: View {
  @Environment(AppState.self) private var app
  let title: String
  /// Names what will be heard, in order.
  var spokenTitle: String?
  let id: String
  let items: [SoundItem]

  var body: some View {
    let isPlaying = app.player.isPlaying(label: id)
    TextButton(title: isPlaying ? "Stop" : title, symbol: isPlaying ? "stop.fill" : "ear") {
      app.player.preview(items, label: id)
    }
    .accessibilityLabel(isPlaying ? "Stop playback" : spokenTitle ?? title)
    .disabled(!items.allSatisfy { $0.clip.isAvailable })
  }
}
