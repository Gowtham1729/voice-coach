import SwiftUI

/// Shown while Ichido records another app's sound. The person leaves, plays a clip and comes back.
struct DeviceAudioScreen: View {
  @EnvironmentObject private var model: AppModel
  @State private var confirmsDiscard = false

  private var hasSound: Bool { model.mimicReferenceCaptureElapsed > 0 }

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          SectionEyebrow(text: "New practice")
          Text(hasSound ? "Recording iPhone audio" : "Now play your clip")
            .font(.title.weight(.medium))
          Text("Open another app and play the clip. Come back here and tap Stop when it ends.")
          Text(
            "The clip starts at the first sound and can be 90 seconds long. Ichido keeps only the sound, not your screen. Some apps don’t let their sound be recorded."
          )
          .font(.subheadline)
          .foregroundStyle(Studio.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .padding(.top, 24)
      }
      controls
    }
    .background(Studio.background)
    .alert("Discard this clip?", isPresented: $confirmsDiscard) {
      Button("Discard clip", role: .destructive, action: model.cancelMimicPreparation)
      Button("Keep recording", role: .cancel) {}
    } message: {
      Text("It won’t be saved.")
    }
  }

  private var controls: some View {
    VStack(spacing: 14) {
      HStack(spacing: 10) {
        Circle().fill(.red).frame(width: 9, height: 9).accessibilityHidden(true)
        Text(vcDuration(model.mimicReferenceCaptureElapsed)).font(.headline.monospacedDigit())
          .accessibilityLabel("Recorded, \(Int(model.mimicReferenceCaptureElapsed)) seconds")
        LiveMeterView(
          level: model.mimicReferenceCaptureLevel, accessibilityName: "iPhone audio level")
      }
      ZStack {
        RoundAction(title: "Stop", symbol: "stop.fill", color: .red) {
          model.captureMimicReferencePressed()
        }
        HStack {
          Button("Discard") {
            if hasSound { confirmsDiscard = true } else { model.cancelMimicPreparation() }
          }
          .frame(minHeight: 44)
          Spacer()
        }
      }
    }
    .padding(.horizontal, 20)
    .padding(.top, 14)
    .padding(.bottom, 8)
    .frame(maxWidth: .infinity)
    .transportBarBackground()
  }
}

/// Shown before Apple's prompt until the first clip is recorded. iPhone can't share sound alone, so
/// the prompt talks about the screen, which is worrying without a reason.
struct DeviceAudioIntroScreen: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 32) {
        VStack(alignment: .leading, spacing: 12) {
          Text("Apple will ask to share your screen").font(.title.weight(.medium))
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
          "lock.iphone", "The clip stays on this iPhone",
          "Recording ends when you tap Stop.")
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(24)
    }
    .safeAreaInset(edge: .bottom) {
      Button(action: { model.captureMimicReferencePressed() }) {
        Text("Continue").fontWeight(.semibold).frame(maxWidth: .infinity)
      }
      .mainAction()
      .disabled(model.isRequestingPermission)
      .padding(.horizontal, 24).padding(.vertical, 12)
      .background(Studio.background)
    }
    .background(Studio.background)
    .navigationTitle("Record iPhone audio")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar(.hidden, for: .tabBar)
  }
}
