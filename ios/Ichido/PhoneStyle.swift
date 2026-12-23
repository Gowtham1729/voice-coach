import SwiftUI
import VoiceCoachCore

/// Phone-only pieces. Colors live in Assets.xcassets with a light and a dark value:
/// - AccentColor: tappable text, icons and the selected tab.
/// - BrandFill: solid buttons with white on top.
/// - StudioBackground and StudioCard: the page and the panels on it (`Studio.background`, `.surface`).
struct StudioList<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    List { Group { content }.listRowBackground(Studio.surface) }
      .scrollContentBackground(.hidden)
      .background(Studio.background)
  }
}

/// A blue symbol, a title and an optional line of help.
struct RowLabel: View {
  let title: String
  var detail: String?
  let symbol: String

  var body: some View {
    HStack(spacing: 14) {
      Image(systemName: symbol)
        .font(.system(size: 20))
        .foregroundStyle(Studio.accent)
        .frame(width: 30)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(title).foregroundStyle(Studio.ink)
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

extension View {
  /// One full-width main action pinned to the bottom of a screen.
  func mainAction() -> some View {
    buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
      .tint(Color("BrandFill"))
  }
}

/// Record and Stop share one size and place, so the thumb never has to move.
struct RoundAction: View {
  let title: String
  let symbol: String
  let color: Color
  let action: () -> Void
  @Environment(\.isEnabled) private var isEnabled

  var body: some View {
    Button(action: action) {
      VStack(spacing: 6) {
        Image(systemName: symbol)
          .font(.system(size: 28, weight: .semibold))
          .foregroundStyle(.white)
          .frame(width: 76, height: 76)
          .background(color, in: Circle())
          .opacity(isEnabled ? 1 : 0.4)
        Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Studio.ink)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(title)
    .accessibilityAddTraits(.isButton)
    .accessibilityAction(.default, action)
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

/// The written line a practice was made for.
struct PromptCard: View {
  let text: String

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      SectionEyebrow(text: "Your line")
      Text(text).font(.title3.weight(.medium)).textSelection(.enabled)
    }
    .padding(18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .studioCard()
  }
}
