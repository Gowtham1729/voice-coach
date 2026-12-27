import SwiftUI
import VoiceCoachCore

struct SettingsScreen: View {
  @EnvironmentObject private var model: AppModel

  private static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String

  var body: some View {
    StudioList {
      Section {
        LanguageRow()
        SpeechModelRow()
      } header: {
        Eyebrow("Transcription")
      } footer: {
        VStack(alignment: .leading, spacing: 16) {
          Footnote("Used for transcripts in new practices.")
          Footnote(
            "No account. No recording uploads. No analytics. Ichido uses the internet only to download speech models from Apple."
          )
          if let version = Self.version {
            Footnote("Ichido \(version)")
          }
        }
      }
    }
    .navigationTitle("Settings")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear { model.refreshSystemTranscriptionStatus() }
  }
}

struct LanguageRow: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel

  var body: some View {
    if model.transcriptionEngine == .system {
      LinkRow(
        title: "Language", detail: model.spokenLanguageName(model.transcriptionLocaleIdentifier),
        symbol: "globe"
      ) { app.path.append(.language) }
      .disabled(
        model.isRecording || model.isAnalyzing || model.mimicIsPreparing
          || model.isInstallingSpeechAssets || model.isCheckingSpeechLanguages)
    } else {
      RowLabel(title: "Language", detail: "Automatic", symbol: "globe")
    }
  }
}

struct LanguageScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel

  var body: some View {
    StudioList {
      Section {
        choice("")
        let selected = model.transcriptionLocaleIdentifier
        if !selected.isEmpty, !model.supportedSpeechLocales.contains(selected) {
          choice(selected)
        }
        ForEach(model.supportedSpeechLocales, id: \.self) { choice($0) }
      }
    }
    .navigationTitle("Language")
    .navigationBarTitleDisplayMode(.inline)
  }

  private func choice(_ identifier: String) -> some View {
    let selected = identifier == model.transcriptionLocaleIdentifier
    return Button {
      if !selected { model.setTranscriptionLanguage(identifier) }
      app.path.removeLast()
    } label: {
      HStack {
        Text(model.spokenLanguageName(identifier))
          .multilineTextAlignment(.leading)
          .foregroundStyle(Studio.ink)
        Spacer(minLength: 8)
        if selected {
          Image(systemName: "checkmark").foregroundStyle(Studio.accent)
        }
      }
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

extension AppModel {
  /// Automatic follows the same locale as transcription, including Apple's regional fallback.
  func spokenLanguageName(_ identifier: String) -> String {
    guard identifier.isEmpty else {
      return TranscriptionLanguagePreference.displayName(for: identifier)
    }
    let locale = automaticSpeechLocale
    let name = locale.language.languageCode.flatMap {
      Locale.current.localizedString(forLanguageCode: $0.identifier)
    } ?? TranscriptionLanguagePreference.displayName(for: locale.identifier)
    return "iPhone language (\(name))"
  }

  private var automaticSpeechLocale: Locale {
    guard transcriptionLocaleIdentifier.isEmpty, !isCheckingSpeechLanguages else {
      return .current
    }
    switch systemTranscriptionStatus {
    case .ready(let id), .needsDownload(let id), .downloading(let id):
      return Locale(identifier: id)
    case .unavailable:
      return .current
    }
  }
}

/// Shown when transcripts need attention: a download, or a language Apple doesn't cover.
struct SpeechModelRow: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    if !model.isCheckingSpeechLanguages, model.transcriptionEngine == .system {
      switch model.systemTranscriptionStatus {
      case .ready:
        EmptyView()
      case .needsDownload(let locale):
        let language = TranscriptionLanguagePreference.displayName(for: locale)
        LinkRow(
          title: "Download \(language)",
          detail: "Needed for transcripts. You can still record and listen without it.",
          symbol: "arrow.down.circle", showsChevron: false,
          action: model.ensureSystemTranscriptionAssets)
      case .downloading:
        HStack(spacing: 12) {
          ProgressView()
          Text(model.systemTranscriptionStatus.settingsFooter).foregroundStyle(Studio.secondary)
        }
      case .unavailable(let message):
        Text("\(message) You can still record and listen.")
          .font(.subheadline).foregroundStyle(Studio.secondary)
      }
    }
  }
}
