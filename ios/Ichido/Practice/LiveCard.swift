import SwiftUI

/// Sound being recorded, from the microphone or from another app.
struct LiveCard: View {
  let title: String
  let elapsed: Double
  let levels: [Float]
  let note: String
  var warning: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Spread {
        Text(title).font(.headline).foregroundStyle(Phone.recordText)
        Spacer(minLength: 0)
        Text(Phone.clock(elapsed)).monospacedDigit()
      }
      LiveTrace(levels: levels).frame(height: 68).accessibilityHidden(true)
      if let warning {
        Label(warning, systemImage: "exclamationmark.triangle.fill")
          .font(.subheadline.weight(.medium)).foregroundStyle(Phone.warning)
      } else {
        Text(note).font(.subheadline).foregroundStyle(Studio.secondary)
      }
    }
    .card()
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.updatesFrequently)
  }
}

/// It grows from the left, then scrolls.
private struct LiveTrace: View {
  let levels: [Float]

  var body: some View {
    Canvas { context, size in
      let step: CGFloat = 5.6
      let visible = max(1, Int(size.width / step))
      context.fill(
        Path(CGRect(x: 0, y: size.height / 2 - 0.5, width: size.width, height: 1)),
        with: .color(Studio.line))
      for (index, level) in levels.suffix(visible).enumerated() {
        let height = max(4, CGFloat(level) * size.height)
        context.fill(
          Path(
            roundedRect: CGRect(
              x: CGFloat(index) * step, y: (size.height - height) / 2, width: 4, height: height),
            cornerRadius: 2), with: .color(Phone.record))
      }
    }
  }
}
