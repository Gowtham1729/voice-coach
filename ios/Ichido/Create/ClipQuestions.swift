import SwiftUI
import VoiceCoachCore

/// Asks before the full clip goes. Phrases that were saved from it never go with it.
private struct FinishClipQuestion: ViewModifier {
  @EnvironmentObject private var model: AppModel
  @Binding var clip: WorkingClip?
  let onDelete: () -> Void

  func body(content: Content) -> some View {
    content.alert(
      isOnlyCopy ? "Delete the full clip?" : "Delete the working copy?",
      isPresented: Binding(get: { clip != nil }, set: { if !$0 { clip = nil } }), presenting: clip
    ) { clip in
      Button("Cancel", role: .cancel) {}
      Button(isOnlyCopy ? "Delete full clip" : "Delete working copy", role: .destructive) {
        model.deleteClip(clip.id)
        onDelete()
      }
    } message: {
      Text(message($0.source))
    }
  }

  /// Sound from another app exists only here. Everything else has an original.
  private var isOnlyCopy: Bool { clip?.source == .systemAudio }

  private func message(_ source: TakeSource) -> String {
    switch source {
    case .systemAudio:
      "You won’t be able to choose another phrase from this capture. Saved practices and recordings stay in Library."
    case .importedAudio, .importedVideo:
      "The original and your saved practices stay unchanged."
    case .recorded: "Your recording and your saved practices stay unchanged."
    }
  }
}

extension View {
  func finishClipQuestion(
    _ clip: Binding<WorkingClip?>, onDelete: @escaping () -> Void = {}
  ) -> some View {
    modifier(FinishClipQuestion(clip: clip, onDelete: onDelete))
  }
}

/// Offers a clip that was left, and says nothing about the words in it.
struct ResumeClipScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let id: UUID
  @State private var finishing: WorkingClip?

  var body: some View {
    if let clip = model.workingClips.first(where: { $0.id == id }) {
      CardPage {
        ExplainerCard(
          title: "Continue clipping?",
          text:
            "The full clip stays on this iPhone for 24 hours after interruption. Saved phrases stay in Library."
        )
        DockCue(clip.detail)
      }
      .navigationTitle("Clip interrupted")
      .bottomAction {
        VStack(spacing: 6) {
          DockButton(title: "Resume clipping") { model.resumeClip(clip) }
            .disabled(!model.canRecordTake)
          TextButton(title: "Delete full clip…", role: .destructive) { finishing = clip }
        }
      }
      .finishClipQuestion($finishing) { app.path = [] }
    }
  }
}

extension WorkingClip {
  /// "iPhone audio · Kept until 4:12 PM tomorrow", as much as Library may say.
  var detail: String {
    let time = expires.formatted(date: .omitted, time: .shortened)
    let day = Calendar.current.isDateInToday(expires) ? "today" : "tomorrow"
    return "\(source.phoneTitle) · Kept until \(time) \(day)"
  }
}
