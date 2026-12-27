import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// What to say. A timed word can be tapped to hear it, which never changes the retry target.
struct SentenceCard: View {
  @Environment(AppState.self) private var app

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
    .card(padding: 12)
  }

  @ViewBuilder
  private func saved(_ session: CoachingSession) -> some View {
    let transcription = session.mimicReference?.take.transcription
    if session.hidesWords {
      if !app.recorder.isBusy {
        TextButton(title: "Show words", symbol: "eye") { app.setHidesWords(false) }
      }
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
      timed(transcription)
    } else if !session.prompt.isEmpty {
      sentence(AttributedString(session.prompt), words: PracticeWords.count(session.prompt))
    } else {
      freeSpeech
    }
  }

  @ViewBuilder
  private var freeSpeech: some View {
    if !app.recorder.isBusy, let take = app.take {
      if let text = take.transcription?.text, !text.isEmpty {
        Eyebrow("Transcript")
        Text(text).font(.title3).lineLimit(3)
        TextButton(title: "View transcript") { app.path.append(.transcripts) }
      } else {
        Text("Free speech").font(.title2.weight(.semibold))
        Text("Listen back or record another version.").foregroundStyle(Studio.secondary)
      }
    } else {
      Text("What’s on your mind?").font(.title2.weight(.semibold))
      Text("Speak for up to 90 seconds. Listen back and try again.")
        .foregroundStyle(Studio.secondary)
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
        SpeechModelRow(showsUnavailable: true)
      }
    }
  }
}

extension PracticeWords {
  static func count(_ text: String) -> Int { text.split(whereSeparator: \.isWhitespace).count }
}
