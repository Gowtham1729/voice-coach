import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Numbers with a plain sentence each. They describe a take and never grade it.
struct MeasurementsScreen: View {
  @Environment(AppState.self) private var app
  let id: UUID

  @State private var showsAdvanced = false

  var body: some View {
    if let session = app.session, let take = session.takes.first(where: { $0.id == id }),
      let listening = app.listening, listening.id == id
    {
      CardPage {
        TakePlots(listening: listening, recording: take).card()
        numbers(take.result.metrics, name: session.name(of: id)).card()
      }
      .recordingPage(
        listening, take: take, session: session, title: "Measurements", isMeasurements: true)
    }
  }

  private func numbers(_ metrics: VoiceMetrics, name: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Eyebrow(name)
      measurement(
        "Typical pitch", metrics.medianPitchHz.map { "\(Int($0.rounded())) Hz" },
        "The middle of your pitch in this recording.")
      Divider()
      measurement(
        "Pitch range", metrics.pitchRangeSemitones.map { "\(number($0)) semitones" },
        "How far your voice moved between low and high.")
      Divider()
      measurement(
        "Pauses", "\(metrics.internalPauseCount)",
        metrics.internalPauseCount == 0
          ? "No pauses between your first and last word."
          : "\(Int(metrics.meanInternalPauseMs.rounded())) ms on average.")
      Divider()
      measurement(
        "Loudness at phrase end", "\(Phone.signed(metrics.phraseDecayDB)) dB",
        "The end of the phrase compared with its start.")
      Divider()
      measurement(
        "Average loudness", "\(number(metrics.meanLoudnessDBFS)) dBFS",
        "The level in the recording. It also depends on your distance from the microphone.")
      Divider()
      DisclosureGroup("Advanced", isExpanded: $showsAdvanced) {
        measurement(
          "Harmonics-to-noise ratio", metrics.hnrDB.map { "\(number($0)) dB" },
          "Compares the regular part of your voice with the noisy part, such as breath. Room noise changes it too."
        )
      }
      .foregroundStyle(Studio.ink)
      .padding(.vertical, 14)
      Footnote("These numbers describe one recording. They don’t grade your speech.")
        .font(.footnote)
    }
  }

  private func measurement(_ title: String, _ value: String?, _ text: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Spread {
        Text(title).fontWeight(.medium)
        Spacer(minLength: 8)
        Text(value ?? "Not measured").monospacedDigit()
          .foregroundStyle(value == nil ? Studio.secondary : Studio.ink)
      }
      Text(text).font(.subheadline).foregroundStyle(Studio.secondary)
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(.vertical, 14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  private func number(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(1)))
  }
}
