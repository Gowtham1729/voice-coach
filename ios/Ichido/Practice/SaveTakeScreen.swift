import SwiftUI

/// Shown in place of Practice while a recording waits to be saved.
struct SaveTakeScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let draft: TakeDraft
  @Binding var confirmsLeaving: Bool
  @State private var confirmsDiscard = false
  @State private var openingFailed = false

  var body: some View {
    let recorder = app.recorder
    let hasAudio = recorder.hasAudio(draft)
    let isSafe = recorder.canRecover(draft)
    CardPage {
      VStack(alignment: .leading, spacing: 12) {
        Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(
          Phone.warning
        )
        .accessibilityHidden(true)
        Text(isSafe ? "This recording isn’t saved yet" : "Recording not saved").font(.title2.bold())
        Text(explanation(hasAudio: hasAudio, isSafe: isSafe)).foregroundStyle(Studio.secondary)
        if let clip = app.unsaved?.clip, clip.id == draft.id, hasAudio {
          Divider()
          PlayerRow(clip: clip)
        }
      }
      .card()
      if app.session?.takes.isEmpty == false {
        Text("Your previous recordings are still saved.").foregroundStyle(Studio.secondary)
          .padding(.horizontal, 8)
      }
    }
    .task(id: draft.id) { await app.loadUnsaved() }
    .bottomAction {
      VStack(spacing: 6) {
        if hasAudio {
          Button {
            app.player.stop()
            Task { await recorder.retry(draft) }
          } label: {
            Text("Retry saving").fontWeight(.semibold).frame(maxWidth: .infinity)
          }
          .mainAction()
          .disabled(!model.canRecordTake)
        } else {
          Button("Try opening again") {
            if recorder.hasAudio(draft) {
              Task { await app.loadUnsaved(reload: true) }
            } else {
              openingFailed = true
            }
          }
          .alert("Still can’t open this recording", isPresented: $openingFailed) {
            Button("OK", role: .cancel) {}
          } message: {
            Text("Try again later. Discarding deletes this recording.")
          }
        }
        TextButton(title: "Discard recording…", role: .destructive) { confirmsDiscard = true }
      }
    }
    .alert("Discard this recording?", isPresented: $confirmsDiscard) {
      Button("Discard recording", role: .destructive) { discard() }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("The recording will be deleted. You can’t undo this.")
    }
    .alert("Recording not saved", isPresented: $confirmsLeaving) {
      Button("Discard recording", role: .destructive) {
        discard()
        app.path = []
      }
      Button("Stay", role: .cancel) {}
    } message: {
      Text("Leaving now may lose this recording.")
    }
  }

  private func discard() { app.recorder.discard(draft) }

  private func explanation(hasAudio: Bool, isSafe: Bool) -> String {
    guard hasAudio else {
      return "The recording couldn’t be opened. Try again before discarding it."
    }
    guard isSafe else { return "Leaving now may lose this recording." }
    let state =
      app.recorder.retriedDraftID == draft.id
      ? "Still not saved. The draft is on this iPhone." : "There’s a draft on this iPhone."
    return Self.isStorageLow
      ? "\(state) Free up space, then tap Retry saving." : "\(state) Tap Retry saving."
  }

  private static var isStorageLow: Bool {
    let values = try? URL.homeDirectory.resourceValues(
      forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    return (values?.volumeAvailableCapacityForImportantUsage).map { $0 < 200_000_000 } ?? false
  }
}
