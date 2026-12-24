import SwiftUI
import UIKit
import VoiceCoachCore

/// The iPhone app's look in one place. Colors live in Assets.xcassets with a light and a dark
/// value: AccentColor for tappable text, BrandFill for solid buttons, SoftFill behind blue symbols,
/// RecordFill for live recording, RecordText for red text, WarningText for warnings, SecondaryText
/// for details, StudioBackground and StudioCard for the page and its cards.
enum Phone {
  static let margin: CGFloat = 16
  static let cardPadding: CGFloat = 16
  static let cardSpacing: CGFloat = 10
  static let cardRadius: CGFloat = 20
  static let brand = Color("BrandFill")
  static let soft = Color("SoftFill")
  static let record = Color("RecordFill")
  /// Red for text. In dark mode it is lighter than the fill, so it can be read.
  static let recordText = Color("RecordText")
  static let warning = Color("WarningText")
  /// The reference in waveforms and charts: neutral, so it never reads as another take.
  static let reference = Color.primary.opacity(0.62)

  /// "+1.2", "-0.4" or a plain "0.0".
  static func signed(_ value: Double) -> String {
    let rounded = (value * 10).rounded() / 10
    return (rounded == 0 ? 0 : rounded).formatted(
      .number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))
  }

  /// "0:02.1", as every clip length and position reads.
  static func clock(_ seconds: Double) -> String {
    let tenths = Int((max(0, seconds) * 10).rounded())
    return "\(tenths / 600):" + String(format: "%02d.%d", tenths / 10 % 60, tenths % 10)
  }

  static func spoken(_ seconds: Double) -> String {
    Duration.seconds(seconds).formatted(
      .units(
        allowed: [.minutes, .seconds], width: .wide, fractionalPart: .show(length: 1)))
  }
}

// MARK: - Page

/// A scrolling page of cards.
struct CardPage<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Phone.cardSpacing) { content }
        .padding(.horizontal, Phone.margin)
        .padding(.vertical, 8)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
    }
    .background(Studio.background)
    .navigationBarTitleDisplayMode(.inline)
  }
}

struct StudioList<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    List { Group { content }.listRowBackground(Studio.surface) }
      .scrollContentBackground(.hidden)
      .contentMargins(.horizontal, Phone.margin, for: .scrollContent)
      .background(Studio.background)
  }
}

extension View {
  func card(padding: CGFloat = Phone.cardPadding) -> some View {
    self.padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .studioCard(cornerRadius: Phone.cardRadius)
  }

  /// One full-width main action pinned to the bottom of a screen.
  func mainAction() -> some View {
    buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
      .tint(Phone.brand)
  }

  /// Pins one button above the home indicator, in line with the cards.
  func bottomAction<Action: View>(@ViewBuilder _ action: () -> Action) -> some View {
    safeAreaInset(edge: .bottom) {
      action()
        .padding(.horizontal, Phone.margin)
        .padding(.vertical, 10)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(Studio.background.ignoresSafeArea())
    }
    // Fills the strip between the button and the keyboard too.
    .background(Studio.background.ignoresSafeArea())
  }
}

struct Eyebrow: View {
  let text: String
  init(_ text: String) { self.text = text }

  var body: some View {
    Text(text).font(.footnote.weight(.semibold)).textCase(.uppercase).tracking(1.4)
      .foregroundStyle(Studio.secondary)
      .accessibilityAddTraits(.isHeader)
  }
}

/// The line of help below a group of rows.
struct Footnote: View {
  let text: String
  init(_ text: String) { self.text = text }

  var body: some View { Text(text).foregroundStyle(Studio.secondary) }
}

/// Two things side by side, one above the other when large text needs the room.
struct Spread<Content: View>: View {
  @ViewBuilder let content: Content
  @Environment(\.dynamicTypeSize) private var size

  var body: some View {
    if size.isAccessibilitySize {
      VStack(alignment: .leading, spacing: 4) { content }
    } else {
      ViewThatFits(in: .horizontal) {
        HStack { content }
        VStack(alignment: .leading, spacing: 4) { content }
      }
    }
  }
}

// MARK: - Buttons and rows

/// Blue text with a symbol. The tappable area is always at least 44 points high.
struct TextButton: View {
  let title: String
  var symbol: String?
  var role: ButtonRole?
  let action: () -> Void

