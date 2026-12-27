import SwiftUI
import VoiceCoachCore

struct SpeechLanguagePicker: View {
  @EnvironmentObject private var model: AppModel
  var title = "Speech language"

  var body: some View {
    if model.transcriptionEngine == .system {
      appleLanguagePicker
    } else {
      LabeledContent(title, value: "Automatic")
        .help("Parakeet recognizes 25 European languages automatically. Japanese is unsupported.")
    }
  }

  private var appleLanguagePicker: some View {
    Picker(
      title,
      selection: Binding(
        get: { model.transcriptionLocaleIdentifier },
        set: { model.setTranscriptionLanguage($0) }
      )
    ) {
      Text(deviceLanguageTitle).tag("")
      if !model.transcriptionLocaleIdentifier.isEmpty,
        !model.supportedSpeechLocales.contains(model.transcriptionLocaleIdentifier)
      {
        Text(TranscriptionLanguagePreference.displayName(for: model.transcriptionLocaleIdentifier))
          .tag(model.transcriptionLocaleIdentifier)
      }
      ForEach(model.supportedSpeechLocales, id: \.self) { identifier in
        Text(TranscriptionLanguagePreference.displayName(for: identifier)).tag(identifier)
      }
    }
    .disabled(
      model.isRecording || model.isAnalyzing || model.mimicIsPreparing
        || model.systemTranscriptionStatus.isBusy || model.isCheckingSpeechLanguages
    )
    .help("Choose the language spoken in new recordings and practice references.")
  }

  private var deviceLanguageTitle: String {
    #if os(macOS)
      "Mac language (\(TranscriptionLanguagePreference.displayName(for: Locale.current.identifier)))"
    #else
      // The full name does not fit in one iPhone row.
      "Same as iPhone"
    #endif
  }
}

extension SystemTranscriptionStatus {
  var settingsFooter: String {
    switch self {
    case .ready(let locale):
      "\(TranscriptionLanguagePreference.displayName(for: locale)) · on-device"
    case .needsDownload(let locale):
      "Download \(TranscriptionLanguagePreference.displayName(for: locale)) for transcripts. You can still record and review audio without it."
    case .downloading(let locale):
      "Downloading \(TranscriptionLanguagePreference.displayName(for: locale))…"
    case .unavailable(let message):
      message
    }
  }
}
