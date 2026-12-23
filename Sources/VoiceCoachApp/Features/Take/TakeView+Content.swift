import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

extension TakeView {
  #if os(macOS)
    static let chartHeight: CGFloat = 380
  #else
    static let chartHeight: CGFloat = 280
  #endif

  func transcriptCard(_ take: PracticeSession) -> some View {
    let highlightedWordIndex = highlightedWordIndex(in: take)
    return VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 12) {
        SectionEyebrow(text: "Transcript")
        Spacer()
        if !snapshot {
          Button("Re-transcribe", systemImage: "arrow.triangle.2.circlepath") {
            model.retranscribeSelectedTake()
          }
          .disabled(!model.canRetranscribe)
          .help("Uses the speech language and engine selected in Settings → Transcription.")
          #if os(iOS)
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
          #endif
        }
        if let transcription = take.transcription {
          if let count = TakeScreenCopy.wordCountLabel(
            wordCount: transcription.words.count,
            transcriptionRunning: model.isAnalyzing
          ) {
            Text(count)
              .font(.caption)
              .foregroundStyle(Studio.secondary)
          }
          copyTranscriptButton(transcription.text)
        }
      }
      .lineLimit(1)
      .dynamicTypeSize(...DynamicTypeSize.xLarge)

      if let transcription = take.transcription {
        TakeTranscriptPane(
          transcription: transcription,
          highlightedWordIndex: highlightedWordIndex,
          isPlaying: model.isPlaying,
          reduceMotion: reduceMotion
        ) { index, word in
          selectedWordIndex = selectedWordIndex == index ? nil : index
          model.seek(to: word.start)
        }
      } else {
        let reason =
          model.transcriptionNotice
          ?? "Audio and analysis are saved. Choose Re-transcribe to try again."
        #if os(macOS)
          ContentUnavailableView(
            "No transcript", systemImage: "text.badge.xmark", description: Text(reason)
          )
          .frame(maxWidth: .infinity, minHeight: 200)
        #else
          // Short, so the charts stay on the first screen.
          VStack(alignment: .leading, spacing: 4) {
            Text("No transcript").font(.headline)
            Text(reason).font(.subheadline).foregroundStyle(Studio.secondary)
          }
        #endif
      }
    }
    .padding(18)
    .frame(maxWidth: .infinity, alignment: .topLeading)
    .studioCard()
  }

  func copyTranscriptButton(_ text: String) -> some View {
    StudioQuietIconButton(
      systemImage: "doc.on.doc",
      help: isTranscriptCopied ? "Copied" : "Copy transcript",
      confirmed: isTranscriptCopied
    ) {
      copyTranscript(text)
    }
    .disabled(text.isEmpty)
    .task(id: isTranscriptCopied) {
      await clearCopiedFlag(isTranscriptCopied) { isTranscriptCopied = false }
    }
  }

  func stickyTransport(_ take: PracticeSession) -> some View {
    let hasWords = !(take.transcription?.words.isEmpty ?? true)
    return VStack(spacing: 0) {
      TakePlaybackRow(
        take: take,
        large: true,
        spaceShortcut: true,
        highlightedRange: selectedRange(take),
        canStepPreviousWord: canStepWord(in: take, by: -1),
        canStepNextWord: canStepWord(in: take, by: 1),
        onPreviousWord: hasWords ? { stepWord(in: take, by: -1) } : nil,
        onNextWord: hasWords ? { stepWord(in: take, by: 1) } : nil,
        onSeek: { time in
          selectedWordIndex = nil
          model.seek(to: time, autoplay: true)
        },
        onScrub: { time in
          selectedWordIndex = nil
          model.seek(to: time)
        },
        hasTrailing: !embedded
      ) {
        #if os(iOS)
          if !embedded { RecordTakeButton() }
        #endif
      }
      .padding(.horizontal, Studio.pagePadding)
      .padding(.vertical, 12)
      .frame(maxWidth: 1050)
      .frame(maxWidth: .infinity)
    }
    .transportBarBackground()
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Take timeline")
  }

  func analysisCard(_ take: PracticeSession) -> some View {
    let highlightedRange = selectedRange(take)
    return VStack(alignment: .leading, spacing: 16) {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 12) {
          SectionEyebrow(text: "Charts")
          Spacer()
          plotPicker
          copyGraphButton(take)
        }

        VStack(alignment: .leading, spacing: 10) {
          HStack {
            SectionEyebrow(text: "Charts")
            Spacer()
            copyGraphButton(take)
          }
          plotPicker
        }
      }

      ZStack {
        activePlot(take, highlightedRange: highlightedRange, interactive: true)
          .id(selectedPlot)
          .transition(.opacity)
      }
      .frame(height: Self.chartHeight)
      .clipped()
      .animation(quickMotion, value: selectedPlot)
    }
    .padding(18)
    .frame(maxWidth: .infinity, minHeight: Self.chartHeight + 80, alignment: .topLeading)
    .studioCard()
  }

  var plotPicker: some View {
    Picker("Analysis plot", selection: $selectedPlot) {
      ForEach(AnalysisPlot.allCases) { plot in
        Text(plot.rawValue).tag(plot)
      }
    }
    .pickerStyle(.segmented)
    .labelsHidden()
    .tint(.primary)
    #if os(macOS)
      .frame(maxWidth: 280)
    #endif
  }

  func copyGraphButton(_ take: PracticeSession) -> some View {
    StudioQuietIconButton(
      systemImage: "doc.on.doc",
      help: isGraphCopied ? "Copied" : "Copy graph as PNG",
      confirmed: isGraphCopied
    ) {
      copyAnalysisSnapshot(take)
    }
    .task(id: isGraphCopied) {
      await clearCopiedFlag(isGraphCopied) { isGraphCopied = false }
    }
  }

  @ViewBuilder
  func activePlot(
    _ take: PracticeSession, highlightedRange: ClosedRange<Double>?, interactive: Bool
  ) -> some View {
    let result = take.result
    let playbackTime = interactive ? model.playbackTime : 0
    let isPlaying = interactive && model.isPlaying
    let onSeek: ((Double) -> Void)? =
      interactive
      ? { time in
        selectedWordIndex = nil
        model.seek(to: time, autoplay: true)
      } : nil
    let onScrub: ((Double) -> Void)? =
      interactive
      ? { time in
        selectedWordIndex = nil
        model.seek(to: time)
      } : nil

    switch selectedPlot {
    case .pitch:
      LabeledLineChart(
        points: result.pitchContour,
        color: Studio.accent,
        range: pitchBounds(result),
        duration: result.metrics.duration,
        unit: "Hz",
        playbackTime: playbackTime,
        isPlaying: isPlaying,
        highlightedRange: highlightedRange,
        maxJumpSemitones: 4,
        onSeek: onSeek,
        onScrub: onScrub
      )
    case .loudness:
      LabeledLineChart(
        points: result.loudnessContour,
        color: Studio.accent,
        range: -60...0,
        duration: result.metrics.duration,
        unit: "dBFS",
        playbackTime: playbackTime,
        isPlaying: isPlaying,
        highlightedRange: highlightedRange,
        onSeek: onSeek,
        onScrub: onScrub
      )
    case .spectrum:
      ZStack {
        SpectrogramView(data: result.spectrogram)
          .clipShape(RoundedRectangle(cornerRadius: 6))
        TimeRangeHighlight(range: highlightedRange, duration: result.metrics.duration)
        if interactive {
          InteractiveGraphOverlay(
            duration: result.metrics.duration,
            playbackTime: model.playbackTime,
            isPlaying: model.isPlaying,
            onSeek: { time in
              selectedWordIndex = nil
              model.seek(to: time, autoplay: true)
            },
            onScrub: { time in
              selectedWordIndex = nil
              model.seek(to: time)
            }
          )
        }
      }
    }
  }
}
