import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// One recording: its sound next to the reference, one useful thing about it, its words and its
/// numbers. Everything opened from here stays with this recording.
struct RecordingDetailsScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let id: UUID
  @State private var plot = AnalysisPlot.pitch
  @State private var shares = false
  @State private var asksDelete = false

  var body: some View {
    if let session = app.session, let take = session.takes.first(where: { $0.id == id }) {
      let clip = SoundClip(take: take, in: session)
      CardPage {
        tracks(clip, session)
        if session.isPartial(id) {
          NoticeCard(
            symbol: "info.circle", title: nil,
            text: "This recording stopped early, so it isn’t compared.")
        }
        InsightCard(take: take, session: session)
        TranscriptCard(title: "Transcript", recording: take, session: session)
        TakePlots(recording: take, plot: $plot).card()
        VStack(spacing: 0) {
          LinkRow(title: "Measurements", symbol: "slider.horizontal.3") {
            app.path.append(.measurements(id))
          }
          Divider()
          LinkRow(title: "Share…", symbol: "square.and.arrow.up") { shares = true }
        }
        .card(padding: 12)
      }
      .navigationTitle("\(clip.name) details")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) { menu(take, clip, session) }
      }
      .sheet(isPresented: $shares) { ShareTakeSheet(take: take, session: session, plot: plot) }
      .deleteTakeQuestion(isPresented: $asksDelete, take: take, session: session)
    }
  }

  private func tracks(_ clip: SoundClip, _ session: CoachingSession) -> some View {
    VStack(spacing: 10) {
      if let reference = session.mimicReference {
        TrackRow(clip: SoundClip(reference: reference))
        Divider()
      }
      TrackRow(clip: clip)
      if app.comparisonData(for: id) != nil {
        SoftButton(title: "Compare", symbol: "waveform") {
          app.path.append(.compare(id, word: suggestedWord))
        }
      }
    }
    .card()
  }

  private var suggestedWord: Int? {
    guard let take = app.recording(id), case .suggestion(let suggestion) = app.insight(for: take)
    else { return nil }
    return suggestion.target.referenceWordIndex
  }

  private func menu(
    _ take: PracticeSession, _ clip: SoundClip, _ session: CoachingSession
  ) -> some View {
    Menu("More", systemImage: "ellipsis") {
      Button("Share…", systemImage: "square.and.arrow.up") { shares = true }
      Button("Full player", systemImage: "waveform") { app.openPlayback(clip) }
        .disabled(!clip.isAvailable)
      // Choosing a phrase shows the words, so this waits until they are shown again.
      if !session.hidesWords {
        Button("Use as reference…", systemImage: "quote.bubble") {
          app.player.stop()
          model.useAsMimicReference(take)
        }
        .disabled(!model.canRecordTake || !clip.isAvailable)
      }
      Button("Delete recording…", systemImage: "trash", role: .destructive) { asksDelete = true }
        .tint(Phone.recordText)
        .disabled(!model.canModifySession(session.id))
    }
  }
}

