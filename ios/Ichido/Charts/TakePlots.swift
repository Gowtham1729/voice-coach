import SwiftUI
import VoiceCoachCore

/// Pitch, loudness and spectrum of one recording. Dragging reads values and never plays.
struct TakePlots: View {
  @Bindable var listening: RecordingListening
  let recording: PracticeSession

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Picker("Chart", selection: $listening.plot) {
        ForEach(AnalysisPlot.allCases) { Text($0.rawValue).tag($0) }
      }
      .pickerStyle(.segmented)
      TrackingPlot(
        listening: listening, recording: recording,
        data: TakePlotData(recording, plot: listening.plot))
    }
  }
}

/// Clock updates redraw the cursor, without rebuilding the underlying signal on each tick.
private struct TrackingPlot: View {
  let listening: RecordingListening
  let recording: PracticeSession
  let data: TakePlotData

  var body: some View {
    let time = listening.recordingTime
    let title = data.title(of: listening.clip(.recording)?.name ?? "Recording")
    VStack(alignment: .leading, spacing: 12) {
      Text(title).font(.subheadline).foregroundStyle(Studio.secondary)
      TakePlot(recording: recording, data: data, cursor: time, onDrag: listening.seekRecording)
        .frame(height: 200)
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(time.map(data.reading) ?? data.summary)
        .accessibilityAdjustableAction { direction in
          let step = max(0.1, data.duration / 20)
          let next = (time ?? 0) + (direction == .increment ? step : -step)
          listening.seekRecording(to: max(0, min(data.duration, next)))
        }
      if let time {
        Text(data.reading(at: time)).font(.subheadline).monospacedDigit()
          .foregroundStyle(Studio.secondary).accessibilityHidden(true)
      }
    }
  }
}

struct TakePlot: View {
  let recording: PracticeSession
  let data: TakePlotData
  var cursor: Double?
  var onDrag: ((Double) -> Void)?

  var body: some View {
    PlotFrame(
      scale: data.scale, startLabel: Phone.clock(0), endLabel: Phone.clock(data.duration)
    ) {
      plot.modifier(TimeDrag(duration: data.duration) { onDrag?($0) })
    }
  }

  @ViewBuilder
  private var plot: some View {
    if data.plot == .spectrum {
      SpectrogramView(data: recording.result.spectrogram)
        .overlay {
          LinePlot(lines: [], scale: data.scale, duration: data.duration, cursor: cursor)
        }
    } else if data.line.segments.isEmpty {
      Text("Not enough voice to measure").font(.subheadline)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else {
      LinePlot(lines: [data.line], scale: data.scale, duration: data.duration, cursor: cursor)
    }
  }
}

struct TakePlotData {
  let plot: AnalysisPlot
  let line: PlotLine
  let scale: PlotScale
  let duration: Double

  init(_ recording: PracticeSession, plot: AnalysisPlot) {
    self.plot = plot
    let result = recording.result
    duration = result.metrics.duration
    switch plot {
    case .pitch:
      line = PlotLine(
        segments: PlotLine.split(result.acousticFrames.pitch, maxGap: 0.08) {
          $0 > 0 && $1 > 0 && abs(12 * log2($1 / $0)) > 5
        }.filter { $0.count > 1 }, color: Studio.accent)
      let values = line.segments.joined().map(\.value)
      scale = PlotScale(low: values.min() ?? 100, high: values.max() ?? 200)
    case .loudness:
      line = PlotLine(
        segments: PlotLine.split(result.acousticFrames.loudness, maxGap: 1),
        color: Studio.accent)
      scale = PlotScale(range: -60...0, ticks: [-60, -40, -20, 0])
    case .spectrum:
      line = PlotLine(segments: [], color: Studio.accent)
      scale = PlotScale(range: 0...8, ticks: [0, 2, 4, 6, 8])
    }
  }

  /// "Recording 1 pitch (Hz)"
  func title(of name: String) -> String {
    switch plot {
    case .pitch: "\(name) pitch (Hz)"
    case .loudness: "\(name) loudness (dBFS)"
    case .spectrum: "\(name) spectrum (kHz)"
    }
  }

  private var unit: String { plot == .pitch ? "Hz" : "dBFS" }

  func reading(at time: Double) -> String {
    guard plot != .spectrum else { return Phone.clock(time) }
    let value = line.value(at: time).map { "\(Int($0.rounded())) \(unit)" } ?? "no voice"
    return "\(Phone.clock(time)) · \(value)"
  }

  var summary: String {
    guard plot != .spectrum else { return "Low to high frequencies over \(Phone.spoken(duration))" }
    let values = line.segments.joined().map(\.value)
    guard let low = values.min(), let high = values.max() else {
      return "Not enough voice to measure"
    }
    return
      "From \(Int(low.rounded())) to \(Int(high.rounded())) \(unit) over \(Phone.spoken(duration))"
  }
}
