import SwiftUI
import UIKit

/// The one large button at the bottom of a screen, with a short cue above or below it.
struct DockButton: View {
  enum Style { case main, stop, outlined }

  let title: String
  var symbol: String?
  var style = Style.main
  let action: () -> Void
  @State private var shownAt = TimeInterval.infinity

  var body: some View {
    Button {
      if !TapSequence.repeats(from: shownAt) { action() }
    } label: {
      Group {
        if let symbol { Label(title, systemImage: symbol) } else { Text(title) }
      }
      .font(.headline)
      .foregroundStyle(style == .outlined ? Studio.accent : .white)
      .lineLimit(1).minimumScaleFactor(0.65)
      .frame(maxWidth: .infinity, minHeight: 56)
      .padding(.horizontal, 8)
      .background(fill, in: Capsule())
      .overlay {
        if style == .outlined { Capsule().stroke(Studio.accent, lineWidth: 1) }
      }
      .contentShape(Capsule())
    }
    .buttonStyle(PressStyle())
    .onAppear { shownAt = ProcessInfo.processInfo.systemUptime }
  }

  private var fill: Color {
    switch style {
    case .main: Phone.brand
    case .stop: Phone.record
    case .outlined: Phone.soft
    }
  }
}

private struct PressStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.7 : 1)
  }
}

/// A line that says what the button does, or what the microphone is doing.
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
