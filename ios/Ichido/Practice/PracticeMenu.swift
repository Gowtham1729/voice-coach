import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// What can be done with the reference and with the whole practice. A recording has its own menu
/// where it is opened.
struct PracticeMenu: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let session: CoachingSession
  @State private var renaming: CoachingSession?
  @State private var deleting: CoachingSession?

  /// Not while a recording is being saved or transcribed.
  private var canChange: Bool { model.canModifySession(session.id) }

  var body: some View {
    Menu("More", systemImage: "ellipsis") {
      if let reference = session.mimicReference {
        Section("Reference") {
          Menu("Speed", systemImage: "gauge.with.dots.needle.50percent") { SpeedPicker() }
          Button("Full player", systemImage: "waveform") { app.path.append(.referencePlayer) }
            .disabled(!SoundClip(reference: reference).isAvailable)
          if !session.hidesWords {
            Button("Transcript", systemImage: "text.alignleft") {
              app.path.append(.referenceTranscript)
            }
          }
        }
      }
      Section("Practice") {
        let usable = session.takes.reversed().filter(app.canUseAsReference)
        if !usable.isEmpty {
          Menu("Use as reference…", systemImage: "quote.bubble") {
            ForEach(usable) { take in
              Button(session.name(of: take.id)) { app.useAsReference(take) }
            }
          }
        }
        if session.hidesWords {
          Button("Show words", systemImage: "eye") { app.setHidesWords(false) }
        } else {
          if session.canHideWords {
            Button("Hide words", systemImage: "eye.slash") { app.setHidesWords(true) }
          }
          Button("Rename", systemImage: "pencil") { renaming = session }
        }
        if session.archived {
          Button("Restore", systemImage: "tray.and.arrow.up") { app.restore(session.id) }
        } else {
          Button("Archive", systemImage: "archivebox") { app.archive(session.id) }
            .disabled(!canChange)
        }
        Button("Delete practice…", systemImage: "trash", role: .destructive) { deleting = session }
          .tint(Phone.recordText)
          .disabled(!canChange)
      }
    }
    .modifier(PracticeQuestions(renaming: $renaming, deleting: $deleting))
  }
}

extension CoachingSession {
  /// Free speech has no sentence to remember.
  var canHideWords: Bool { !prompt.isEmpty || mimicReference?.take.transcription != nil }
  var isSample: Bool { state?.sampleID == SamplePractice.id }

  /// Named by the date it was made, now or by an earlier version.
  var hasDefaultName: Bool {
    !isMimic && prompt.isEmpty && state?.isNamedByHand != true
      && ["Free speech · ", "Recording · "].contains { name.hasPrefix($0) }
  }
}
