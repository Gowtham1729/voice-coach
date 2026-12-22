import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

struct TakeView: View {
  /// When true, Mimic owns take selection chrome; this view supplies content + transport only.
  var embedded = false

  @EnvironmentObject var model: AppModel
  @Environment(\.studioSnapshot) var snapshot
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @State var selectedPlot: AnalysisPlot = .pitch
  @State var selectedWordIndex: Int?
  @State var isGraphCopied = false
  @State var isTranscriptCopied = false

  var body: some View {
    Group {
      if let session = model.selectedSession, let take = model.selectedTake {
        takeWorkspace(session, take: take)
      } else {
        StudioPage(maxWidth: 1050, horizontalPadding: 20) {
          EmptyState(
            icon: "waveform",
            title: "Take unavailable",
            detail: "Choose another practice from the list.",
            actionTitle: "All practices"
          ) {
            model.showList(.all)
          }
        }
      }
    }
  }

  /// On iPhone the transcript card right above already says when there are no words.
  private func showsCoaching(for take: PracticeSession) -> Bool {
    #if os(macOS)
      true
    #else
      take.transcription != nil
    #endif
  }

  func takeWorkspace(_ session: CoachingSession, take: PracticeSession) -> some View {
    VStack(spacing: 0) {
      StudioScroll {
        VStack(alignment: .leading, spacing: 14) {
          #if os(macOS)
            takeBar(session, take: take)
          #endif
          if !embedded, session.takeCount > 1 {
            TakeStrip(session: session)
          }
          #if os(iOS)
            if !embedded, !session.prompt.isEmpty { PromptCard(text: session.prompt) }
          #endif
          transcriptCard(take)
          // Review already shows the coaching card for a practice with a reference.
          if !embedded, showsCoaching(for: take) {
            OneTargetRetryCard(session: session, take: take)
          }
          analysisCard(take)
          #if os(iOS)
            // The Mac shows these in the inspector beside the take.
            TakeInsightsView(
              takeID: take.id, metrics: take.result.metrics,
              plan: model.coachingPlan(for: take, in: session))
          #endif
        }
        .id(take.id)
        .transition(.opacity.combined(with: .scale(scale: 0.992, anchor: .top)))
        .animation(quickMotion, value: model.selectedTakeID)
        .frame(maxWidth: 1050, alignment: .topLeading)
        .padding(.horizontal, Studio.pagePadding)
        .padding(.top, embedded || Studio.solidPanels ? 8 : 28)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .top)
      }
      .onChange(of: model.selectedTakeID) { _, _ in
        selectedWordIndex = nil
        isTranscriptCopied = false
      }
      .onChange(of: model.isPlaying) { _, playing in
        // Manual selection only anchors seek; once playback runs, follow the timeline.
        if playing { selectedWordIndex = nil }
      }

      #if os(iOS)
        if !embedded, model.isRecording || model.isAnalyzing {
          RecordingBar()
        } else {
          stickyTransport(take)
        }
      #else
        stickyTransport(take)
      #endif
    }
  }

  #if os(macOS)
  func takeBar(_ session: CoachingSession, take: PracticeSession) -> some View {
    HStack(spacing: 12) {
      Label(take.takeSource.title, systemImage: take.takeSource.icon)
        .font(.callout.weight(.medium))

      Text(
        "\(take.createdAt.formatted(date: .omitted, time: .shortened)) · \(vcNumber(take.result.metrics.duration, 1))s"
      )
      .font(.caption)
      .foregroundStyle(Studio.secondary)

      Spacer()

      Text("Take \(takeNumber(take, in: session)) of \(session.takeCount)")
        .font(.caption)
        .foregroundStyle(Studio.secondary)

      if !embedded, !session.isMimic {
        if !snapshot, model.isRecording {
          LiveMeterView(level: model.liveLevel)
            .frame(width: 120)
          Text(vcDuration(model.elapsed))
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(Color.red)
            .frame(width: 56, alignment: .trailing)
          Button("Stop", action: model.recordButtonPressed)
            .tint(.red)
            .studioGlassButton(prominent: true)
            .disabled(model.isAnalyzing || model.isRequestingPermission)
            .accessibilityLabel("Stop recording")
        } else {
          Button(TakeScreenCopy.record, action: model.recordButtonPressed)
            .studioGlassButton(
              prominent: TakeActionChrome.plainTake().isFilled(TakeScreenCopy.record))
            .disabled(model.isRecording || model.isAnalyzing || model.isRequestingPermission)
        }
      }
      if !embedded, take.takeSource != .recorded {
        Button("Use as reference…") { model.useCurrentRecordingAsMimicReference() }
          .tint(.primary)
          .studioGlassButton()
          .disabled(model.isRecording || model.isAnalyzing)
      }
    }
    .frame(minHeight: 32)
  }
  #endif
}
