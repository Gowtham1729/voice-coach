import SwiftUI
import VoiceCoachCore

/// Asks before the full clip goes. Nothing in Library goes with it.
private struct DeleteClipQuestion: ViewModifier {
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
      "This is the only copy of the captured audio. Saved practices and recordings stay in Library."
    case .importedAudio, .importedVideo:
      "The original and your saved practices stay unchanged."
    case .recorded: "Your recording and your saved practices stay unchanged."
    }
  }
}

extension View {
  func deleteClipQuestion(
    _ clip: Binding<WorkingClip?>, onDelete: @escaping () -> Void = {}
  ) -> some View {
    modifier(DeleteClipQuestion(clip: clip, onDelete: onDelete))
  }
}

/// Offers a clip that was left, and says nothing about the words in it.
struct ResumeClipScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let id: UUID
  @State private var deleting: WorkingClip?

  var body: some View {
    if let clip = model.workingClips.first(where: { $0.id == id }) {
      CardPage {
        ExplainerCard(
          title: "Continue clipping?",
          text:
            "No practice was saved from this clip yet. The full clip stays on this iPhone for 24 hours."
        )
        DockCue(clip.detail)
      }
      .navigationTitle("Clip interrupted")
      .bottomAction {
        VStack(spacing: 6) {
          DockButton(title: "Resume clipping") { model.resumeClip(clip) }
            .disabled(!model.canRecordTake)
          TextButton(title: "Delete full clip…", role: .destructive) { deleting = clip }
        }
      }
      .deleteClipQuestion($deleting) { app.path = [] }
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
