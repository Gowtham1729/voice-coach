import SwiftUI
import UIKit
import VoiceCoachCore
import VoiceCoachSession

/// The transcript of the voice that is listened to, large enough to read along. Tapping a word
/// plays only that word.
struct RecordingWords: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let listening: RecordingListening
  let take: PracticeSession
  let session: CoachingSession
  let data: ComparisonData?
  @State private var copied = 0
  @State private var showsCopied = false

  var body: some View {
    let spoken = listening.take
    ScrollViewReader { reader in
      CenteredPage {
        VStack(alignment: .leading, spacing: Phone.cardSpacing) {
          if let notice { PageNotice(symbol: notice.symbol, text: notice.text) }
          if !session.hidesWords, let spoken {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 24) {
              TranscriptReading(
                recording: spoken, session: session, data: data, listening: listening
              ) {
                copied += 1
              }
              if data != nil || session.mimicReference == nil {
                RecordingCue(take: take, session: session, listening: listening)
              }
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            // A little above the middle looks centered over the player.
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let reference = untimedReference {
              TranscribeButton(take: reference, session: session, title: "Transcribe reference")
                .padding(.horizontal, 10)
            }
            Spacer(minLength: 0)
          }
          // Without words to read, the recording still has a chart to look at.
          if session.hidesWords || take.transcription == nil && listening.voice == .recording {
            TakePlots(listening: listening, recording: take).card()
            Spacer(minLength: 0)
          }
        }
        .padding(.horizontal, Phone.margin)
        .padding(.vertical, 8)
      }
      .overlay(alignment: .bottom) {
        if showsCopied {
          Text("Copied").font(.subheadline.weight(.medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Studio.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(Color(uiColor: .separator)))
            .padding(.bottom, 10)
            .allowsHitTesting(false)
            // Announced when it is copied.
            .accessibilityHidden(true)
        }
      }
      .sensoryFeedback(.success, trigger: copied)
      .task(id: copied) {
        guard copied > 0 else { return }
        showsCopied = true
        try? await Task.sleep(for: .seconds(1.6))
        if !Task.isCancelled { showsCopied = false }
      }
      .onChange(of: listening.token) { _, token in
        if let token { reader.scrollTo(token) }
      }
    }
  }

  private var notice: (symbol: String, text: String)? {
    if session.hidesWords, session.mimicReference == nil {
      return ("eye.slash", "Words are hidden.")
    }
    if session.isPartial(take.id), !session.hidesWords {
      return ("info.circle", CompareProblem.stoppedEarly.message)
    }
    guard let problem = app.compareProblem(for: take.id) else { return nil }
    return (session.hidesWords ? "eye.slash" : "info.circle", problem.message)
  }

  /// Offered beside the recording, because without it nothing can be compared.
  private var untimedReference: PracticeSession? {
    guard listening.voice == .recording, let reference = session.mimicReference?.take,
      reference.transcription?.words.isEmpty ?? true, take.transcription != nil
    else { return nil }
    return reference
  }
}

/// One line about the whole page, without a card.
struct PageNotice: View {
  let symbol: String
  let text: String

  var body: some View {
    Label {
      Text(text).fixedSize(horizontal: false, vertical: true)
    } icon: {
      Image(systemName: symbol)
    }
    .font(.subheadline)
    .foregroundStyle(Studio.secondary)
    .padding(.horizontal, 10)
    .padding(.vertical, 12)
  }
}

