import SwiftUI
import VoiceCoachCore

struct SettingsScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @AppStorage(DeleteQuestion.key) private var confirmsDelete = true
  @AppStorage(LibraryWords.key) private var hidesWords = false
  @AppStorage("voiceCoach.autoGenerateTitles") private var namesPractices = false

  private static let version =
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"

  var body: some View {
    let intelligence = SmartTitleGenerator.status
    StudioList {
      Section {
        LanguageRow()
        SpeechModelRow()
      } header: {
        Eyebrow("Transcription")
      } footer: {
        Footnote("Used for new practices.")
      }
      Section {
        Toggle("Ask before deleting a recording", isOn: $confirmsDelete)
        Toggle("Hide words in Library", isOn: $hidesWords)
        Toggle("Name practices from transcripts", isOn: $namesPractices)
          .disabled(intelligence != .available && !namesPractices)
          .onChange(of: namesPractices) { _, isOn in
            if isOn { SmartTitleGenerator.prewarmIfAvailable() }
          }
      } header: {
        Eyebrow("Practices")
      } footer: {
        Footnote("Ichido always asks before deleting a practice. \(intelligence.phoneText)")
      }
      Section {
        LinkRow(title: "How Ichido works", symbol: "questionmark.circle") {
          app.path.append(.howItWorks)
        }
        LinkRow(title: "Sample license", symbol: "doc.text") { app.path.append(.sampleLicense) }
        LabeledContent {
          Text(Self.version)
        } label: {
          RowLabel(title: "Version", symbol: "info.circle")
        }
      } header: {
        Eyebrow("About")
      } footer: {
        Footnote("Recordings and transcripts stay on this iPhone.")
      }
      #if ICHIDO_SCENARIOS
        ScenarioSettingsSection()
      #endif
    }
    .fontWeight(.medium)
    .navigationTitle("Settings")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear { model.refreshSystemTranscriptionStatus() }
  }
}

extension SmartTitleGenerator.Status {
  /// The shared texts are written for the Mac.
  fileprivate var phoneText: String {
    switch self {
    case .available: "Automatic names use Apple Intelligence."
    case .deviceNotEligible:
      "This iPhone doesn’t support Apple Intelligence. You can name practices yourself."
    case .appleIntelligenceNotEnabled:
      "Automatic names need Apple Intelligence. Turn it on in iPhone Settings."
    case .modelNotReady: "Apple Intelligence is still downloading. Automatic names come after that."
    case .unavailable:
      "Automatic names aren’t available right now. You can name practices yourself."
    }
  }
}

struct HowItWorksScreen: View {
  var body: some View {
    CardPage {
      VStack(alignment: .leading, spacing: 28) {
        ExplainerRow(
          "waveform", "Pick something to say",
          "Use a clip of someone you want to sound like, or your own words. That is a practice, and the clip is its reference."
        )
        ExplainerRow(
          "mic", "Listen, then record",
          "Tap Record and say the line. Find your saved recordings in History.")
        ExplainerRow(
          "chart.xyaxis.line", "Hear the difference",
          "Choose Reference, You or Both and tap Play. Open Compare to follow each word as you listen.")
      }
      .card()
      Text(
        "No account. No recording uploads. No analytics. Ichido uses the internet only to download speech models from Apple."
      )
      .font(.subheadline)
      .foregroundStyle(Studio.secondary)
      .padding(.horizontal, 8)
    }
    .navigationTitle("How Ichido works")
  }
}

struct SampleLicenseScreen: View {
  private static let text =
    Bundle.main.url(forResource: "SampleCredits", withExtension: "txt")
    .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    ?? "License information is unavailable."

  var body: some View {
    CardPage { Text(Self.text).font(.footnote).card() }
      .navigationTitle("Sample license")
  }
}
