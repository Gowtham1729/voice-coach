import CoreTransferable
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import VoiceCoachCore
import VoiceCoachSession

/// Only aggregate measurements can reach the prompt, even when the practice has a reference.
struct FeedbackPrompt {
  let question = """
    Give me a 10-second speaking drill and a replay cue. Cite one estimate or say if unsure. \
    Use audio only if attached and audible. Don’t infer pronunciation, accent, fluency or health.
    """
  let measurements: String
  var text: String { "\(question)\n\n\(measurements)" }

  init?(_ metrics: VoiceMetrics, isPartial: Bool) {
    guard !isPartial, CoachingPlanner.recording(current: metrics).notice == nil,
      metrics.duration.isFinite, metrics.activeSpeechDuration.isFinite,
      metrics.activeSpeechDuration > 0, metrics.activeSpeechDuration <= metrics.duration
    else { return nil }

    func number(_ value: Double) -> String {
      value.formatted(.number.precision(.fractionLength(0...2)))
    }

    let count = metrics.internalPauseCount
    var pauses = count == 1 ? "1 internal pause" : "\(count) internal pauses"
    if count > 0, metrics.longestInternalPauseMs.isFinite, metrics.longestInternalPauseMs > 0 {
      pauses += " · longest \(number(metrics.longestInternalPauseMs)) ms"
    }
    var lines = [
      "\(number(metrics.duration)) s total · \(number(metrics.activeSpeechDuration)) s of speech",
      pauses,
    ]
    if let range = metrics.pitchRangeSemitones, range.isFinite, range >= 0 {
      lines.append("Pitch range \(number(range)) semitones")
    }
    if metrics.phraseDecayDB.isFinite {
      lines.append("Ending level \(Phone.signed(metrics.phraseDecayDB)) dB vs. start")
    }
    measurements = lines.joined(separator: "\n")
  }

  @MainActor
  func copy() {
    UIPasteboard.general.setItems(
      [[UTType.utf8PlainText.identifier: text]],
      options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(300)])
  }
}

private struct FeedbackCard: View {
  let prompt: FeedbackPrompt
  @State private var copiedAt: Date?

  var body: some View {
    let copied = copiedAt != nil
    let nextStep = "Open your AI chat and paste the prompt."
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 4) {
        Text(copied ? nextStep : "Paste this prompt into an AI chat for a speaking drill.")
        Text("Measurements only. No audio or transcript.")
          .font(.subheadline)
          .foregroundStyle(Studio.secondary)
      }
      .fixedSize(horizontal: false, vertical: true)
      DockButton(
        title: copied ? "Copied" : "Copy prompt", symbol: copied ? "checkmark" : "doc.on.doc"
      ) {
        prompt.copy()
        copiedAt = .now
        UIAccessibility.post(notification: .announcement, argument: "Prompt copied. \(nextStep)")
      }
      .accessibilityHint(
        "Copies just the request and measurements to this iPhone’s clipboard for five minutes."
      )
      .task(id: copiedAt) {
        guard copied else { return }
        try? await Task.sleep(for: .seconds(3))
        if !Task.isCancelled { copiedAt = nil }
      }
    }
    .padding(.vertical, 4)
  }
}

struct SharedTake: Transferable {
  let url: URL
  let name: String

  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(exportedContentType: .wav) { SentTransferredFile($0.url) }
      .suggestedFileName { "\($0.name).wav" }
  }
}

/// The same JSON report the Mac app exports. Written only when it is shared.
struct SharedReport: Transferable {
  let take: PracticeSession
  let name: String

  init?(take: PracticeSession, in session: CoachingSession) {
    guard !session.hidesWords, session.takes.contains(where: { $0.id == take.id }) else {
      return nil
    }
    self.take = take
    name = "Ichido \(session.name(of: take.id)) report"
  }

  var detail: String {
    switch (take.transcription != nil, !take.words.isEmpty) {
    case (true, true): "JSON · Analysis, transcript and words"
    case (true, false): "JSON · Analysis and transcript"
    case (false, true): "JSON · Analysis and words"
    case (false, false): "JSON · Analysis only"
    }
  }

  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .json) {
      Data(ReportFormatter.makeReport(session: $0.take).utf8)
    }
    .suggestedFileName { "\($0.name).json" }
  }
}

/// A chart, drawn only when it is shared.
struct SharedImage: Transferable {
  let name: String
  private let render: @MainActor @Sendable () -> Data?

  init<Chart: View>(name: String, @ViewBuilder chart: @escaping @MainActor @Sendable () -> Chart) {
    self.name = name
    render = {
      let renderer = ImageRenderer(content: chart())
      renderer.scale = 3
      return renderer.uiImage?.pngData()
    }
  }

