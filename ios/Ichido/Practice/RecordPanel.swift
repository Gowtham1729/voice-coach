import SwiftUI
import UIKit
import VoiceCoachCore
import VoiceCoachSession

/// The one place that starts and ends a recording. It never moves while a take is being made.
struct RecordPanel: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Environment(\.dynamicTypeSize) private var size
  @State private var confirmsDiscard = false
  /// VoiceOver stays on the main button while that button changes.
  @AccessibilityFocusState private var isFocused: Bool

  var body: some View {
    let recorder = app.recorder
    Group {
      switch recorder.phase {
      case .ready where recorder.microphoneIsDenied: settingsButton
      case .saving:
        Label(size.isAccessibilitySize ? "Saving…" : "Microphone off", systemImage: "mic.slash")
          .foregroundStyle(Studio.secondary)
          .lineLimit(1).minimumScaleFactor(0.6)
          .accessibilityLabel("Microphone off. Saving recording.")
          .frame(maxWidth: .infinity, minHeight: 80)
          .background(Studio.background)
      case .recording:
        LivePanel(
          input: recorder.inputName, elapsed: recorder.elapsed, onStop: recorder.stop,
          onDiscard: { confirmsDiscard = true })
      default: panel
      }
    }
    // The 90-second limit or a call can end the take while the question is open.
    .onChange(of: recorder.isLive) { confirmsDiscard = false }
    .environment(\.panelFocus, $isFocused)
    .onChange(of: focusStep) { _, step in if step != nil { isFocused = true } }
    .frame(maxWidth: 640)
    .frame(maxWidth: .infinity)
    .alert("Discard this recording?", isPresented: $confirmsDiscard) {
      Button("Discard recording", role: .destructive) { recorder.discard() }
      Button("Keep recording", role: .cancel) {}
    } message: {
      Text("The recording will be deleted. You can’t undo this.")
    }
  }

  /// Changes when VoiceOver should move to the new main button. Not in Speak Along, where it would
  /// talk over the first word.
  private var focusStep: String? {
    switch app.recorder.phase {
    case .ready: "ready"
    case .listening: "listening"
    case .countdown: "countdown"
    case .recording: app.recorder.request?.start == .speakAlong ? nil : "recording"
    case .starting, .saving: nil
    }
  }

  private var settingsButton: some View {
    Button {
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
    } label: {
      Label("Open iPhone Settings", systemImage: "gearshape").fontWeight(.semibold)
        .frame(maxWidth: .infinity)
    }
    .mainAction()
    .padding(.horizontal, Phone.margin)
    .padding(.vertical, 10)
    .background(Studio.background)
  }

  private var panel: some View {
    VStack(spacing: 8) {
      switch app.recorder.phase {
      case .listening:
        if size.isAccessibilitySize {
          Label("Reference", systemImage: "mic.slash")
            .font(.subheadline).foregroundStyle(Studio.secondary)
            .lineLimit(1).minimumScaleFactor(0.65)
            .accessibilityLabel("Playing reference. Microphone off. Next, a 2-second countdown.")
        } else {
          caption("Next, a 2-second countdown")
        }
        PanelControl(
          title: "Cancel", symbol: "xmark", style: .quiet, action: app.recorder.cancel
        ) {
          TextButton(title: "Skip to countdown", action: app.recorder.skipToCountdown)
            .lineLimit(size.isAccessibilitySize ? 1 : nil).minimumScaleFactor(0.55)
        }
      case .countdown(let number):
        // The sentence can fill the scroll view. Keep the countdown next to Cancel.
        Label("Recording in \(number)", systemImage: "mic.slash")
          .font(.title2.weight(.semibold).monospacedDigit()).foregroundStyle(Studio.accent)
          .lineLimit(1).minimumScaleFactor(0.5)
          .accessibilityLabel("Microphone off. Recording in \(number).")
        PanelControl(
          title: "Cancel", symbol: "xmark", style: .quiet, action: app.recorder.cancel
        ) {}
      case .starting:
        caption(size.isAccessibilitySize ? "Starting mic…" : "Getting the microphone ready")
          .lineLimit(1).minimumScaleFactor(0.6)
        PanelControl(
          title: "Cancel", symbol: "xmark", style: .quiet, action: app.recorder.cancel
        ) {}
      case .recording: EmptyView()
      case .ready, .saving:
        PanelControl(
          title: "Record", symbol: "mic.fill", style: .record,
          value: app.startMode.sequenceDescription,
          disabled: !model.canRecordTake || app.needsMissingReference, action: app.recordTake
        ) {
          if let session = app.session, session.isMimic { ModePicker(session: session) }
        }
      }
    }
    .controlPanel()
  }

  private func caption(_ text: String) -> some View {
    Text(text).font(.subheadline).foregroundStyle(Studio.secondary)
      .multilineTextAlignment(.center)
  }
}

