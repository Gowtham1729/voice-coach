import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Rename and delete questions, shared by the Library and an open practice.
struct PracticeQuestions: ViewModifier {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Binding var renaming: CoachingSession?
  @Binding var deleting: CoachingSession?
  @State private var name = ""

  func body(content: Content) -> some View {
    content
      .onChange(of: renaming?.id) {
        // The old name may be the hidden words, so it isn't filled in then.
        if let renaming {
          let isMasked =
            model.safeTitle(of: renaming, inLibrary: true) != PracticeCatalog.title(of: renaming)
          name = isMasked ? "" : PracticeCatalog.title(of: renaming)
        } else {
          name = ""
        }
      }
      .alert(
        "Rename practice",
        isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }),
        presenting: renaming
      ) { session in
        TextField("Name", text: $name)
        Button("Cancel", role: .cancel) {}
        Button("Rename") { model.rename(session.id, to: name) }
      }
      .alert(
        "Delete practice?",
        isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
        presenting: deleting
      ) { session in
        Button("Delete practice", role: .destructive) { app.deletePractice(session.id) }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text(message($0))
      }
  }

  private func message(_ session: CoachingSession) -> String {
    let title = model.safeTitle(of: session, inLibrary: app.practiceID != session.id)
    let takes = session.takeCount == 1 ? "1 recording" : "\(session.takeCount) recordings"
    var parts = session.isMimic ? ["its reference"] : []
    if session.takeCount > 0 { parts.append(takes) }
    if app.recorder.draft(for: session.id) != nil { parts.append("an unsaved recording") }
    let list = parts.formatted(.list(type: .and))
    return "“\(title)” will be deleted with \(list). You can’t undo this."
  }
}

private struct DeleteTakeQuestion: ViewModifier {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Binding var isPresented: Bool
  let take: PracticeSession?
  let session: CoachingSession

  func body(content: Content) -> some View {
    content.alert(
      take.map { "Delete \(session.name(of: $0.id))?" } ?? "", isPresented: $isPresented,
      presenting: take
    ) { take in
      Button("Delete recording", role: .destructive) { app.deleteTake(take.id) }
      Button("Cancel", role: .cancel) {}
    } message: { take in
      Text(
        model.isLastPlainTake(take.id, in: session)
          ? "Deleting the only recording also deletes this practice. You can’t undo this."
          : session.isMimic
            ? "The reference and your other recordings stay. You can’t undo this."
            : "Your other recordings stay. You can’t undo this.")
    }
  }
}

extension View {
  func deleteTakeQuestion(
    isPresented: Binding<Bool>, take: PracticeSession?, session: CoachingSession
  ) -> some View {
    modifier(DeleteTakeQuestion(isPresented: isPresented, take: take, session: session))
  }
}
