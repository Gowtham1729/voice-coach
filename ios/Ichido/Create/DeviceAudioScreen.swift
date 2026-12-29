import SwiftUI

/// Remembers that Apple's screen-sharing prompt was explained once.
enum DeviceAudioIntro {
  static let key = "ichido.audioPromptExplained"
}

/// Shown once, before Apple's prompt. iPhone can't share sound alone, so the prompt talks about the
/// screen, which is worrying without a reason.
struct DeviceAudioIntroScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel

  var body: some View {
    CardPage {
      ExplainerCard(
        title: "Only audio is saved",
        text: "iOS asks to share your screen. Ichido records only the sound from other apps. Your microphone stays off.")
      ExplainerCard(
        title: "Play your clip",
        text:
          "After you start sharing, switch to the other app and press play. Ichido records up to 90 seconds from the first sound. Some apps block recording.",
        isMain: false)
    }
    .navigationTitle("Record app audio")
    // Leaving takes Cancel then, so the request can't stay open behind another screen.
    .navigationBarBackButtonHidden(model.isRequestingPermission)
    .bottomAction {
      if model.isRequestingPermission {
        DockButton(title: "Cancel", style: .soft, action: model.cancelMimicPreparation)
      } else {
        DockButton(title: "Continue", action: app.continueToSharing)
      }
    }
  }
}

/// Shown while Ichido records another app's sound. The person leaves, plays a clip and comes back.
struct DeviceAudioScreen: View {
  @EnvironmentObject private var model: AppModel
  @State private var confirmsDiscard = false
  @State private var levels: [Float] = []

  private var hasSound: Bool { model.mimicReferenceCaptureElapsed > 0 }

  var body: some View {
    CardPage {
      if hasSound {
        LiveCard(
          title: "Recording app audio", elapsed: model.mimicReferenceCaptureElapsed,
          levels: levels, note: "Stops at 1:30")
      } else {
        ExplainerCard(
          title: "Waiting for app audio", text: "Play the clip in the other app.")
      }
    }
    .bottomAction {
      VStack(spacing: 10) {
        DockCue("Sharing screen · Microphone off")
        if hasSound {
          DockButton(title: "Stop", symbol: "stop.fill", style: .stop) {
            model.stopCapture(model.mimicPreparationID)
          }
        } else {
          DockButton(title: "Cancel", style: .soft, action: model.cancelMimicPreparation)
        }
      }
    }
    .navigationTitle(hasSound ? "App audio" : "Record app audio")
    .navigationBarBackButtonHidden()
    .toolbar {
      if hasSound {
        ToolbarItem(placement: .topBarLeading) {
          Button("Discard…") { confirmsDiscard = true }.tint(Phone.recordText)
        }
      }
    }
    .onChange(of: model.mimicReferenceCaptureElapsed) {
      levels.append(Float(max(0, min(1, (model.mimicReferenceCaptureLevel + 50) / 50))))
    }
    .alert("Discard this capture?", isPresented: $confirmsDiscard) {
      Button("Cancel", role: .cancel) {}
      Button("Discard", role: .destructive, action: model.cancelMimicPreparation)
    } message: {
      Text("This ends sharing and deletes the unsaved audio.")
    }
  }
}

/// The other app played nothing Ichido could hear, so there is nothing to choose from.
struct NoDeviceAudioScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @State private var importing: ImportSource?

  var body: some View {
    CardPage {
      ExplainerCard(
        title: "No audio captured",
        text:
          "Some apps block recording. Try another clip or import one below."
      )
      VStack(spacing: 0) {
        LinkRow(title: "From Files…", symbol: "folder") { importing = .files }
        Divider()
        LinkRow(title: "From Photos…", symbol: "photo") { importing = .photos }
      }
      .card(padding: 12)
    }
    .navigationTitle("Record app audio")
    .bottomAction {
      VStack(spacing: 10) {
        DockCue("You’ll be asked to share your screen again.")
        DockButton(title: "Try again") { model.captureMimicReferencePressed() }
          .disabled(!model.canRecordTake)
      }
    }
    .clipImporter($importing)
  }
}

/// One idea in a short explanation.
struct ExplainerCard: View {
  let title: String
  let text: String
  var isMain = true

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(title).font(isMain ? .title2.weight(.bold) : .headline)
        .accessibilityAddTraits(isMain ? .isHeader : [])
      Text(text).foregroundStyle(Studio.secondary)
    }
    .fixedSize(horizontal: false, vertical: true)
    .card()
  }
}