/// What one voice says. Its words belong to nobody else, even when they are almost the same.
private struct TranscriptReading: View {
  @EnvironmentObject private var model: AppModel
  let recording: PracticeSession
  let session: CoachingSession
  let data: ComparisonData?
  let listening: RecordingListening
  let onCopy: () -> Void
  @State private var asksReplace = false
  @ScaledMetric(relativeTo: .title) private var scale: CGFloat = 1

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let transcript = recording.transcription {
        if transcript.words.isEmpty || listening.clip?.isAvailable != true {
          plain(transcript.text)
        } else {
          Sentence(
            words: transcript.words.map(\.word), voice: listening.voice,
            name: name, data: data, listening: listening
          ) { actions(for: $0) }
        }
        if model.isAnalyzing {
          HStack(spacing: 10) {
            ProgressView()
            Text("Transcribing…").foregroundStyle(Studio.secondary)
          }
          .frame(minHeight: 44)
        }
      } else {
        Text("No transcript").foregroundStyle(Studio.secondary)
        TranscribeButton(take: recording, session: session)
      }
    }
    .replaceTranscriptQuestion(isPresented: $asksReplace, recording: recording, session: session)
  }

  private var name: String { listening.clip?.name ?? "" }

  /// Without times there is no word to play, so the text itself carries the actions.
  private func plain(_ text: String) -> some View {
    Menu {
      actions(for: nil)
    } label: {
      Text(text).font(
        .system(
          size: SentenceStyle.size(words: PracticeWords.count(text), scale: scale),
          weight: .semibold)
      )
      .foregroundStyle(Studio.ink)
      .multilineTextAlignment(.leading)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .buttonStyle(.plain)
    .accessibilityHint("Shows transcript actions")
  }

  @ViewBuilder
  private func actions(for word: ComparisonData.Word?) -> some View {
    if let word {
      CompareWordButton(word: word, listening: listening)
      Divider()
    }
    if let text = recording.transcription?.text {
      Button("Copy transcript", systemImage: "doc.on.doc") {
        listening.menuClosed()
        Platform.copy(text)
        onCopy()
        UIAccessibility.post(notification: .announcement, argument: "Copied")
      }
    }
    if model.systemTranscriptionStatus.isReady, !model.isAnalyzing,
      listening.clip?.isAvailable == true
    {
      Button("Transcribe again…", systemImage: "arrow.clockwise") {
        listening.menuClosed()
        asksReplace = true
      }
    }
    SkipButton(listening: listening, word: word)
  }
}

/// Names the word, or both words when the two transcripts read differently.
struct CompareWordButton: View {
  let word: ComparisonData.Word
  let listening: RecordingListening

  var body: some View {
    Button(title, systemImage: "ear") { listening.compare(word) }
  }

  private var title: String {
    word.isDifferent
      ? "“\(word.text)” then “\(word.takeText)”" : "Compare “\(word.text(in: listening.voice))”"
  }
}

enum SentenceStyle {
  /// Long speech gets smaller letters, so more of it stays in view.
  static func size(words: Int, scale: CGFloat) -> CGFloat {
    (words >= 40 ? 22 : words >= 17 ? 26 : 31) * min(scale, 1.7)
  }
}

/// Every word is its own button. A tap plays it, a hold or a second tap opens its menu.
private struct Sentence<Actions: View>: View {
  let words: [String]
  let voice: Voice
  let name: String
  let data: ComparisonData?
  let listening: RecordingListening
  @ViewBuilder let actions: (ComparisonData.Word?) -> Actions

  @ScaledMetric(relativeTo: .title) private var scale: CGFloat = 1

  var body: some View {
    let places = Dictionary(
      (data?.places ?? []).map { ($0.token(in: voice), $0) },
      uniquingKeysWith: { first, _ in first })
    let selected = listening.token
    let isPlaying = listening.heardVoice == voice
    let points = SentenceStyle.size(words: words.count, scale: scale)
    WordFlow(spacing: points * 0.21, lineSpacing: points * 0.14) {
      ForEach(words.indices, id: \.self) { index in
        WordButton(
          text: words[index], label: PracticeWords.clean(words[index]), name: name,
          isSelected: index == selected, isPlaying: isPlaying && index == selected,
          isDifferent: places[index]?.isDifferent ?? false,
          offersMenu: listening.offersMenu(for: index)
        ) {
          listening.hear(index)
        } actions: {
          actions(places[index])
        }
        .id(index)
      }
    }
    .font(.system(size: points, weight: .semibold))
    .tracking(-0.02 * points)
    .accessibilityElement(children: .contain)
    .accessibilityLabel("\(name) transcript")
  }
}

