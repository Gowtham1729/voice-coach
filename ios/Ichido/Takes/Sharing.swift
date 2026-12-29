import CoreTransferable
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import VoiceCoachCore
import VoiceCoachSession

/// Freeze one plain string for the share sheet, review and both copy actions.
struct FeedbackPrompt: Sendable {
  private static let request = """
    Give me a 10-second speaking drill. Use only these estimates. In under 60 words, cite one \
    supplied number with its unit, say what to try and explain what to listen for on replay when \
    I repeat it. If evidence is weak, say so. Don’t infer pronunciation, accent, fluency or health.
    """
  let text: String
  var activityItems: [String] { [text] }

  init?(recordingID: UUID, in session: CoachingSession) {
    guard !session.isPartial(recordingID),
      let take = session.takes.first(where: { $0.id == recordingID })
    else { return nil }
    self.init(take.result.metrics)
  }

  init?(_ metrics: VoiceMetrics) {
    guard CoachingPlanner.recording(current: metrics).notice == nil,
      metrics.duration.isFinite, metrics.activeSpeechDuration.isFinite,
      metrics.activeSpeechDuration > 0, metrics.activeSpeechDuration <= metrics.duration,
      metrics.internalPauseCount >= 0
    else { return nil }

    func number(_ value: Double) -> String {
      value.formatted(.number.precision(.fractionLength(0...2)))
    }

    let count = metrics.internalPauseCount
    var pauses = count == 1 ? "1 internal pause" : "\(count) internal pauses"
    if count > 0, metrics.longestInternalPauseMs.isFinite, metrics.longestInternalPauseMs > 0,
      metrics.longestInternalPauseMs <= metrics.duration * 1_000
    {
      pauses += " · longest \(number(metrics.longestInternalPauseMs)) ms"
    }
    var lines = [
      "\(number(metrics.duration)) s total · \(number(metrics.activeSpeechDuration)) s speaking",
      pauses,
    ]
    if let range = metrics.pitchRangeSemitones, range.isFinite, range >= 0 {
      lines.append("Pitch range \(number(range)) semitones")
    }
    if metrics.phraseDecayDB.isFinite {
      lines.append("Ending level \(Phone.signed(metrics.phraseDecayDB)) dB vs. start")
    }
    text = Self.request + "\n\n" + lines.joined(separator: " · ")
  }

  @MainActor
  func copy() {
    UIPasteboard.general.setItems(
      [[UTType.utf8PlainText.identifier: text]],
      options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(300)])
  }
}

/// The system picker can include actions that submit as soon as they're selected.
struct AskAIRow: View {
  let question: FeedbackPrompt
  @State private var showing = false
  @State private var copiedAt: Date?

  var body: some View {
    let scope = "Get a speaking drill. Measurements only."
    let warning = "Some apps send without asking again."
    Button {
      copiedAt = nil
      showing = true
    } label: {
      VStack(alignment: .leading, spacing: 4) {
        HStack {
          Text("Ask AI…").fontWeight(.medium)
          Spacer()
          Image(systemName: "square.and.arrow.up")
        }
        .foregroundStyle(Studio.accent)
        if copiedAt != nil {
          QuestionCopyNotice(copiedAt: $copiedAt)
        } else {
          Text("\(scope)\n\(warning)")
            .font(.footnote)
            .foregroundStyle(Studio.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .multilineTextAlignment(.leading)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Ask AI")
    .accessibilityValue("\(scope) No audio or transcript. \(warning)")
    .accessibilityHint("Opens sharing options.")
    .sheet(isPresented: $showing) {
      QuestionSheet(question: question) { copied in
        showing = false
        if copied { copiedAt = .now }
      }
      .presentationDetents([.medium, .large])
    }
  }
}

struct QuestionSheet: UIViewControllerRepresentable {
  let question: FeedbackPrompt
  let finished: @MainActor (Bool) -> Void

  func makeUIViewController(context: Context) -> UIActivityViewController {
    makeController()
  }

  func makeController() -> UIActivityViewController {
    let copy = CopyQuestionActivity(question: question)
    let controller = UIActivityViewController(
      activityItems: question.activityItems, applicationActivities: [copy])
    controller.excludedActivityTypes = [.copyToPasteboard]
    controller.excludedActivitySectionTypes = .peopleSuggestions
    controller.allowsProminentActivity = false
    controller.completionWithItemsHandler = { [finished] type, completed, _, _ in
      let copied = completed && type == CopyQuestionActivity.kind
      Task { @MainActor in finished(copied) }
    }
    return controller
  }

  func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// The built-in Copy action doesn't let us limit clipboard lifetime or Handoff.
final class CopyQuestionActivity: UIActivity {
  static let kind = UIActivity.ActivityType("com.gowtham1729.ichido.copyQuestion")
  private let question: FeedbackPrompt

  init(question: FeedbackPrompt) {
    self.question = question
    super.init()
  }

  override var activityType: UIActivity.ActivityType? { Self.kind }
  override var activityTitle: String? { "Copy question" }
  override var activityImage: UIImage? { UIImage(systemName: "doc.on.doc") }

  override func canPerform(withActivityItems items: [Any]) -> Bool {
    items.count == 1 && items.first as? String == question.text
  }

  override func perform() {
    // UIKit calls perform on the main thread, even though UIActivity isn't actor-isolated.
    let question = question
    MainActor.assumeIsolated { question.copy() }
    activityDidFinish(true)
  }
}

private struct QuestionCopyNotice: View {
  @Binding var copiedAt: Date?

  var body: some View {
    if let date = copiedAt {
      let message = "Copied.\nPaste into a new chat within 5 minutes."
      Text(message)
        .font(.footnote)
        .foregroundStyle(Studio.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .task(id: date) {
          UIAccessibility.post(notification: .announcement, argument: message)
          try? await Task.sleep(for: .seconds(4))
          if copiedAt == date { copiedAt = nil }
        }
    }
  }
}

private struct ReviewQuestion: View {
  let question: FeedbackPrompt
  @State private var copiedAt: Date?

  var body: some View {
    DisclosureGroup("Review question") {
      Text(verbatim: question.text)
        .font(.subheadline)
        .fixedSize(horizontal: false, vertical: true)
      VStack(alignment: .leading, spacing: 4) {
        TextButton(title: "Copy question", symbol: "doc.on.doc") {
          question.copy()
          copiedAt = .now
        }
        .accessibilityHint("Copies the question to this iPhone’s clipboard for five minutes.")
        QuestionCopyNotice(copiedAt: $copiedAt)
      }
    }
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
  let question: FeedbackPrompt?
  var plot = AnalysisPlot.pitch
  @State private var allowsAudio = false

  var body: some View {
    let name = session.name(of: take.id)
    let data = TakePlotData(take, plot: plot)
    NavigationStack {
      StudioList {
        if let question {
          Section { ReviewQuestion(question: question) }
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
        .buttonStyle(.plain)
      }
      .navigationTitle("Share \(name)")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Close", systemImage: "xmark") { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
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