/// Recognized text of one recording, with copy and a careful way to replace it.
struct TranscriptCard: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let title: String
  let recording: PracticeSession
  let session: CoachingSession
  @State private var copied = false
  @State private var asksReplace = false

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Eyebrow(title)
      if session.hidesWords {
        Text("Words are hidden in this practice.").foregroundStyle(Studio.secondary)
      } else if let text = recording.transcription?.text {
        Text(text).font(.title3.weight(.medium)).textSelection(.enabled)
        if model.isAnalyzing {
          HStack(spacing: 10) {
            ProgressView()
            Text("Transcribing…").foregroundStyle(Studio.secondary)
          }
          .frame(minHeight: 44)
        } else {
          actions(text)
        }
      } else {
        Text("No transcript").font(.title3.weight(.medium))
        TranscribeButton(take: recording, session: session)
      }
    }
    .card()
    .alert("Transcribe \(name) again?", isPresented: $asksReplace) {
      Button("Transcribe again") {
        app.player.stop()
        model.retranscribe(recording, sessionID: session.id, isReference: isReference)
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(question)
    }
  }

  private var name: String {
    isReference ? "the reference" : session.name(of: recording.id)
  }

  /// The language in Settings is used, so a practice made in the wrong one can be corrected.
  private var question: String {
    let text = recording.transcription?.text.prefix(120) ?? ""
    var parts = [
      "Ichido listens again in \(model.settingsLanguage) and replaces this text: “\(text)”"
    ]
    if isReference { parts.append("Word comparisons will change too.") }
    if model.isSwitchingLanguage(of: session) {
      parts.append("Later recordings in this practice will also use \(model.settingsLanguage).")
    }
    return parts.joined(separator: " ")
  }

  private var isReference: Bool { session.mimicReference?.take.id == recording.id }

  private func actions(_ text: String) -> some View {
    Spread {
      TextButton(title: copied ? "Copied" : "Copy", symbol: copied ? "checkmark" : "doc.on.doc") {
        Platform.copy(text)
        copied = true
        Task {
          try? await Task.sleep(for: .seconds(2))
          copied = false
        }
      }
      .accessibilityLabel(copied ? "Copied \(title) transcript" : "Copy \(title) transcript")
      Spacer(minLength: 0)
      if model.systemTranscriptionStatus.isReady {
        TextButton(title: "Transcribe again", symbol: "arrow.clockwise") { asksReplace = true }
          .accessibilityLabel("Transcribe \(title) again")
      }
    }
  }
}

/// The words of the reference, which can be long, copied or recognized wrongly.
struct ReferenceTranscriptScreen: View {
  @Environment(AppState.self) private var app

  var body: some View {
    CardPage {
      if let session = app.session, let reference = session.mimicReference {
        TranscriptCard(title: "Reference", recording: reference.take, session: session)
      }
    }
    .navigationTitle("Transcript")
  }
}

/// Numbers with a plain sentence each. They describe a take and never grade it.
struct MeasurementsScreen: View {
  @Environment(AppState.self) private var app
  let id: UUID

  var body: some View {
    if let take = app.recording(id) {
      let metrics = take.result.metrics
      StudioList {
        Section {
          measurement(
            "Typical pitch", metrics.medianPitchHz.map { "\(Int($0.rounded())) Hz" },
            "The middle of your pitch in this recording.")
          measurement(
            "Pitch range", metrics.pitchRangeSemitones.map { "\(number($0)) semitones" },
            "How far your voice moved between low and high.")
          measurement(
            "Pauses", "\(metrics.internalPauseCount)",
            metrics.internalPauseCount == 0
              ? "No pauses between your first and last word."
              : "\(Int(metrics.meanInternalPauseMs.rounded())) ms on average.")
          measurement(
            "Loudness at phrase end", "\(Phone.signed(metrics.phraseDecayDB)) dB",
            "The end of the phrase compared with its start.")
          measurement(
            "Average loudness", "\(number(metrics.meanLoudnessDBFS)) dBFS",
            "The level in the recording. It also depends on your distance from the microphone.")
        } header: {
          Eyebrow(app.clip(id)?.name ?? "")
        }
        Section {
          DisclosureGroup("Advanced") {
            measurement(
              "Harmonics-to-noise ratio", metrics.hnrDB.map { "\(number($0)) dB" },
              "Compares the regular part of your voice with the noisy part, such as breath. Room noise changes it too."
            )
          }
        } footer: {
          Footnote("These numbers describe one recording. They don’t grade your speech.")
        }
      }
      .navigationTitle("Measurements")
      .navigationBarTitleDisplayMode(.inline)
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
    .padding(.vertical, 4)
    .accessibilityElement(children: .combine)
  }

  private func number(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(1)))
  }
}
