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

/// A row has one action for its text, time and checkmark.
struct ChoosePhrasesScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @State private var editor = PracticeClipEditor()
  @State private var confirmsDiscard = false
  /// Sound recorded from another app exists only here. A file or a video is still where it was.
  private var isOnlyCopy: Bool { model.mimicDraft?.source == .systemAudio }

  private var selection: PracticeClipSelection { editor.activeSelection }

  var body: some View {
    Group {
      if let draft = model.mimicDraft {
        page(draft)
      } else {
        ProgressView(model.mimicIsFindingPhrases ? "Finding phrases…" : "Opening the clip…")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
    .background(Studio.background)
    .navigationTitle("Choose a phrase")
    .navigationBarTitleDisplayMode(.inline)
    .navigationBarBackButtonHidden(model.practiceClipCreationProgress != nil || isOnlyCopy)
    .toolbar {
      if isOnlyCopy, model.practiceClipCreationProgress == nil {
        ToolbarItem(placement: .topBarLeading) {
          Button("Back", systemImage: "chevron.left") { confirmsDiscard = true }
        }
      }
    }
    .alert("Discard this clip?", isPresented: $confirmsDiscard) {
      Button("Discard clip", role: .destructive) { app.path.removeAll { $0 == .clip } }
      Button("Keep clip", role: .cancel) {}
    } message: {
      Text("The recording will be deleted. You can’t undo this.")
    }
    .onChange(of: model.mimicDraft?.id, initial: true) {
      guard let draft = model.mimicDraft else { return }
      editor = PracticeClipEditor(clips: model.suggestedPracticeClips, duration: draft.duration)
    }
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
    CardPage {
      trimCard(draft)
      if editor.clips.isEmpty {
        if draft.transcription == nil {
          Text("Without a transcript, choose the part by ear.")
            .foregroundStyle(Studio.secondary).padding(.horizontal, 8)
        }
      } else {
        Eyebrow("Tap a phrase to listen").padding(.horizontal, 8).padding(.top, 10)
        phrases(draft)
        if !editor.usesCustomClip {
          TextButton(title: "Choose a different part") {
            app.player.stop()
            editor.chooseCustomClip()
          }
          .padding(.horizontal, 8)
        }
      }
    }
    .disabled(model.mimicIsPreparing)
    .bottomAction { createButton(draft) }
  }

  private func trimCard(_ draft: MimicReferenceDraft) -> some View {
    let range = editor.activeSelection
    return VStack(alignment: .leading, spacing: 14) {
      VStack(alignment: .leading, spacing: 4) {
        Text(draft.sourceName).font(.title3.weight(.semibold)).lineLimit(2)
        Text(
          editor.usesCustomClip
            ? "Drag the handles to choose the part to practice."
            : "Drag the handles to adjust the selected phrase."
        )
        .foregroundStyle(Studio.secondary)
      }
      TrimTrack(peaks: draft.peaks, duration: draft.duration, range: range, clip: preview(draft).clip) {
        move(to: $0, isStart: $1)
      }
      Spread {
        BoundaryButton(name: "Start", value: range.start) { move(to: $0, isStart: true) }
        Spacer(minLength: 0)
        BoundaryButton(name: "End", value: range.end) { move(to: $0, isStart: false) }
      }
      SequenceButton(
        title: "Play selection", id: "selection", items: [preview(draft)])
    }
    .card()
  }

  private func move(to time: Double, isStart: Bool) {
    app.player.stop()
    editor.setBoundary(time, isStart: isStart)
  }

  private func preview(_ draft: MimicReferenceDraft) -> SoundItem {
    let audio = SoundClip(id: draft.id, url: draft.url, name: "Selection", duration: draft.duration)
    return editor.preview(in: audio)
  }

  private func phrases(_ draft: MimicReferenceDraft) -> some View {
    VStack(spacing: 0) {
      ForEach(editor.clips) { clip in
        let selected = editor.activeID == clip.id
        let range = editor.selection(for: clip)
        Button {
          editor.choosePhrase(clip.id)
          app.player.play([preview(draft)], label: "selection")
        } label: {
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
              Text(clip.text).fontWeight(.medium).foregroundStyle(Studio.ink)
              Text("\(Phone.clock(range.start)) – \(Phone.clock(range.end))")
                .font(.subheadline).foregroundStyle(Studio.secondary)
            }
            Spacer(minLength: 0)
            if selected {
              Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Studio.accent)
                .accessibilityHidden(true)
            }
          }
          .multilineTextAlignment(.leading)
          .padding(.horizontal, 16).padding(.vertical, 8)
          .frame(minHeight: 64)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(clip.text)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(selected ? "Plays this phrase again" : "Selects and plays this phrase")
        .background(selected ? Phone.soft.opacity(0.6) : .clear)
        if clip.id != editor.clips.last?.id { Divider().padding(.leading, 16) }
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: Phone.cardRadius, style: .continuous))
    .studioCard(cornerRadius: Phone.cardRadius)
  }

  @ViewBuilder
  private func createButton(_ draft: MimicReferenceDraft) -> some View {
    if model.practiceClipCreationProgress != nil {
      ProgressView("Creating practice…")
        .frame(minHeight: 50)
    } else {
      Button {
        app.player.stop()
        model.createPracticeSessions(draftID: draft.id, selections: [selection])
      } label: {
        Text("Create practice")
          .fontWeight(.semibold).frame(maxWidth: .infinity)
      }
      .mainAction()
      .disabled(model.mimicIsPreparing || !selection.isValid(in: editor.duration))
    }
  }
}