extension EnvironmentValues {
  @Entry fileprivate var panelFocus: AccessibilityFocusState<Bool>.Binding?
}

extension PracticeStart {
  var sequenceDescription: String {
    switch self {
    case .direct: "Record immediately."
    case .listenAndRepeat: "Reference, then a 2-second countdown."
    case .speakAlong: "2-second countdown, then speak along."
    }
  }
}

/// Stop in the same place as the microphone, with the live input named above it.
struct LivePanel: View {
  let input: String
  var inputSymbol = "mic"
  var elapsed: TimeInterval?
  @Environment(\.dynamicTypeSize) private var size
  let onStop: () -> Void
  let onDiscard: () -> Void

  var body: some View {
    VStack(spacing: 8) {
      if size.isAccessibilitySize, let elapsed {
        Text(Phone.clock(elapsed)).font(.caption.monospacedDigit())
          .accessibilityLabel("Recording, \(Phone.spoken(elapsed)), \(input)")
      } else {
        Label(input, systemImage: inputSymbol).font(.subheadline).foregroundStyle(Studio.secondary)
      }
      PanelControl(title: "Stop", symbol: "stop.fill", style: .live, action: onStop) {
        TextButton(title: "Discard…", role: .destructive, action: onDiscard)
      }
    }
    .controlPanel()
  }
}

/// Keep the primary control within thumb reach, even with a short screen.
private struct PanelControl<Side: View>: View {
  enum Style { case record, live, quiet }

  @Environment(\.dynamicTypeSize) private var size
  @Environment(\.panelFocus) private var focus
  let title: String
  let symbol: String
  let style: Style
  var value = ""
  var disabled = false
  let action: () -> Void
  @ViewBuilder let side: Side

  var body: some View {
    let layout = size.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: 4))
      : AnyLayout(HStackLayout(spacing: 12))
    layout {
      side
      Button(action: action) {
        Label(title, systemImage: symbol)
          .font(.headline).foregroundStyle(ink)
          .lineLimit(1).minimumScaleFactor(0.65)
          .frame(maxWidth: .infinity, minHeight: 54)
          .background(fill, in: Capsule())
      }
      .buttonStyle(PressStyle())
      .disabled(disabled)
      .accessibilityValue(value)
      .panelFocus(focus)
    }
  }

  private var fill: Color {
    switch style {
    case .record: Phone.brand
    case .live: Phone.record
    case .quiet: Phone.soft
    }
  }

  private var ink: Color { style == .quiet ? Studio.accent : .white }
}

extension View {
  @ViewBuilder
  fileprivate func panelFocus(_ focus: AccessibilityFocusState<Bool>.Binding?) -> some View {
    if let focus { accessibilityFocused(focus) } else { self }
  }

  /// The card at the bottom that holds the one recording control.
  fileprivate func controlPanel() -> some View {
    let shape = RoundedRectangle(cornerRadius: Phone.cardRadius, style: .continuous)
    return
      self
      .padding(.top, 10)
      .padding(.bottom, 12)
      .padding(.horizontal, 18)
      .frame(maxWidth: .infinity)
      .background(Studio.surface, in: shape)
      .overlay(shape.stroke(Studio.line, lineWidth: 0.5))
      .padding(.horizontal, 10)
      .padding(.top, 4)
      .background(Studio.background)
  }
}

private struct PressStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
  }
}

/// Changes how the next take starts. Choosing never plays or records.
private struct ModePicker: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.dynamicTypeSize) private var size
  let session: CoachingSession

  var body: some View {
    Menu {
      // Toggles, because a picker shows a title and its detail as two choices.
      ForEach(PracticeStart.allCases) { start in
        Toggle(
          isOn: Binding(
            get: { session.start == start },
            set: { if $0 { model.setStart(start, for: session.id) } })
        ) {
          Text(start.title)
          Text(detail(start))
        }
      }
    } label: {
      HStack(spacing: 8) {
        Text(session.start == .direct ? "Starts immediately" : session.start.title)
          .font(.callout.weight(.medium)).foregroundStyle(Studio.accent)
          .lineLimit(1).minimumScaleFactor(0.55)
        Image(systemName: "chevron.down").font(.footnote.weight(.semibold))
          .foregroundStyle(Studio.accent)
      }
      .padding(.horizontal, size.isAccessibilitySize ? 0 : 6)
      .frame(minHeight: 44)
      .frame(maxWidth: .infinity)
      .contentShape(Rectangle())
    }
    .menuOrder(.fixed)
    .accessibilityLabel("Recording mode")
    .accessibilityValue("\(session.start.title). \(session.start.sequenceDescription)")
  }

  private func detail(_ start: PracticeStart) -> String {
    switch start {
    case .direct: "Record immediately"
    case .listenAndRepeat: "Listen, count down, then speak"
    case .speakAlong: "Count down, then speak with the clip"
    }
  }
}

