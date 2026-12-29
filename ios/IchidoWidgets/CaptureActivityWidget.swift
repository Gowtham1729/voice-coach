import ActivityKit
import SwiftUI
import WidgetKit

/// Shows that Ichido records another app's sound while the person is in that app.
struct CaptureActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: CaptureActivityAttributes.self) { context in
      CapturePanel(status: CaptureStatus(context), captureID: context.attributes.captureID)
        .padding(16)
    } dynamicIsland: { context in
      let status = CaptureStatus(context)
      return DynamicIsland {
        DynamicIslandExpandedRegion(.bottom) {
          CapturePanel(status: status, captureID: context.attributes.captureID)
            .padding(.horizontal, 4)
            // iOS cuts off whatever is taller than 160 points.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
      } compactLeading: {
        CaptureSymbol(status: status)
      } compactTrailing: {
        CaptureTrailing(status: status)
      } minimal: {
        CaptureSymbol(status: status)
      }
    }
  }
}

enum CaptureStatus: Equatable {
  case waiting
  case recording(since: Date)
  case quiet(seconds: TimeInterval)
  /// Ichido stopped reporting, so nothing here can be trusted.
  case unknown

  init(_ context: ActivityViewContext<CaptureActivityAttributes>) {
    self.init(context.state, isStale: context.isStale)
  }

  init(_ state: CaptureActivityAttributes.ContentState, isStale: Bool) {
    if isStale {
      self = .unknown
    } else {
      switch state {
      case .waiting: self = .waiting
      case .recording(let since): self = .recording(since: since)
      case .quiet(let seconds): self = .quiet(seconds: seconds)
      }
    }
  }

  var title: LocalizedStringKey {
    switch self {
    case .waiting: "Waiting for app audio"
    case .recording: "Recording app audio"
    case .quiet: "Waiting for more audio"
    case .unknown: "Open Ichido to check"
    }
  }

  fileprivate var symbol: Image {
    switch self {
    case .waiting, .quiet: Image(systemName: "waveform.low")
    case .recording: Image("AppAudio")
    case .unknown: Image(systemName: "exclamationmark.circle")
    }
  }

  /// Ichido gets the other app's sound, whether or not there is any.
  fileprivate var isOn: Bool { self != .unknown }
}

/// Red while Ichido listens to the other app. The record dot appears only while sound is saved.
private struct CaptureSymbol: View {
  let status: CaptureStatus

  var body: some View {
    status.symbol
      .font(.body.weight(.semibold))
      .foregroundStyle(status.isOn ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
      .dynamicTypeSize(...DynamicTypeSize.large)
      .accessibilityLabel(status.title)
  }
}

/// The length of the saved sound. It is gray while it stands still.
private struct CaptureTime: View {
  let status: CaptureStatus

  var body: some View {
    switch status {
    case .recording(let since):
      Text(timerInterval: since...since.addingTimeInterval(90), countsDown: false)
        .monospacedDigit()
    case .quiet(let seconds): still(seconds)
    case .waiting: still(0).accessibilityHidden(true)
    case .unknown: EmptyView()
    }
  }

  private func still(_ seconds: TimeInterval) -> some View {
    Text(Duration.seconds(seconds.rounded(.down)), format: .time(pattern: .minuteSecond))
      .monospacedDigit().foregroundStyle(.secondary)
  }
}

private struct CaptureTrailing: View {
  let status: CaptureStatus

  var body: some View {
    #if compiler(>=6.4)
      if #available(iOS 27, *) { RoomyTrailing(status: status) } else { time }
    #else
      time
    #endif
  }

  private var time: some View { CompactTime(status: status) }
}

#if compiler(>=6.4)
  /// iOS 27 can ask for a narrower Island. The symbol alone still says what is going on.
  @available(iOS 27, *)
  private struct RoomyTrailing: View {
    let status: CaptureStatus
    @Environment(\.isDynamicIslandLimitedInWidth) private var isNarrow

    var body: some View { if !isNarrow { CompactTime(status: status) } }
  }
#endif

private struct CompactTime: View {
  let status: CaptureStatus

  var body: some View {
    if status.isOn {
      // A timer takes all the width it can get, which would stretch the Island.
      CaptureTime(status: status)
        .font(.subheadline.weight(.semibold))
        .multilineTextAlignment(.trailing)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .frame(width: 38, alignment: .trailing)
    }
  }
}

/// The Lock Screen and the expanded Island.
private struct CapturePanel: View {
  let status: CaptureStatus
  let captureID: UUID

  var body: some View {
    VStack(spacing: 12) {
      HStack(spacing: 8) {
        CaptureSymbol(status: status).accessibilityHidden(true)
        Text(status.title).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
        Spacer(minLength: 8)
        CaptureTime(status: status)
          .font(.headline)
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 64, alignment: .trailing)
      }
      .accessibilityElement(children: .combine)
      Button(intent: StopCaptureIntent(captureID: captureID)) {
        Label("Stop", systemImage: "stop.fill")
          .font(.headline)
          .foregroundStyle(.white)
          .frame(maxWidth: .infinity, minHeight: 32)
      }
      .buttonStyle(.borderedProminent)
      .buttonBorderShape(.capsule)
      // The red of Stop in the app.
      .tint(Color(red: 0.8, green: 0.14, blue: 0.19))
    }
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
  }
}
