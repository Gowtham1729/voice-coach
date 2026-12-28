import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// What to say, with the original voice when there is one. While the microphone is on, only the
/// words stay.
struct PracticeHeader: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let isLive: Bool

  var body: some View {
    if let session = app.session {
      if let reference = session.mimicReference {
        referenceCard(reference, session)
      } else if !session.prompt.isEmpty {
        line(session.prompt, session)
      } else if !isLive {
        heading(session.hasDefaultName ? "Free speech" : model.safeTitle(of: session))
      }
    } else if let line = app.newPractice?.line {
      self.line(line, nil)
    } else if !isLive {
      heading("Free speech")
    }
  }

  private func heading(_ text: String) -> some View {
    Text(text).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
      .padding(.bottom, 6)
  }

  private func referenceCard(_ reference: MimicReference, _ session: CoachingSession) -> some View {
    let clip = SoundClip(reference: reference)
    return VStack(alignment: .leading, spacing: 10) {
      Text(source(reference, session)).font(.subheadline).foregroundStyle(Studio.secondary)
      if session.hidesWords {
        hiddenWords
      } else if let text = reference.take.transcription?.text {
        sentence(text)
      } else {
        Text("No reference transcript").font(.title3.weight(.semibold))
        if !isLive { TranscribeButton(take: reference.take, session: session) }
      }
      if !isLive, clip.isAvailable {
        SeekableWave(clip: clip, height: 40)
        PlayReferenceButton(clip: clip)
      }
    }
    .card()
  }

  private func line(_ text: String, _ session: CoachingSession?) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("Your line").font(.subheadline).foregroundStyle(Studio.secondary)
      if session?.hidesWords == true { hiddenWords } else { sentence(text) }
    }
    .card()
  }

  @ViewBuilder
  private var hiddenWords: some View {
    sentence("Say it from memory.")
    if !isLive { TextButton(title: "Show words", symbol: "eye") { app.setHidesWords(false) } }
  }

  private func sentence(_ text: String) -> some View {
    Text(text)
      .font(PracticeWords.count(text) > 14 ? .title3.weight(.semibold) : .title2.weight(.bold))
      .fixedSize(horizontal: false, vertical: true)
  }

  private func source(_ reference: MimicReference, _ session: CoachingSession) -> String {
    guard !session.isSample else { return "Reference · English · Synthetic voice" }
    return "Reference · \(reference.take.takeSource.phoneTitle)"
  }
}

private struct PlayReferenceButton: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip

  var body: some View {
    let isPlaying = app.player.isPlaying(clip)
    SoftButton(
      title: isPlaying ? "Pause reference" : "Play reference",
      symbol: isPlaying ? "pause.fill" : "play.fill"
    ) { app.player.toggle(clip) }
  }
}

/// Shown while the full clip a practice came from is still on this iPhone.
struct SavedPhraseCard: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let clip: WorkingClip
  let hidesWords: Bool
  @State private var finishing: WorkingClip?

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Phrase saved · Full clip on this iPhone").font(.subheadline)
        .foregroundStyle(Studio.secondary)
      // Choosing a phrase shows the words, so this waits until they are shown again.
      if !hidesWords {
        SoftButton(title: "Choose another phrase") {
          app.path = []
          model.resumeClip(clip)
        }
        .disabled(!model.canRecordTake)
      }
      TextButton(title: "Finish clipping…") { finishing = clip }.frame(maxWidth: .infinity)
    }
    .card()
    .finishClipQuestion($finishing)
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

extension TakeSource {
  /// Where a sound came from, without anything that was said in it.
  var phoneTitle: String {
    switch self {
    case .systemAudio: "iPhone audio"
    case .importedAudio: "Imported audio"
    case .importedVideo: "Imported video"
    case .recorded: "Your recording"
    }
  }
}
