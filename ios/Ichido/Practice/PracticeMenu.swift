import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Actions grouped by what they affect: the selected take, then the whole practice.
struct PracticeMenu: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let session: CoachingSession
  @State private var sharing: PracticeSession?
  @State private var deletingTake = false
  @State private var renaming: CoachingSession?
  @State private var deleting: CoachingSession?

  /// Not while a take is being saved or transcribed.
  private var canChange: Bool { model.canModifySession(session.id) }

  var body: some View {
    Menu("More", systemImage: "ellipsis") {
      if !app.pair.isEmpty {
        Menu("Full player", systemImage: "waveform") {
          ForEach(app.pair, id: \.id) { recording in
            if let clip = app.clip(recording.id) {
              Button(clip.name) {
                app.player.open(clip)
                app.path.append(.playback(clip.id))
              }
              .disabled(!clip.isAvailable)
            }
          }
        }
      }
      if let take = app.take {
        let name = session.name(of: take.id)
        Menu(name, systemImage: "mic") {
          Button("Details", systemImage: "info.circle") {
            app.path.append(.takeDetails(take.id))
          }
          Button("Share \(name)…", systemImage: "square.and.arrow.up") { sharing = take }
          // Choosing a phrase shows the words, so this waits until they are shown again.
          if !session.hidesWords {
            Button("Use as reference…", systemImage: "waveform") {
              app.player.stop()
              model.useAsMimicReference(take)
            }
          }
          Button("Delete \(name)…", systemImage: "trash", role: .destructive) {
            if model.asksBeforeDeleting(take.id, in: session) {
              deletingTake = true
            } else {
              app.deleteTake(take.id)
            }
          }
          .tint(Phone.recordText)
          .disabled(!canChange)
        }
      }
      Section("Practice") {
        if session.hidesWords {
          Button("Show words", systemImage: "eye") { app.setHidesWords(false) }
        } else {
          if session.canHideWords {
            Button("Hide words", systemImage: "eye.slash") { app.setHidesWords(true) }
          }
          if app.take != nil || session.isMimic {
            Button("Transcripts", systemImage: "text.alignleft") { app.path.append(.transcripts) }
          }
          Button("Rename", systemImage: "pencil") { renaming = session }
        }
        if session.archived {
          Button("Restore", systemImage: "tray.and.arrow.up") { app.restore(session.id) }
        } else {
          Button("Archive", systemImage: "archivebox") { app.archive(session.id) }
            .disabled(!canChange)
        }
        Button(deleteTitle, systemImage: "trash", role: .destructive) { deleting = session }
          .tint(Phone.recordText)
          .disabled(!canChange)
      }
    }
    .sheet(item: $sharing) { ShareTakeSheet(take: $0, session: session) }
    .deleteTakeQuestion(isPresented: $deletingTake, take: app.take, session: session)
    .modifier(PracticeQuestions(renaming: $renaming, deleting: $deleting))
  }

  private var deleteTitle: String {
    switch session.takeCount {
    case 0: "Delete practice…"
    case 1: "Delete practice (1 recording)…"
    default: "Delete practice (\(session.takeCount) recordings)…"
    }
  }
}

extension CoachingSession {
  /// Free speech has no sentence to remember.
  var canHideWords: Bool { !prompt.isEmpty || mimicReference?.take.transcription != nil }
}