  var body: some View {
    Button(role: role, action: action) {
      Group {
        if let symbol { Label(title, systemImage: symbol) } else { Text(title) }
      }
      .fontWeight(.medium)
      .foregroundStyle(role == .destructive ? Phone.recordText : Studio.accent)
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}

/// A row that opens another screen: symbol, title, optional detail and a chevron.
struct LinkRow: View {
  let title: String
  var detail: String?
  let symbol: String
  var showsChevron = true
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 12) {
        RowLabel(title: title, detail: detail, symbol: symbol)
        Spacer(minLength: 0)
        if showsChevron { Chevron() }
      }
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}

struct Chevron: View {
  var body: some View {
    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
      .foregroundStyle(Studio.secondary).accessibilityHidden(true)
  }
}

/// A blue symbol, a title and an optional line of help.
struct RowLabel: View {
  let title: String
  var detail: String?
  let symbol: String
  @ScaledMetric(relativeTo: .title3) private var symbolWidth: CGFloat = 28

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: symbol)
        .font(.title3)
        .foregroundStyle(Studio.accent)
        .frame(width: symbolWidth)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(title).fontWeight(.medium).foregroundStyle(Studio.ink)
        if let detail {
          Text(detail).font(.subheadline).foregroundStyle(Studio.secondary)
        }
      }
      .multilineTextAlignment(.leading)
    }
    .padding(.vertical, detail == nil ? 0 : 4)
  }
}

/// One idea in a short explanation: a large symbol, a heading and a sentence or two.
struct ExplainerRow: View {
  let symbol: String
  let title: String
  let text: String

  init(_ symbol: String, _ title: String, _ text: String) {
    self.symbol = symbol
    self.title = title
    self.text = text
  }

  var body: some View {
    HStack(alignment: .top, spacing: 16) {
      Image(systemName: symbol).font(.title).foregroundStyle(Studio.accent)
        .frame(width: 44).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.headline)
        Text(text).font(.subheadline).foregroundStyle(Studio.secondary)
      }
      .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
  }
}

struct CheckmarkToggleStyle: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Button {
      configuration.isOn.toggle()
    } label: {
      Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
        .font(.title2)
        .foregroundStyle(configuration.isOn ? Studio.accent : Studio.secondary)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
  }
}

// MARK: - Waveform

/// A recording drawn as bars. What was already heard keeps its color; the rest turns gray.
struct WaveBars: View {
  let levels: [Float]
  var color: Color = Studio.accent
  /// 0 to 1, or nil at rest.
  var progress: Double?
  var barWidth: CGFloat = 2
  var spacing: CGFloat = 1.5

  var body: some View {
    Canvas { context, size in
      let step = barWidth + spacing
      let count = Int(size.width / step)
      guard count > 0, !levels.isEmpty else { return }
      let loudest = max(levels.max() ?? 1, 0.02)
      let playhead = progress.map { CGFloat($0) * size.width }
      for index in 0..<count {
        let first = index * levels.count / count
        let last = max(first + 1, (index + 1) * levels.count / count)
        let level = CGFloat((levels[first..<min(last, levels.count)].max() ?? 0) / loudest)
        let x = CGFloat(index) * step
        let height = max(barWidth, level * size.height)
        let isHeard = playhead.map { x <= $0 } ?? true
        context.fill(
          Path(
            roundedRect: CGRect(
              x: x, y: (size.height - height) / 2, width: barWidth, height: height),
            cornerRadius: barWidth / 2),
          with: .color(isHeard ? color : Studio.secondary.opacity(0.4)))
      }
      if let playhead {
        context.fill(
          Path(CGRect(x: min(playhead, size.width - 1.5), y: 0, width: 1.5, height: size.height)),
          with: .color(Studio.ink))
      }
    }
  }
}

/// Tap or drag sideways to choose a time. An up or down drag still scrolls the page.
struct TimeDrag: ViewModifier {
  let duration: Double
  let onChange: (Double) -> Void
  @State private var width: CGFloat = 1

  func body(content: Content) -> some View {
    content
      .contentShape(Rectangle())
      .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = max($0, 1) }
      .onTapGesture { onChange(time($0.x)) }
      .gesture(
        SidewaysPan(onChanged: { onChange(time($0)) }, onEnded: { onChange(time($0)) }))
  }

  private func time(_ x: CGFloat) -> Double {
    TimelineScale.time(for: x, width: width, duration: duration)
  }
}
