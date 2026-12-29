import SwiftUI
import VoiceCoachCore

struct PlotLine: Equatable {
  /// Each segment is one unbroken stretch of voice. The space between them stays empty.
  let segments: [[TimePoint]]
  let color: Color
  var isDashed = false

  /// The measured value at a time, or nil where nothing was voiced.
  func value(at time: Double) -> Double? {
    var nearest: TimePoint?
    for segment in segments {
      guard let first = segment.first, let last = segment.last,
        time >= first.time - 0.06, time <= last.time + 0.06
      else { continue }
      for point in segment where abs(point.time - time) <= 0.06 {
        if nearest.map({ abs(point.time - time) < abs($0.time - time) }) ?? true {
          nearest = point
        }
      }
    }
    return nearest?.value
  }

  /// Splits a contour at pauses and at jumps that are tracking mistakes, not melody.
  static func split(
    _ points: [TimePoint], maxGap: Double, maxJump: ((Double, Double) -> Bool)? = nil
  ) -> [[TimePoint]] {
    var segments: [[TimePoint]] = []
    for point in points {
      if let last = segments.last?.last, point.time - last.time <= maxGap,
        maxJump?(last.value, point.value) != true
      {
        segments[segments.count - 1].append(point)
      } else {
        segments.append([point])
      }
    }
    return segments
  }
}

/// Values up the side, a range that includes them, and round numbers for the lines.
struct PlotScale: Equatable {
  let range: ClosedRange<Double>
  let ticks: [Double]

  /// The smallest round step that needs at most `lines` lines.
  init(low: Double, high: Double, lines: Int = 5) {
    let span = max(high - low, 0.001)
    let steps: [Double] = [1, 2, 5, 10, 20, 25, 50, 100, 200, 500, 1000]
    let step = steps.first { span / $0 <= Double(lines - 1) } ?? 1000
    let bottom = (low / step).rounded(.down) * step
    let top = max((high / step).rounded(.up) * step, bottom + step)
    range = bottom...top
    ticks = Array(stride(from: bottom, through: top + step / 2, by: step))
  }

  init(range: ClosedRange<Double>, ticks: [Double]) {
    self.range = range
    self.ticks = ticks
  }

  func y(_ value: Double, height: CGFloat) -> CGFloat {
    let share = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
    return height * (1 - CGFloat(max(0, min(1, share))))
  }
}

/// Labels and lines around a plot. The plot itself fills the space it is given.
struct PlotFrame<Plot: View>: View {
  let scale: PlotScale
  /// Without them the plot has no line of times below it.
  var startLabel: String?
  var endLabel: String?
  var tickLabel: (Double) -> String = { $0.formatted(.number.precision(.fractionLength(0))) }
  @ScaledMetric(relativeTo: .caption) var labelWidth: CGFloat = 30
  var font = Font.caption
  @ViewBuilder let plot: Plot

  var body: some View {
    VStack(spacing: 6) {
      ZStack {
        GeometryReader { geometry in
          ForEach(scale.ticks, id: \.self) { tick in
            let y = scale.y(tick, height: geometry.size.height)
            Rectangle().fill(Studio.line).frame(height: 1).position(
              x: geometry.size.width / 2, y: y)
            Text(tickLabel(tick)).lineLimit(1).minimumScaleFactor(0.7)
              .frame(width: labelWidth, alignment: .trailing)
              .position(x: -labelWidth / 2 - 8, y: y)
          }
        }
        plot
      }
      .padding(.leading, labelWidth + 8)
      if let startLabel, let endLabel {
        HStack {
          Text(startLabel)
          Spacer()
          Text(endLabel)
        }
        .padding(.leading, labelWidth + 8)
      }
    }
    .font(font)
    .monospacedDigit()
    .foregroundStyle(Studio.secondary)
    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
  }
}

struct LinePlot: View {
  let lines: [PlotLine]
  let scale: PlotScale
  let duration: Double
  var cursor: Double?

  var body: some View {
    PlotCurves(lines: lines, scale: scale, duration: duration)
      .equatable()
      .overlay {
        if let cursor {
          GeometryReader { geometry in
            let width = geometry.size.width
            let x = TimelineScale.x(for: cursor, duration: duration, width: width)
            Rectangle().fill(Studio.ink).frame(width: 1.5).offset(x: min(x, width - 1.5))
          }
          .allowsHitTesting(false)
        }
      }
  }
}

/// Only redraw the curves when their data or layout changes.
private struct PlotCurves: View, Equatable {
  let lines: [PlotLine]
  let scale: PlotScale
  let duration: Double

  var body: some View {
    Canvas { context, size in
      for line in lines {
        for segment in line.segments {
          var path = Path()
          for (index, point) in segment.enumerated() {
            let place = CGPoint(
              x: TimelineScale.x(for: point.time, duration: duration, width: size.width),
              y: scale.y(point.value, height: size.height))
            if index == 0 { path.move(to: place) } else { path.addLine(to: place) }
          }
          context.stroke(
            path, with: .color(line.color),
            style: StrokeStyle(
              lineWidth: 2.4, lineCap: line.isDashed ? .butt : .round, lineJoin: .round,
              dash: line.isDashed ? [5, 3.5] : []))
        }
      }
    }
  }
}