/// A word that plays. The same control stands in the sentence and above the pitch chart.
struct WordButton<Actions: View>: View {
  let text: String
  let label: String
  let name: String
  let isSelected: Bool
  let isPlaying: Bool
  var isDifferent = false
  let offersMenu: Bool
  let play: () -> Void
  @ViewBuilder let actions: Actions

  var body: some View {
    WordMenu(offersMenu: offersMenu, play: play) {
      word
    } actions: {
      actions
    }
    .accessibilityLabel(
      isPlaying ? "Stop word playback" : offersMenu ? "“\(label)” actions" : "Hear “\(label)”"
    )
    .accessibilityValue(
      isDifferent ? "\(name), different in the two transcripts" : name
    )
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  private var word: some View {
    Text(text)
      .underline(isSelected || isDifferent, pattern: isSelected ? .solid : .dot)
      .foregroundStyle(isSelected ? Studio.accent : isDifferent ? Studio.secondary : Studio.ink)
      .multilineTextAlignment(.leading)
      .background {
        if isPlaying {
          RoundedRectangle(cornerRadius: 5).fill(Phone.dockTint).padding(-2)
        }
      }
      .contentShape(Rectangle().inset(by: -4))
  }
}

/// A tap plays, and a hold opens the menu. Once the word was tapped, another tap opens it too.
struct WordMenu<Face: View, Actions: View>: View {
  let offersMenu: Bool
  let play: () -> Void
  @ViewBuilder let label: Face
  @ViewBuilder let actions: Actions

  var body: some View {
    Group {
      if offersMenu {
        Menu {
          actions
        } label: {
          label
        }
      } else {
        Menu {
          actions
        } label: {
          label
        } primaryAction: {
          play()
        }
      }
    }
    .buttonStyle(.plain)
    .accessibilityActions { actions }
  }
}

/// Words in lines, the way a paragraph sets them.
private struct WordFlow: Layout {
  let spacing: CGFloat
  let lineSpacing: CGFloat

  func makeCache(subviews: Subviews) -> [CGSize] { subviews.map { $0.sizeThatFits(.unspecified) } }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGSize])
    -> CGSize
  {
    let frames = frames(in: proposal.width ?? .infinity, subviews, cache)
    return CGSize(
      width: proposal.width ?? frames.map(\.maxX).max() ?? 0,
      height: frames.map(\.maxY).max() ?? 0)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout [CGSize]
  ) {
    for (subview, frame) in zip(subviews, frames(in: bounds.width, subviews, cache)) {
      subview.place(
        at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
        proposal: ProposedViewSize(frame.size))
    }
  }

  /// The word that moves down, so the last word never stands on a line by itself.
  private func lonelyWord(in width: CGFloat, _ sizes: [CGSize]) -> Int? {
    var x: CGFloat = 0
    var lines = [0]
    for size in sizes {
      if x > 0, x + size.width > width {
        x = 0
        lines.append(0)
      }
      x += size.width + spacing
      lines[lines.count - 1] += 1
    }
    guard lines.count > 1, lines.last == 1, lines[lines.count - 2] > 2,
      let last = sizes.last, sizes[sizes.count - 2].width + spacing + last.width <= width
    else { return nil }
    return sizes.count - 2
  }

  private func frames(in width: CGFloat, _ subviews: Subviews, _ sizes: [CGSize]) -> [CGRect] {
    var origin = CGPoint.zero
    var lineHeight: CGFloat = 0
    let alone = lonelyWord(in: width, sizes)
    return zip(subviews, sizes).enumerated().map { index, word in
      let (subview, ideal) = word
      // A word wider than the page may still break.
      let size =
        ideal.width > width
        ? subview.sizeThatFits(ProposedViewSize(width: width, height: nil)) : ideal
      if origin.x > 0, origin.x + size.width > width || index == alone {
        origin = CGPoint(x: 0, y: origin.y + lineHeight + lineSpacing)
        lineHeight = 0
      }
      defer {
        origin.x += size.width + spacing
        lineHeight = max(lineHeight, size.height)
      }
      return CGRect(origin: origin, size: size)
    }
  }
}
