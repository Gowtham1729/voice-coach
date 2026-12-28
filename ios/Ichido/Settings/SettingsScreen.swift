import SwiftUI
import VoiceCoachCore

struct SettingsScreen: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    StudioList {
      Section {
        LanguageRow()
        SpeechModelRow()
      } header: {
        Text("Transcription")
      } footer: {
        Text(model.speechLanguageFooter)
      }
      PracticeTitleSettings()
      #if ICHIDO_SCENARIOS
        ScenarioSettingsSection()
      #endif
    }
    .navigationTitle("Settings")
    .navigationBarTitleDisplayMode(.inline)
  }
}

private struct PracticeTitleSettings: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.scenePhase) private var phase
  @Environment(\.dynamicTypeSize) private var size
  @AppStorage(AutoTitlePreference.storageKey) private var enabled = AutoTitlePreference.default
  @AppStorage(LibraryWords.key) private var hidesWords = false
  @State private var status = SmartTitleGenerator.status

  var body: some View {
    Section {
      if size.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 8) {
          label.accessibilityHidden(true)
          toggle.labelsHidden().frame(maxWidth: .infinity, alignment: .trailing)
        }
      } else {
        toggle
      }
    } header: {
      Text("Practice names")
    } footer: {
      VStack(alignment: .leading, spacing: 6) {
        Text("New free speech titles can include your words. They’re made on this iPhone.")
        Text(readiness)
      }
      .foregroundStyle(Studio.secondary)
      .fixedSize(horizontal: false, vertical: true)
    }
    .task(id: phase) {
      guard phase == .active else { return }
      status = SmartTitleGenerator.status
      while status == .modelNotReady {
        do { try await Task.sleep(for: .seconds(5)) } catch { return }
        status = SmartTitleGenerator.status
      }
    }
  }

  private var label: some View {
    Text("Name practices from transcripts")
      .foregroundStyle(Studio.ink)
      .fixedSize(horizontal: false, vertical: true)
  }

  private var toggle: some View {
    Toggle(isOn: $enabled) { label }
      .onChange(of: enabled) {
        if !enabled { model.cancelPendingTitles() }
      }
  }

  private var readiness: String {
    if hidesWords {
      return "Naming is paused while words are hidden in Library. You can rename practices by hand."
    }
    switch status {
    case .available:
      return "Apple Intelligence is ready. If it can’t suggest a name, Ichido uses the date."
    case .deviceNotEligible:
      return "This iPhone doesn’t support Apple Intelligence. Ichido uses the date. You can rename practices by hand."
    case .appleIntelligenceNotEnabled:
      return "Turn on Apple Intelligence in Settings. Until then, Ichido uses the date."
    case .modelNotReady:
      return "Keep your iPhone online while Apple Intelligence gets ready. Until then, Ichido uses the date."
    case .unavailable:
      return "Apple Intelligence is unavailable. Ichido uses the date. You can rename practices by hand."
    }
  }
}

struct LanguageRow: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.dynamicTypeSize) private var size

  var body: some View {
    if model.transcriptionEngine == .system {
      let name = model.spokenLanguageName(model.transcriptionLocaleIdentifier)
      Group {
        if model.supportedSpeechLocales.isEmpty {
          label(name, showsChevron: false)
        } else {
          Button { app.path.append(.language) } label: {
            label(name, showsChevron: true)
          }
          .buttonStyle(.plain)
          .disabled(!model.canChooseSpeechLanguage)
        }
      }
      .task(id: scenePhase) {
        if scenePhase == .active, !model.isCheckingSpeechLanguages {
          model.refreshSystemTranscriptionStatus()
        }
      }
    } else {
      label("Automatic", showsChevron: false)
    }
  }

  /// Leave the full row width for long language names at accessibility sizes.
  @ViewBuilder
  private func label(_ name: String, showsChevron: Bool) -> some View {
    if size.isAccessibilitySize {
      VStack(alignment: .leading, spacing: 4) {
        HStack {
          Text("Language").fontWeight(.medium).foregroundStyle(Studio.ink)
          Spacer(minLength: 0)
          if showsChevron { Chevron() }
        }
        Text(name).font(.subheadline).foregroundStyle(Studio.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .multilineTextAlignment(.leading)
      .contentShape(Rectangle())
    } else {
      HStack(spacing: 12) {
        RowLabel(title: "Language", detail: name, symbol: "globe")
        Spacer(minLength: 0)
        if showsChevron { Chevron() }
      }
      .frame(minHeight: 44)
      .contentShape(Rectangle())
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
  var speechLanguageFooter: String {
    if !isCheckingSpeechLanguages, case .unavailable(let message) = systemTranscriptionStatus {
      return message
    }
    return "Used for transcripts in new practices."
  }

  var canChooseSpeechLanguage: Bool {
    !isRecording && !isAnalyzing && !mimicIsPreparing
      && !isInstallingSpeechAssets && !isCheckingSpeechLanguages
  }

  /// Keep the current progress row visible while checking Apple's shared inventory.
  func observeSpeechDownload() async {
    while !Task.isCancelled, systemTranscriptionStatus.isBusy, !isInstallingSpeechAssets,
      !isCheckingSpeechLanguages
    {
      let locale = transcriptionLocale
      do {
        try await Task.sleep(for: .seconds(5))
      } catch { return }
      let status = await AppleSpeechTranscriber.currentStatus(preferredLocale: locale)
      guard !Task.isCancelled, transcriptionLocale == locale, !isCheckingSpeechLanguages,
        !isInstallingSpeechAssets, systemTranscriptionStatus.isBusy
      else { return }
      if status != systemTranscriptionStatus { systemTranscriptionStatus = status }
    }
  }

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
  var showsUnavailable = false
  @EnvironmentObject private var model: AppModel
  @Environment(\.scenePhase) private var scenePhase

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
        .task(id: scenePhase == .active && !model.isInstallingSpeechAssets) {
          if scenePhase == .active { await model.observeSpeechDownload() }
        }
      case .unavailable(let message):
        if showsUnavailable {
          Text(message).font(.subheadline).foregroundStyle(Studio.secondary)
        }
      }
    }
  }
}
