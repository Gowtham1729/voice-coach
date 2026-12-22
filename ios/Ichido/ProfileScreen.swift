import SwiftUI
import VoiceCoachCore

struct ProfileScreen: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    NavigationStack {
      StudioList {
        Section("Your practice") {
          LabeledContent(
            "Practices", value: model.sessions.count { !$0.isEmptyLegacy }, format: .number)
          LabeledContent("Takes", value: model.totalTakeCount, format: .number)
          LabeledContent(
            "Time recorded",
            value: Duration.seconds(model.userRecordedDuration).formatted(
              .units(allowed: [.hours, .minutes, .seconds], width: .abbreviated, maximumUnitCount: 2)))
        }
        Section {
          NavigationLink {
            SettingsScreen()
          } label: {
            RowLabel(title: "Settings", symbol: "gearshape")
          }
          NavigationLink {
            ScrollView { HowItWorks().padding(24) }
              .background(Studio.background)
              .navigationTitle("How Ichido works")
              .navigationBarTitleDisplayMode(.inline)
          } label: {
            RowLabel(title: "How Ichido works", symbol: "questionmark.circle")
          }
        } footer: {
          Text(
            "No account. No recording uploads. No analytics. Ichido uses the internet only to download speech models from Apple."
          )
        }
      }
      .navigationTitle("Profile")
    }
  }
}

private struct SettingsScreen: View {
  @EnvironmentObject private var model: AppModel
  @AppStorage("voiceCoach.confirmBeforeDelete") private var confirmDelete = true
  @AppStorage("voiceCoach.hideTranscriptSnippets") private var hideTranscriptSnippets = false
  @AppStorage("voiceCoach.autoGenerateTitles") private var autoGenerateTitles = false

  private static let version: String = {
    let info = Bundle.main.infoDictionary
    let number = info?["CFBundleShortVersionString"] as? String ?? "?"
    let build = info?["CFBundleVersion"] as? String ?? "?"
    return "\(number) (\(build))"
  }()

  private static let sampleLicense: String = {
    guard let url = Bundle.main.url(forResource: "SampleCredits", withExtension: "txt"),
      let text = try? String(contentsOf: url, encoding: .utf8)
    else { return "License information is unavailable." }
    return text
  }()

  var body: some View {
    let intelligence = SmartTitleGenerator.status
    StudioList {
      Section {
        SpeechLanguagePicker()
        if model.systemTranscriptionStatus.isReady {
          LabeledContent("Speech model", value: "Ready")
        } else {
          SpeechModelRow()
        }
      } header: {
        Text("Transcription")
      } footer: {
        Text(
          model.systemTranscriptionStatus.isReady
            ? "Apple’s speech model runs on this iPhone. Practices you already have keep their language."
            : "Practices you already have keep their language."
        )
      }

      Section("Practices") {
        Toggle("Confirm before deleting", isOn: $confirmDelete)
        Toggle("Hide words in the practice list", isOn: $hideTranscriptSnippets)
      }

      Section {
        Toggle("Name practices from transcripts", isOn: $autoGenerateTitles)
          .disabled(intelligence != .available && !autoGenerateTitles)
          .onChange(of: autoGenerateTitles) { _, enabled in
            if enabled { SmartTitleGenerator.prewarmIfAvailable() }
          }
      } header: {
        Text("Apple Intelligence")
      } footer: {
        Text(
          intelligence == .available ? "Runs on this iPhone." : intelligence.settingsFooter)
      }

      Section {
        LabeledContent("Version", value: Self.version)
        NavigationLink("Sample license") {
          ScrollView {
            Text(Self.sampleLicense).font(.footnote)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding()
          }
          .background(Studio.background)
          .navigationTitle("Sample license")
          .navigationBarTitleDisplayMode(.inline)
        }
      } header: {
        Text("About")
      } footer: {
        Text(
          "Recordings and transcripts stay on this iPhone."
        )
      }
    }
    .navigationTitle("Settings")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear { model.refreshSystemTranscriptionStatus() }
  }
}

/// The three ideas a new person needs. Shown once at first launch and again from Profile.
private struct HowItWorks: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      row(
        "waveform.path", "Pick something to say",
        "Use a clip of someone you want to sound like, or your own words. That is a practice.")
      row(
        "mic.fill", "Listen, then record",
        "Hear the clip, then say it yourself. Each recording is a take. Record as many as you like."
      )
      row(
        "chart.xyaxis.line", "See the difference",
        "Compare your pitch, timing and emphasis with the clip, get one thing to try, and go again."
      )
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func row(_ symbol: String, _ title: String, _ text: String) -> some View {
    HStack(alignment: .top, spacing: 16) {
      Image(systemName: symbol).font(.title).foregroundStyle(Studio.accent)
        .frame(width: 44).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.headline)
        Text(text).font(.subheadline).foregroundStyle(Studio.secondary)
      }
      .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
  }
}

struct WelcomeScreen: View {
  let onContinue: () -> Void

  var body: some View {
    ScrollView {
      VStack(spacing: 44) {
        Text("Welcome to Ichido").font(.largeTitle.bold()).multilineTextAlignment(.center)
          .accessibilityAddTraits(.isHeader)
        HowItWorks()
      }
      .padding(.horizontal, 28).padding(.top, 72).padding(.bottom, 24)
    }
    .safeAreaInset(edge: .bottom) {
      VStack(spacing: 14) {
        Text("Your recordings stay on this iPhone.").font(.footnote)
          .foregroundStyle(Studio.secondary)
        Button(action: onContinue) {
          Text("Continue").fontWeight(.semibold).frame(maxWidth: .infinity)
        }
        .mainAction()
      }
      .padding(.horizontal, 24).padding(.vertical, 12)
      .background(Studio.background)
    }
    .background(Studio.background)
  }
}
