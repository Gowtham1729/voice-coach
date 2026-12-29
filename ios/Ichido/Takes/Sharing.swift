import CoreTransferable
import SwiftUI
import UIKit
import VoiceCoachCore
import VoiceCoachSession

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

/// One item from one take. Nothing else goes with it.
struct ShareTakeSheet: View {
  @Environment(\.dismiss) private var dismiss
  let take: PracticeSession
  let session: CoachingSession
  var plot = AnalysisPlot.pitch
  /// The comparison on screen, which takes the place of the recording's own chart.
  var comparison: ComparisonChart?
  @State private var allowsAudio = false

  var body: some View {
    let name = session.name(of: take.id)
    let data = TakePlotData(take, plot: plot)
    NavigationStack {
      List {
        Section {
          audio(name)
          if let comparison {
            ShareLink(
              item: SharedImage(name: "Ichido \(comparison.title.lowercased())") {
                ChartExport(title: comparison.detail) { comparison.picture }
              }, preview: SharePreview("\(comparison.title) · \(comparison.detail)")
            ) {
              RowLabel(
                title: comparison.title, detail: comparison.detail, symbol: "chart.xyaxis.line")
            }
          } else {
            ChartShareLink(take: take, name: name, data: data) {
              RowLabel(
                title: "Chart image", detail: data.title(of: name),
                symbol: "chart.xyaxis.line")
            }
          }
          if !session.hidesWords {
            ShareLink(
              item: SharedReport(take: take, name: "Ichido \(name) report"),
              preview: SharePreview("\(name) report")
            ) {
              RowLabel(
                title: "Report", detail: "\(name) analysis and available text", symbol: "doc.text")
            }
          }
        } header: {
          Text("Choose one item to share.").textCase(nil).font(.body)
            .foregroundStyle(Studio.secondary)
        } footer: {
          if session.hidesWords {
            Footnote("The report has the words, so it waits until you show them.")
          }
        }
      }
      .contentMargins(.horizontal, Phone.margin, for: .scrollContent)
      .buttonStyle(.plain)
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

  /// The audio says the hidden words, so sharing it takes a second, deliberate tap.
  @ViewBuilder
  private func audio(_ name: String) -> some View {
    if session.hidesWords, !allowsAudio {
      LinkRow(
        title: "Audio…", detail: "The recording says the hidden words", symbol: "waveform",
        showsChevron: false
      ) { allowsAudio = true }
    } else if FileManager.default.fileExists(atPath: take.audioURL.path) {
      ShareLink(
        item: SharedTake(url: take.audioURL, name: "Ichido \(name)"),
        preview: SharePreview("\(name) audio")
      ) {
        RowLabel(
          title: allowsAudio ? "Share audio with the words" : "Audio", detail: "Only \(name)",
          symbol: "waveform")
      }
    } else {
      RowLabel(title: "Audio", detail: "The audio file is missing", symbol: "waveform")
        .opacity(0.5)
    }
  }
}
