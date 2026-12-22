import SwiftUI
import VoiceCoachCore

/// Pick the sentences to practice from one clip. Each one becomes its own practice.
struct ClipScreen: View {
  @EnvironmentObject private var model: AppModel
  @State private var editor = PracticeClipEditor()

  private var selections: [PracticeClipSelection] { editor.creationSelections }
  private var canCreate: Bool {
    model.mimicDraft != nil && !model.mimicIsPreparing && !selections.isEmpty
      && selections.allSatisfy { $0.isValid(in: editor.duration) }
  }

  var body: some View {
    Group {
      if let draft = model.mimicDraft {
        ScrollView {
          VStack(alignment: .leading, spacing: 16) {
            Text(
              editor.clips.isEmpty
                ? "Drag the handles to choose the part you want to practice."
                : "Choose the phrases to practice. Drag the handles to adjust one."
            )
            .foregroundStyle(Studio.secondary)
            PracticeAudioSelector(draft: draft, editor: $editor)
              .disabled(model.mimicIsPreparing)
            if editor.clips.isEmpty, draft.transcription == nil {
              Label(
                "Couldn’t suggest phrases, because there’s no transcript for this clip.",
                systemImage: "info.circle"
              )
              .font(.subheadline)
              .foregroundStyle(Studio.secondary)
            }
          }
          .padding(Studio.pagePadding)
        }
        .safeAreaInset(edge: .bottom) { createBar(draft) }
      } else {
        ProgressView(
          model.mimicIsFindingPhrases ? "Finding phrases…" : "Opening the clip…"
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .background(Studio.background)
    .navigationTitle(model.mimicDraft?.sourceName ?? "New practice")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.hidden, for: .tabBar)
    .navigationBarBackButtonHidden(model.practiceClipCreationProgress != nil)
    .onChange(of: model.mimicDraft?.id, initial: true) {
      editor = PracticeClipEditor(
        clips: model.suggestedPracticeClips, duration: model.mimicDraft?.duration ?? 0)
    }
    // A clip that can't be used closes this screen, and an alert says why.
    .onChange(of: model.mimicIsPreparing) { _, preparing in
      if !preparing, model.mimicDraft == nil { model.returnFromCreateSheet() }
    }
  }

  private func createBar(_ draft: MimicReferenceDraft) -> some View {
    VStack(spacing: 10) {
      if let progress = model.practiceClipCreationProgress {
        ProgressView("Creating \(progress.completed + 1) of \(progress.total)…")
          .frame(minHeight: 50)
      } else {
        Button {
          model.stopPlayback()
          model.createPracticeSessions(draftID: draft.id, selections: selections)
        } label: {
          Text(selections.count > 1 ? "Create \(selections.count) practices" : "Create practice")
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
        .mainAction()
        .disabled(!canCreate)
      }
    }
    .padding(.horizontal, Studio.pagePadding)
    .padding(.vertical, 10)
    .frame(maxWidth: .infinity)
    .background(Studio.background)
  }
}

extension View {
  /// Opens the clip screen on top of the screen it was started from. Back cancels it.
  func choosesClip(when canShow: Bool, model: AppModel) -> some View {
    navigationDestination(
      isPresented: Binding(
        get: { canShow && model.destination == .mimicStart },
        set: { shown in
          guard !shown, model.destination == .mimicStart else { return }
          model.cancelMimicPreparation()
          model.returnFromCreateSheet()
        })
    ) { ClipScreen() }
  }
}