/// The whole clip with two handles around the part that will be practiced.
private struct TrimTrack: View {
  @Environment(AppState.self) private var app
  let peaks: [Float]
  let duration: Double
  let range: PracticeClipSelection
  let clip: SoundClip
  let onMove: (_ time: Double, _ isStart: Bool) -> Void
  /// Where each handle was when its drag began. A cancelled drag never reports an end, so a new
  /// one is known by its first touch.
  @State private var origins: [Bool: (touch: CGPoint, value: Double)] = [:]

  private let handleWidth: CGFloat = 13

  var body: some View {
    GeometryReader { geometry in
      let width = geometry.size.width
      let height = geometry.size.height
      let left = TimelineScale.x(for: range.start, duration: duration, width: width)
      let right = TimelineScale.x(for: range.end, duration: duration, width: width)
      ZStack(alignment: .topLeading) {
        WaveBars(levels: peaks, color: Phone.reference, barWidth: 3, spacing: 2)
          .padding(.vertical, 6)
        RoundedRectangle(cornerRadius: 5).fill(Studio.accent.opacity(0.13))
          .overlay(RoundedRectangle(cornerRadius: 5).stroke(Studio.accent, lineWidth: 2))
          .frame(width: max(0, right - left), height: height)
          .offset(x: left)
          .allowsHitTesting(false)
        if app.player.isPlaying(label: "selection") {
          Rectangle().fill(Studio.ink).frame(width: 1.5, height: height)
            .offset(x: TimelineScale.x(for: app.player.time, duration: duration, width: width))
            .accessibilityHidden(true)
        }
        handle(isStart: true, x: left + handleWidth / 2, width: width, height: height)
        handle(isStart: false, x: right - handleWidth / 2, width: width, height: height)
      }
    }
    .frame(height: 84)
  }

  private func handle(isStart: Bool, x: CGFloat, width: CGFloat, height: CGFloat) -> some View {
    let value = isStart ? range.start : range.end
    return RoundedRectangle(cornerRadius: 5).fill(Studio.accent)
      .frame(width: handleWidth, height: height)
      .frame(width: 44, height: height)
      .contentShape(Rectangle())
      .position(x: x, y: height / 2)
      .gesture(
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
          .onChanged { drag in
            if origins[isStart]?.touch != drag.startLocation {
              origins[isStart] = (drag.startLocation, value)
            }
            let start = origins[isStart]?.value ?? value
            onMove(start + Double(drag.translation.width / max(width, 1)) * duration, isStart)
          }
          .onEnded { _ in origins[isStart] = nil }
      )
      .accessibilityElement()
      .accessibilityLabel(isStart ? "Selection start" : "Selection end")
      .accessibilityValue(Phone.spoken(value))
      .accessibilityAdjustableAction { direction in
        onMove(value + (direction == .increment ? 0.1 : -0.1), isStart)
      }
  }
}

/// Moves one end in small steps, for people who can't drag precisely.
private struct BoundaryButton: View {
  let name: String
  let value: Double
  let onChange: (Double) -> Void
  @State private var isAdjusting = false

  var body: some View {
    Button {
      isAdjusting = true
    } label: {
      Text("\(name)  \(Phone.clock(value))").fontWeight(.medium).monospacedDigit()
        .foregroundStyle(Studio.accent)
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
        .background(Phone.soft, in: Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("\(name), \(Phone.spoken(value))")
    .popover(isPresented: $isAdjusting) {
      Stepper(
        "\(name)  \(Phone.clock(value))",
        onIncrement: { onChange(value + 0.1) }, onDecrement: { onChange(value - 0.1) }
      )
      .monospacedDigit()
      .padding(20)
      .frame(minWidth: 260)
      .presentationCompactAdaptation(.popover)
    }
  }
}
