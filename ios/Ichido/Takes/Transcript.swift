import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Recognized text on its own card, with copy and a careful way to replace it.
struct TranscriptCard: View {
  @EnvironmentObject private var model: AppModel
  let title: String
  let recording: PracticeSession
  let session: CoachingSession
  @State private var copied = false
  @State private var asksReplace = false

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Eyebrow(title)
      if session.hidesWords {
        Text("Words are hidden in this practice.").foregroundStyle(Studio.secondary)
      } else if let text = recording.transcription?.text {
        Text(text).font(.title3.weight(.medium)).textSelection(.enabled)
        if model.isAnalyzing {
          HStack(spacing: 10) {
            ProgressView()
            Text("Transcribing…").foregroundStyle(Studio.secondary)
          }
          .frame(minHeight: 44)
        } else {
          actions(text)
        }
      } else {
        Text("No transcript").font(.title3.weight(.medium))
        TranscribeButton(take: recording, session: session)
      }
    }
    .card()
    .replaceTranscriptQuestion(isPresented: $asksReplace, recording: recording, session: session)
  }

  private var isReference: Bool { session.mimicReference?.take.id == recording.id }

  private var copyLabel: String {
    if isReference { return copied ? "Copied reference transcript" : "Copy reference transcript" }
    return copied ? "Copied transcript" : "Copy transcript"
  }

  private func actions(_ text: String) -> some View {
    Spread {
      TextButton(title: copied ? "Copied" : "Copy", symbol: copied ? "checkmark" : "doc.on.doc") {
        Platform.copy(text)
        copied = true
        Task {
          try? await Task.sleep(for: .seconds(2))
          copied = false
        }
      }
      .accessibilityLabel(copyLabel)
      Spacer(minLength: 0)
      if model.systemTranscriptionStatus.isReady {
        TextButton(title: "Transcribe again", symbol: "arrow.clockwise") { asksReplace = true }
          .accessibilityLabel(isReference ? "Transcribe reference again" : "Transcribe again")
      }
    }
  }
}

/// The words of the reference, which can be long, copied or recognized wrongly.
struct ReferenceTranscriptScreen: View {
  @Environment(AppState.self) private var app

  var body: some View {
    CardPage {
      if let session = app.session, let reference = session.mimicReference {
        TranscriptCard(title: "Reference", recording: reference.take, session: session)
      }
    }
    .navigationTitle("Transcript")
  }
}

extension View {
  /// Asks before the recognized text of one clip is replaced.
  func replaceTranscriptQuestion(
    isPresented: Binding<Bool>, recording: PracticeSession, session: CoachingSession
  ) -> some View {
    modifier(
      ReplaceTranscriptQuestion(isPresented: isPresented, recording: recording, session: session))
  }
}

private struct ReplaceTranscriptQuestion: ViewModifier {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Binding var isPresented: Bool
  let recording: PracticeSession
  let session: CoachingSession

  func body(content: Content) -> some View {
    content.alert("Transcribe \(name) again?", isPresented: $isPresented) {
      Button("Transcribe again") {
        app.player.stop()
        model.retranscribe(recording, sessionID: session.id, isReference: isReference)
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(question)
    }
  }

  private var isReference: Bool { session.mimicReference?.take.id == recording.id }

  private var name: String {
    isReference ? "the reference" : session.name(of: recording.id)
  }

  /// The language in Settings is used, so a practice made in the wrong one can be corrected.
  private var question: String {
    let text = recording.transcription?.text.prefix(120) ?? ""
    var parts = [
      "Ichido listens again in \(model.settingsLanguage) and replaces this text: “\(text)”"
    ]
    if isReference { parts.append("Word comparisons will change too.") }
    if model.isSwitchingLanguage(of: session) {
      parts.append("Later recordings in this practice will also use \(model.settingsLanguage).")
    }
    return parts.joined(separator: " ")
  }
}
