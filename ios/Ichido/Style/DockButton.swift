import SwiftUI
import UIKit

/// The one large button at the bottom of a screen, with a short cue above or below it.
struct DockButton: View {
  enum Style { case main, stop, soft }

  let title: String
  var symbol: String?
  var customSymbol: ImageResource?
  var style = Style.main
  let action: () -> Void
  @State private var shownAt = TimeInterval.infinity

  var body: some View {
    Button {
      if !TapSequence.repeats(from: shownAt) { action() }
    } label: {
      Group {
        if let customSymbol {
          Label(title, image: customSymbol)
        } else if let symbol {
          Label(title, systemImage: symbol)
        } else {
          Text(title)
        }
      }
      .font(.headline)
      .foregroundStyle(style == .soft ? Phone.dockTintText : .white)
      .multilineTextAlignment(.center)
      .padding(.horizontal, 16)
      .frame(maxWidth: .infinity, minHeight: 56)
      .background(fill, in: Capsule())
      .contentShape(Capsule())
    }
    .buttonStyle(PressStyle())
    .onAppear { shownAt = ProcessInfo.processInfo.systemUptime }
  }

  private var fill: Color {
    switch style {
    case .main: Phone.brand
    case .stop: Phone.record
    case .soft: Phone.dockTint
    }
  }
}

/// Starts the microphone, wherever it is shown.
struct RecordButton: View {
  let action: () -> Void

  var body: some View {
    DockButton(title: "Record", symbol: "mic", action: action)
      .accessibilityLabel("Record voice")
      .accessibilityHint("Starts your microphone.")
  }
}

/// Two dock buttons next to each other, or one above the other when their words don't fit.
struct DockPair: Layout {
  static let spacing: CGFloat = 12

  /// Equal widths when both fit in half, otherwise the first one takes what its words need. Nil
  /// when they need more than there is.
  static func widths(_ first: CGFloat, _ second: CGFloat, in width: CGFloat) -> [CGFloat]? {
    let room = width - spacing
    guard first + second <= room else { return nil }
    let left = min(max(room / 2, first), room - second)
    return [left, room - left]
  }

  private func frames(in width: CGFloat, _ subviews: Subviews) -> [CGRect] {
    let ideal = subviews.map { $0.sizeThatFits(.unspecified).width.rounded(.up) }
    let widths = ideal.count == 2 ? Self.widths(ideal[0], ideal[1], in: width) : nil
    let sizes = subviews.enumerated().map { index, view in
      let own = widths?[index] ?? width
      return CGSize(
        width: own, height: view.sizeThatFits(ProposedViewSize(width: own, height: nil)).height)
    }
    var origin = CGPoint.zero
    return sizes.map { size in
      defer {
        if widths == nil {
          origin.y += size.height + Self.spacing
        } else {
          origin.x += size.width + Self.spacing
        }
      }
      return CGRect(origin: origin, size: size)
    }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }
    let natural = ideal.reduce(0, +) + Self.spacing * CGFloat(max(0, ideal.count - 1))
    let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? natural
    return CGSize(width: width, height: frames(in: width, subviews).map(\.maxY).max() ?? 0)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    for (view, frame) in zip(subviews, frames(in: bounds.width, subviews)) {
      view.place(
        at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
        proposal: ProposedViewSize(frame.size))
    }
  }
}

private struct PressStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
  }
}

/// A line about what happens next, only where the button can't say it.
struct DockCue: View {
  let text: String
  init(_ text: String) { self.text = text }

  var body: some View {
    Text(text).font(.footnote).foregroundStyle(Studio.secondary)
      .multilineTextAlignment(.center).frame(maxWidth: .infinity)
  }
}

/// Knows when a tap is the rest of a double tap that began on the screen before. Record and Stop
/// share a place, so that second tap must not act on a button nobody has seen yet. A first tap,
/// VoiceOver and a tap somewhere else always count.
@MainActor
enum TapSequence {
  private static var count = 1
  private static var last: TimeInterval = 0
  private static var previous: TimeInterval = 0

  static func began(count: Int, at time: TimeInterval) {
    self.count = count
    previous = last
    last = time
  }

  static func repeats(
    from shown: TimeInterval, now: TimeInterval = ProcessInfo.processInfo.systemUptime
  ) -> Bool {
    count > 1 && previous < shown && now - last < 0.6
  }

  /// Watches touches in the whole window and never takes one away from it.
  struct Watcher: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { WindowView() }
    func updateUIView(_ view: UIView, context: Context) {}
  }

  private final class WindowView: UIView {
    private let recognizer = Recognizer(target: nil, action: nil)

    override func didMoveToWindow() {
      super.didMoveToWindow()
      recognizer.view?.removeGestureRecognizer(recognizer)
      window?.addGestureRecognizer(recognizer)
    }
  }

  private final class Recognizer: UIGestureRecognizer {
    override init(target: Any?, action: Selector?) {
      super.init(target: target, action: action)
      cancelsTouchesInView = false
      delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
      if let touch = touches.first {
        TapSequence.began(count: touch.tapCount, at: touch.timestamp)
      }
      state = .failed
    }
  }
}
