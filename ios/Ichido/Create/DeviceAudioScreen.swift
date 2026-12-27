import SwiftUI

/// Shown while Ichido records another app's sound. The person leaves, plays a clip and comes back.
struct DeviceAudioScreen: View {
  @EnvironmentObject private var model: AppModel
  @State private var confirmsDiscard = false
  @State private var levels: [Float] = []

  private var hasSound: Bool { model.mimicReferenceCaptureElapsed > 0 }

  var body: some View {
    CardPage {
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Label {
            Text(hasSound ? "Recording app audio" : "Waiting for sound")
          } icon: {
            Image(systemName: "speaker.wave.2.fill").foregroundStyle(Studio.accent)
          }
          .font(.headline)
          Spacer()
          if hasSound {
            Text(
              Duration.seconds(model.mimicReferenceCaptureElapsed)
                .formatted(.time(pattern: .minuteSecond))
            )
            .fontWeight(.semibold).monospacedDigit()
          }
        }
        LiveTrace(levels: levels).frame(height: 68).accessibilityHidden(true)
        Text("Your microphone is off.").font(.subheadline).foregroundStyle(Studio.secondary)
      }
      .card()
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.updatesFrequently)
      VStack(alignment: .leading, spacing: 14) {
        if !hasSound { Text("Open another app and play your clip. Then come back here.") }
        Text("Only sound from other apps is saved. Recording stops at 1:30.")
        Text("Tap Stop to choose the part you want to practice.")
      }
      .foregroundStyle(Studio.secondary)
      .padding(.horizontal, 8)
      .padding(.top, 8)
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      LivePanel(
        input: "iPhone audio", inputSymbol: "speaker.wave.2",
        onStop: { model.captureMimicReferencePressed() },
        onDiscard: {
          if hasSound { confirmsDiscard = true } else { model.cancelMimicPreparation() }
        })
    }
    .navigationTitle("Record iPhone audio")
    .navigationBarBackButtonHidden()
    .onChange(of: model.mimicReferenceCaptureElapsed) {
      levels.append(Float(max(0, min(1, (model.mimicReferenceCaptureLevel + 50) / 50))))
    }
    .alert("Discard this clip?", isPresented: $confirmsDiscard) {
      Button("Discard clip", role: .destructive, action: model.cancelMimicPreparation)
      Button("Keep recording", role: .cancel) {}
    } message: {
      Text("The recording will be deleted. You can’t undo this.")
    }
  }
}

/// Remembers that Apple's screen-sharing prompt was explained once.
enum DeviceAudioIntro {
  static let key = "ichido.audioPromptExplained"
}

/// Shown before Apple's prompt until the first clip is recorded. iPhone can't share sound alone, so
/// the prompt talks about the screen, which is worrying without a reason.
struct DeviceAudioIntroScreen: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    CardPage {
      VStack(alignment: .leading, spacing: 28) {
        VStack(alignment: .leading, spacing: 8) {
          Text("Apple will ask to share your screen").font(.title2.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
          Text("iPhone has no way to share only the sound, so Apple asks about the whole screen.")
            .foregroundStyle(Studio.secondary)
        }
        ExplainerRow(
          "speaker.wave.2", "Ichido takes only the sound",
          "It never receives a picture of your screen.")
        ExplainerRow(
          "mic.slash", "Your microphone stays off",
          "Ichido records what your apps play, not your voice or the room.")
        ExplainerRow(
          "lock.iphone", "The clip stays on this iPhone", "Recording ends when you tap Stop.")
      }
      .card()
    }
    .navigationTitle("Record iPhone audio")
    .bottomAction {
      Button(action: { model.captureMimicReferencePressed() }) {
        Text("Continue").fontWeight(.semibold).frame(maxWidth: .infinity)
      }
      .mainAction()
      .disabled(model.isRequestingPermission)
    }
  }
}
