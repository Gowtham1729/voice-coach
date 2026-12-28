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
        deleting.map(deleteTitle) ?? "",
        isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
        presenting: deleting
      ) { session in
        Button("Cancel", role: .cancel) {}
        Button("Delete", role: .destructive) { app.deletePractice(session.id) }
      } message: {
        Text(message($0))
      }
  }

  private func deleteTitle(_ session: CoachingSession) -> String {
    switch session.takeCount {
    case 0: session.isSample ? "Delete the sample?" : "Delete practice?"
    case 1: "Delete practice and 1 recording?"
    default: "Delete practice and \(session.takeCount) recordings?"
    }
  }

  private func message(_ session: CoachingSession) -> String {
    let title = model.safeTitle(of: session, inLibrary: app.practiceID != session.id)
    let recordings =
      switch session.takeCount {
      case 0: ""
      case 1: " and its recording"
      default: " and all \(session.takeCount) recordings"
      }
    return [
      "“\(title)”\(recordings) will be deleted.",
      app.recorder.draft(for: session.id) == nil ? nil : "So will the recording not saved yet.",
      session.isSample ? "The sample won’t return." : nil,
    ].compactMap { $0 }.joined(separator: " ")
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
      Button("Cancel", role: .cancel) {}
      Button("Delete", role: .destructive) { app.deleteTake(take.id) }
    } message: { take in
      Text(
        model.isLastPlainTake(take.id, in: session)
          ? "Deleting the only recording also deletes this practice."
          : session.isMimic
            ? "This removes its audio and analysis. The reference and your other recordings stay."
            : "This removes its audio and analysis. Your other recordings stay.")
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
