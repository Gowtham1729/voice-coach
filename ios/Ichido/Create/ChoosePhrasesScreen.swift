import SwiftUI
import VoiceCoachCore

extension PracticeClipEditor {
  /// A phone creates one practice at a time. Preserve edits when revisiting another phrase.
  mutating func choosePhrase(_ id: Int) {
    guard clips.contains(where: { $0.id == id }) else { return }
    for other in selectedIDs where other != id { setSelected(other, selected: false) }
    select(id)
  }

  func preview(in audio: SoundClip) -> SoundItem {
    let range = activeSelection
    return SoundItem(clip: audio, range: range.start...max(range.start, range.end))
  }
}

enum PhrasePreview {
  /// Everything that plays only the selection shares this, so all of it shows Pause together.
  static let label = "selection"
}

/// Cuts one phrase out of a longer clip. The handles work as soon as the clip is open. Phrases found
/// later are only offered below them.
struct ChoosePhrasesScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @State private var editor = PracticeClipEditor()
  @State private var asksToKeep = false
  @State private var deleting: WorkingClip?

  private var selection: PracticeClipSelection { editor.activeSelection }

  var body: some View {
    Group {
      if let draft = model.mimicDraft {
        page(draft)
      } else {
        ProgressView("Opening the clip…")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .background(Studio.background)
    .navigationTitle("Choose a phrase")
    .navigationBarTitleDisplayMode(.inline)
    // The swipe back goes with the button, so the question can't be skipped.
    .navigationBarBackButtonHidden()
    .toolbar {
      if model.practiceClipCreationProgress == nil {
        ToolbarItem(placement: .topBarLeading) {
          Button("Back", systemImage: "chevron.left") {
            app.player.stop()
            // Until an import can be read, there is nothing to keep.
            if model.openClip == nil { close() } else { asksToKeep = true }
          }
          .tint(.primary)
        }
      }
    }
    .alert("Keep the full clip?", isPresented: $asksToKeep) {
      Button("Keep for 24 hours") {
        model.keepOpenClip()
        close()
      }
      Button("Delete full clip…", role: .destructive) { deleting = model.openClip }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("No practice was saved from it yet. You can return within 24 hours.")
    }
    .deleteClipQuestion($deleting, onDelete: close)
    .onChange(of: model.mimicDraft?.id, initial: true) {
      guard let draft = model.mimicDraft else { return }
      editor = PracticeClipEditor(clips: model.suggestedPracticeClips, duration: draft.duration)
    }
    .onChange(of: model.mimicDraft?.transcription) { editor.offer(model.suggestedPracticeClips) }
    // A clip that can't be used closes this screen, and an alert says why.
    // A clip that became a practice has moved the destination on, and that practice opens instead.
    .onChange(of: model.mimicIsPreparing) { _, isPreparing in
      if !isPreparing, model.mimicDraft == nil, model.destination == .mimicStart,
        app.path.last == .clip
      {
        app.path.removeLast()
      }
    }
  }

  private func page(_ draft: MimicReferenceDraft) -> some View {
    let audio = SoundClip(
      id: draft.id, url: draft.url, name: draft.sourceName, duration: draft.duration)
    return CardPage {
      TrimCard(audio: audio, peaks: draft.peaks, range: selection, onMove: move) {
        app.player.toggle(part: editor.preview(in: audio), label: PhrasePreview.label)
      }
      if !editor.clips.isEmpty {
        Eyebrow("Suggested phrases").padding(.horizontal, 8).padding(.top, 10)
        phrases(audio)
      }
    }
    .disabled(model.mimicIsPreparing)
    .bottomAction { createButton(draft) }
  }

  private func close() { app.path.removeAll { $0 == .clip } }

  /// Touching a handle, or pushing it past its limit, changes nothing and lets the sound play on.
  private func move(to time: Double, isStart: Bool) {
    var moved = editor
    moved.setBoundary(time, isStart: isStart)
    guard moved.activeSelection != selection else { return }
    app.player.stop()
    editor = moved
  }

  private func phrases(_ audio: SoundClip) -> some View {
    VStack(spacing: 0) {
      ForEach(editor.clips) { clip in
        if clip.id != editor.clips.first?.id { Divider().padding(.leading, 16) }
        PhraseRow(title: clip.text, isSelected: editor.activeID == clip.id) {
          hear(clip.id, in: audio)
        }
      }
      if editor.customIsEdited {
        Divider().padding(.leading, 16)
        // While it is selected, its times are above.
        let isSelected = editor.usesCustomClip
        PhraseRow(
          title: "Your selection",
          detail: isSelected
            ? nil : "\(Phone.clock(editor.custom.start)) – \(Phone.clock(editor.custom.end))",
          isSelected: isSelected
        ) { hear(nil, in: audio) }
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: Phone.cardRadius, style: .continuous))
    .studioCard(cornerRadius: Phone.cardRadius)
  }

  /// Another row is selected and heard from its start. The selected one pauses and goes on.
  private func hear(_ phrase: Int?, in audio: SoundClip) {
    if editor.activeID == phrase {
      app.player.toggle(part: editor.preview(in: audio), label: PhrasePreview.label)
    } else {
      if let phrase { editor.choosePhrase(phrase) } else { editor.returnToCustomClip() }
      app.player.play([editor.preview(in: audio)], label: PhrasePreview.label)
    }
  }

  @ViewBuilder
  private func createButton(_ draft: MimicReferenceDraft) -> some View {
    if model.practiceClipCreationProgress != nil {
      ProgressView("Creating practice…")
        .frame(minHeight: 50)
    } else {
      VStack(spacing: 10) {
        DockCue("Only the selection is saved.")
        DockButton(title: "Create practice") {
          app.player.stop()
          model.createPracticeSessions(draftID: draft.id, selections: [selection])
        }
        .disabled(model.mimicIsPreparing || !selection.isValid(in: editor.duration))
      }
    }
  }
}

/// A phrase that can be selected and heard.
private struct PhraseRow: View {
  @Environment(AppState.self) private var app
  let title: String
  var detail: String?
  let isSelected: Bool
  let action: () -> Void

  var body: some View {
    let isPlaying = isSelected && app.player.isPlaying(label: PhrasePreview.label)
    Button(action: action) {
      HStack(spacing: 12) {
        Image(systemName: isPlaying ? "pause.fill" : "play.fill").foregroundStyle(Studio.accent)
          .frame(minWidth: 24).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(title).fontWeight(.medium).foregroundStyle(Studio.ink)
          if let detail {
            Text(detail).font(.subheadline.monospacedDigit()).foregroundStyle(Studio.secondary)
          }
        }
        Spacer(minLength: 0)
        if isSelected {
          Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Studio.accent)
            .accessibilityHidden(true)
        }
      }
      .multilineTextAlignment(.leading)
      .padding(.horizontal, 16).padding(.vertical, 8)
      .frame(minHeight: 60)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityHint(
      isPlaying ? "Pauses" : isSelected ? "Plays this phrase" : "Selects and plays this phrase"
    )
    .background(isSelected ? Phone.soft.opacity(0.6) : .clear)
  }
}
