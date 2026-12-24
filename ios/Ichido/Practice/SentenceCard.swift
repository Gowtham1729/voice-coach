import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// What to say. A timed word can be tapped to hear it, which never changes the retry target.
struct SentenceCard: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let session = app.session {
        saved(session)
      } else if let line = app.newPractice?.line {
        Eyebrow("Your line")
        sentence(AttributedString(line), words: PracticeWords.count(line))
      } else {
        freeSpeech
      }
    }
    .card()
  }

  @ViewBuilder
  private func saved(_ session: CoachingSession) -> some View {
    let transcription = session.mimicReference?.take.transcription
    if session.hidesWords {
      header(session.isMimic ? "Sentence" : "Your line", hides: true)
      sentence("Say it from memory.", words: 4)
    } else if session.isMimic, transcription == nil {
      Eyebrow("Practice by ear")
      Text("No reference transcript").font(.title2.weight(.semibold))
      Text("Listen and record as usual. Word comparisons need timed words in both clips.")
        .foregroundStyle(Studio.secondary)
      if let take = session.mimicReference?.take, !app.recorder.isBusy {
        TranscribeButton(take: take, session: session)
      }
    } else if let transcription {
      header("Sentence", hides: false)
      timed(transcription)
    } else if !session.prompt.isEmpty {
      header("Your line", hides: false)
      sentence(AttributedString(session.prompt), words: PracticeWords.count(session.prompt))
    } else {
      freeSpeech
    }
  }

  @ViewBuilder
  private var freeSpeech: some View {
    Eyebrow("Free speech")
    Text("What’s on your mind?").font(.title2.weight(.semibold))
    Text("Speak for up to 90 seconds. Listen back, then try another take.")
      .foregroundStyle(Studio.secondary)
  }

  @ViewBuilder
  private func header(_ title: String, hides: Bool) -> some View {
    // At the largest sizes the words need the room. More keeps the same action.
    if !size.isAccessibilitySize {
      HStack {
        Eyebrow(title)
        Spacer()
        if !app.recorder.isBusy {
          TextButton(
            title: hides ? "Show words" : "Hide words", symbol: hides ? "eye" : "eye.slash"
          ) { app.setHidesWords(!hides) }
          .padding(.vertical, -10)
        }
      }
    }
  }

  private func sentence(_ text: AttributedString, words: Int) -> some View {
    Text(text)
      .font(words > 14 ? .title3.weight(.semibold) : .title.weight(.semibold))
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
  }

  // MARK: - Timed words

  @ViewBuilder
  private func timed(_ transcription: TranscriptionResult) -> some View {
    let words = transcription.words
    if words.isEmpty {
      sentence(AttributedString(transcription.text), words: PracticeWords.count(transcription.text))
    } else {
      sentence(linked(words), words: words.count)
        .environment(
          \.openURL,
          OpenURLAction { url in
            guard let index = Int(url.lastPathComponent), words.indices.contains(index) else {
              return .discarded
            }
            app.explore(index)
            return .handled
          })
      if let index = app.exploredWord, words.indices.contains(index), !app.recorder.isBusy {
        exploration(index, words[index])
      }
    }
  }

  private func linked(_ words: [TranscriptWord]) -> AttributedString {
    let target = targetIndex
    var result = AttributedString()
    for (index, word) in words.enumerated() {
      if index > 0 { result += " " }
      var part = AttributedString(word.word)
      if !app.recorder.isBusy { part.link = URL(string: "ichido-word://word/\(index)") }
      part.foregroundColor = index == target ? Studio.accent : Studio.ink
      if index == target { part.underlineStyle = .single }
      if index == app.exploredWord { part.backgroundColor = Phone.soft }
      result += part
    }
    return result
  }

  /// The word the next take will be checked on, also while that take is being recorded.
  private var targetIndex: Int? {
    if let request = app.recorder.request { return request.target?.referenceWordIndex }
    if case .suggestion(let suggestion) = app.insight {
      return suggestion.target.referenceWordIndex
    }
    return nil
  }

  private func exploration(_ index: Int, _ word: TranscriptWord) -> some View {
    let clean = PracticeWords.clean(word.word)
    return Spread {
      if let items = app.wordItems(index) {
        SequenceButton(
          title: "Play “\(clean)”",
          spokenTitle: "Play “\(clean)”, "
            + items.map(\.clip.name).joined(separator: ", then "),
          id: "explored", items: items)
      }
      Spacer(minLength: 0)
      if app.comparison?.pairs.contains(where: { $0.referenceIndex == index }) == true {
        TextButton(title: "Word comparison") { app.path.append(.wordComparison(index)) }
      }
    }
    .font(.callout)
  }
}

/// Retry, download or an explanation, whichever fits the state of speech recognition.
struct TranscribeButton: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let take: PracticeSession
  let session: CoachingSession

  /// Names the language when it isn't the practice's own.
  private var title: String {
    model.isSwitchingLanguage(of: session)
      ? "Transcribe in \(model.settingsLanguage)" : "Retry transcription"
  }

  var body: some View {
    if model.isAnalyzing {
      HStack(spacing: 10) {
        ProgressView()
        Text("Transcribing…").foregroundStyle(Studio.secondary)
      }
      .frame(minHeight: 44)
    } else {
      switch model.systemTranscriptionStatus {
      case .ready:
        TextButton(title: title, symbol: "arrow.clockwise") {
          app.player.stop()
          model.retranscribe(
            take, sessionID: session.id, isReference: session.mimicReference?.take.id == take.id)
        }
      default:
        SpeechModelRow()
      }
    }
  }
}

extension PracticeWords {
  static func count(_ text: String) -> Int { text.split(whereSeparator: \.isWhitespace).count }
}