// MARK: - While a take is being made

/// What is happening right now, in place of the players.
struct LiveCards: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size

  var body: some View {
    let recorder = app.recorder
    let reference = recorder.request?.reference
    switch recorder.phase {
    case .ready: EmptyView()
    case .listening:
      if let reference { ReferenceCard(clip: reference, note: "The microphone is off.") }
    case .countdown: EmptyView()
    case .starting:
      NoticeCard(symbol: "clock", title: "Starting…", text: "Speak when you see Recording.")
    case .recording:
      if recorder.request?.start == .speakAlong, let reference {
        ReferenceCard(clip: reference, note: nil)
      }
      RecordingCard()
      if size.isAccessibilitySize {
        Label(recorder.inputName, systemImage: "mic").font(.subheadline)
          .foregroundStyle(Studio.secondary).padding(.horizontal, 8)
      }
    case .saving:
      if !size.isAccessibilitySize {
        NoticeCard(
          symbol: "clock", title: "Saving…",
          text: app.session?.takes.isEmpty == false
            ? "Your previous recordings are saved." : "Recording stopped.")
      }
    }
  }
}

private struct ReferenceCard: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip
  let note: String?

  var body: some View {
    // Once it has played, the whole clip stays marked as heard while the person finishes.
    let time = app.player.current?.clip.id == clip.id ? app.player.time : clip.duration
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label {
          Text("Reference").foregroundStyle(Studio.ink)
        } icon: {
          Image(systemName: "speaker.wave.2.fill").foregroundStyle(Studio.accent)
        }
        .font(.headline)
        Spacer()
        Text("\(Phone.clock(time)) / \(Phone.clock(clip.duration))").monospacedDigit()
      }
      WaveBars(
        levels: app.levels(clip.id), color: Phone.reference,
        progress: clip.duration > 0 ? time / clip.duration : 1, barWidth: 4, spacing: 1.6
      )
      .frame(height: 68)
      .accessibilityHidden(true)
      if let note { Text(note).font(.subheadline).foregroundStyle(Studio.secondary) }
    }
    .card()
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.updatesFrequently)
  }
}

private struct RecordingCard: View {
  @Environment(AppState.self) private var app

  var body: some View {
    let recorder = app.recorder
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label {
          Text("Recording").foregroundStyle(Studio.ink)
        } icon: {
          Image(systemName: "record.circle.fill").foregroundStyle(Phone.record)
        }
        .font(.headline)
        Spacer()
        Text(Phone.clock(recorder.elapsed)).fontWeight(.semibold).monospacedDigit()
      }
      LiveTrace(levels: recorder.levels).frame(height: 68).accessibilityHidden(true)
      if recorder.isTooLoud {
        Label {
          Text("Too loud. Move back a little.").fontWeight(.medium)
        } icon: {
          Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Phone.warning)
        }
        .font(.subheadline)
      } else {
        Text("Stops at 1:30").font(.subheadline).foregroundStyle(Studio.secondary)
      }
    }
    .card()
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.updatesFrequently)
  }
}

/// Sound as it arrives. It grows from the left, then scrolls.
struct LiveTrace: View {
  let levels: [Float]

  var body: some View {
    Canvas { context, size in
      let step: CGFloat = 5.6
      let visible = max(1, Int(size.width * 0.86 / step))
      let shown = levels.suffix(visible)
      context.fill(
        Path(CGRect(x: 0, y: size.height / 2 - 0.5, width: size.width, height: 1)),
        with: .color(Studio.line))
      for (index, level) in shown.enumerated() {
        let height = max(4, CGFloat(level) * size.height)
        context.fill(
          Path(
            roundedRect: CGRect(
              x: CGFloat(index) * step, y: (size.height - height) / 2, width: 4, height: height),
            cornerRadius: 2), with: .color(Phone.record))
      }
      context.fill(
        Path(CGRect(x: CGFloat(shown.count) * step, y: 0, width: 1.5, height: size.height)),
        with: .color(Studio.ink))
    }
  }
}
