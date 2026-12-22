import SwiftUI
import VoiceCoachCore

enum MimicMetric: String, CaseIterable, Identifiable {
  case pitch = "Pitch"
  case timing = "Timing"
  case emphasis = "Emphasis"
  var id: Self { self }
}

struct MimicComparisonView: View {
  @EnvironmentObject var model: AppModel
  @Environment(\.studioSnapshot) var snapshot
  let reference: PracticeSession
  let attempt: PracticeSession
  let comparison: MimicComparison
  let focusReferenceWordIndex: Int?
  @State var metric: MimicMetric = .pitch
  @State var followPlayback = true
  @State var chartPosition = ScrollPosition(edge: .leading)
  /// Visible chart width, so words spread across the card instead of stopping early.
  @State var chartViewportWidth: CGFloat = 0

  init(
    reference: PracticeSession, attempt: PracticeSession, comparison: MimicComparison,
    initialMetric: String = "Pitch", localeIdentifier: String? = nil
  ) {
    self.reference = reference
    self.attempt = attempt
    self.comparison = comparison
    focusReferenceWordIndex =
      CoachingPlanner.mimic(
        reference: reference, attempt: attempt,
        pinnedTarget: attempt.savedTarget,
        localeIdentifier: localeIdentifier
      ).focus?.referenceWordIndex
    _metric = State(initialValue: MimicMetric(rawValue: initialMetric) ?? .pitch)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      VStack(alignment: .leading, spacing: 16) {
        SectionEyebrow(text: "Transcripts")
        transcriptRow(
          "Reference", transcription: reference.transcription, color: Studio.referenceSeries,
          source: .reference)
        transcriptRow(
          "Your take", transcription: attempt.transcription, color: Studio.accent, source: .attempt)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(18)
      .desktopPanel()

      if let session = model.selectedSession {
        OneTargetRetryCard(session: session, take: attempt)
      }

      if comparison.correspondenceReliable {
        VStack(alignment: .leading, spacing: 14) {
          #if os(macOS)
            HStack(spacing: 12) {
              SectionEyebrow(text: "Comparison")
              Spacer()
              if !snapshot {
                Toggle("Follow", isOn: $followPlayback)
                  .toggleStyle(.checkbox)
                  .font(.caption)
                  .help("Keep the playhead in view")
              }
              if snapshot {
                Text(metric.rawValue)
                  .font(.caption.weight(.semibold))
              } else {
                metricPicker.frame(maxWidth: 280)
              }
            }
          #else
            SectionEyebrow(text: "Comparison")
            metricPicker
          #endif
          chartCaption
            .font(.caption)
            .foregroundStyle(Studio.secondary)

          if snapshot {
            chartContents
              .frame(height: chartHeight)
              .clipped()
          } else {
            GeometryReader { geometry in
              followableChart(viewportWidth: geometry.size.width)
                .onAppear { chartViewportWidth = geometry.size.width }
                .onChange(of: geometry.size.width) { _, width in chartViewportWidth = width }
            }
            .frame(height: chartHeight)
          }
          HStack(spacing: 14) {
            MimicSeriesLegendItem(
              title: "Reference", color: Studio.referenceSeries, dashed: metric != .timing)
            MimicSeriesLegendItem(title: "Your take", color: Studio.accent, dashed: false)
          }
          .font(.caption)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(
            metric == .timing
              ? "Grey bars: reference. Blue bars: your take."
              : "Dashed grey: reference. Solid: your take.")
        }
        .padding(18)
        .studioCard()
      }
    }
  }

  private var metricPicker: some View {
    Picker("Metric", selection: $metric) {
      ForEach(MimicMetric.allCases) { metric in Text(metric.rawValue).tag(metric) }
    }
    .pickerStyle(.segmented)
    .labelsHidden()
    .tint(.primary)
  }
}
