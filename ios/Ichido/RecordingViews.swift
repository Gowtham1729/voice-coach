import SwiftUI
import VoiceCoachCore

/// Stop, the time and the microphone level, or the wait while a take is analyzed.
struct RecordingBar: View {
  @EnvironmentObject private var model: AppModel
  @State private var confirmsDiscard = false

  var body: some View {
    VStack(spacing: 14) {
      if model.isRecording {
        HStack(spacing: 10) {
          Circle().fill(.red).frame(width: 9, height: 9).accessibilityHidden(true)
          Text(vcDuration(model.elapsed)).font(.headline.monospacedDigit())
            .accessibilityLabel("Recording, \(Int(model.elapsed)) seconds")
          LiveMeterView(level: model.liveLevel)
        }
        ZStack {
          RoundAction(
            title: "Stop", symbol: "stop.fill", color: .red, action: model.recordButtonPressed)
          HStack {
            Button("Discard") { confirmsDiscard = true }
              .frame(minHeight: 44)
            Spacer()
          }
        }
      } else {
        ProgressView("Analyzing…").frame(minHeight: 90)
      }
    }
    .padding(.horizontal, 20)
    .padding(.top, 14)
    .padding(.bottom, 8)
    .frame(maxWidth: .infinity)
    .transportBarBackground()
    .alert("Discard this recording?", isPresented: $confirmsDiscard) {
      Button("Discard recording", role: .destructive, action: model.discardRecording)
      Button("Keep recording", role: .cancel) {}
    } message: {
      Text("It won’t be saved.")
    }
  }
}

/// Recording a new practice. It covers the tabs, so nothing else can be tapped by mistake.
struct NewRecordingScreen: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          SectionEyebrow(text: model.pendingPrompt == nil ? "New practice" : "Your line")
          Text(model.pendingPrompt ?? "Say anything you want to practice.")
            .font(.title.weight(.medium))
            .foregroundStyle(model.pendingPrompt == nil ? Studio.secondary : Studio.ink)
            .fixedSize(horizontal: false, vertical: true)
          Text("Recording stops by itself after 90 seconds.")
            .font(.subheadline)
            .foregroundStyle(Studio.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .padding(.top, 24)
      }
      RecordingBar()
    }
    .background(Studio.background)
  }
}

/// Adds a take to an open practice that has no reference.
struct RecordTakeButton: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    Button(action: record) {
      Label("Record take", systemImage: "mic.fill")
        .fontWeight(.semibold)
        .lineLimit(1)
        .frame(minHeight: 32)
    }
    .buttonStyle(.borderedProminent)
    .buttonBorderShape(.capsule)
    .tint(Color("BrandFill"))
    .disabled(model.isRequestingPermission)
  }

  private func record() {
    model.stopPlayback()
    model.recordButtonPressed()
  }
}