  static var transferRepresentation: some TransferRepresentation {
    DataRepresentation(exportedContentType: .png) { image in
      guard let data = await image.render() else { throw CocoaError(.fileWriteUnknown) }
      return data
    }
    .suggestedFileName { "\($0.name).png" }
  }
}

/// The frame around an exported chart: what it shows, on a plain background.
struct ChartExport<Chart: View>: View {
  let title: String
  @ViewBuilder let chart: Chart

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(title).font(.title3.weight(.semibold))
      chart
      Text("Ichido").font(.footnote.weight(.medium)).foregroundStyle(Studio.secondary)
    }
    .padding(24)
    .frame(width: 420)
    .background(Studio.surface)
    .environment(\.colorScheme, .light)
    .environment(\.dynamicTypeSize, .large)
  }
}

/// Shares the chart of one take as an image.
struct ChartShareLink<Name: View>: View {
  let take: PracticeSession
  let name: String
  let data: TakePlotData
  @ViewBuilder let label: Name

  var body: some View {
    ShareLink(
      item: SharedImage(name: "Ichido \(name) \(data.plot.rawValue.lowercased())") {
        ChartExport(title: data.title(of: name)) {
          TakePlot(recording: take, data: data).frame(height: 220)
        }
      }, preview: SharePreview(data.title(of: name))
    ) { label }
  }
}

struct ShareTakeChart: View {
  let take: PracticeSession
  let name: String
  let plot: AnalysisPlot

  var body: some View {
    ChartShareLink(take: take, name: name, data: TakePlotData(take, plot: plot)) {
      Label("Share chart", systemImage: "square.and.arrow.up").fontWeight(.medium)
        .frame(minHeight: 44)
    }
    .padding(.horizontal, 8)
  }
}

/// One item from one take. Nothing else goes with it.
struct ShareTakeSheet: View {
  @Environment(\.dismiss) private var dismiss
  let take: PracticeSession
  let session: CoachingSession
  var plot = AnalysisPlot.pitch
  @State private var allowsAudio = false

  var feedbackPrompt: FeedbackPrompt? {
    FeedbackPrompt(take.result.metrics, isPartial: session.isPartial(take.id))
  }

  var body: some View {
    let name = session.name(of: take.id)
    let data = TakePlotData(take, plot: plot)
    let prompt = feedbackPrompt
    NavigationStack {
      StudioList {
        if let prompt {
          Section {
            FeedbackCard(prompt: prompt)
            DisclosureGroup("Preview prompt") {
              Text(verbatim: prompt.text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            }
          } footer: {
            Footnote("5 minutes on this iPhone’s clipboard. Apps may keep what you paste.")
          }
        }
        Section {
          audio(name)
          ChartShareLink(take: take, name: name, data: data) {
            fileRow(
              title: "Chart image", detail: data.title(of: name),
              symbol: "chart.xyaxis.line")
          }
          if let report = SharedReport(take: take, in: session) {
            ShareLink(item: report, preview: SharePreview("\(name) report")) {
              fileRow(title: "Report", detail: report.detail, symbol: "doc.text")
            }
          }
        } header: {
          Eyebrow("Share a file")
        } footer: {
          if session.hidesWords {
            Footnote("Show words in this practice to share the report.")
          }
        }
      }
      .buttonStyle(.plain)
      .navigationTitle("Share \(name)")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Close", systemImage: "xmark") { dismiss() }
        }
      }
    }
    .presentationDetents(prompt == nil ? [.medium, .large] : [.large])
  }

  private func fileRow(title: String, detail: String, symbol: String) -> some View {
    RowLabel(title: title, detail: detail, symbol: symbol)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
  }

  /// The audio says the hidden words, so sharing it takes a second, deliberate tap.
  @ViewBuilder
  private func audio(_ name: String) -> some View {
    if !FileManager.default.fileExists(atPath: take.audioURL.path) {
      RowLabel(title: "Audio", detail: "The audio file is missing", symbol: "waveform")
    } else if session.hidesWords, !allowsAudio {
      LinkRow(
        title: "Audio…", detail: "The recording says the hidden words", symbol: "waveform",
        showsChevron: false
      ) { allowsAudio = true }
    } else {
      ShareLink(
        item: SharedTake(url: take.audioURL, name: "Ichido \(name)"),
        preview: SharePreview("\(name) audio")
      ) {
        fileRow(
          title: allowsAudio ? "Share audio with the words" : "Audio", detail: "WAV · \(name) only",
          symbol: "waveform")
      }
    }
  }
}
