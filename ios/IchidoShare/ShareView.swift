import SwiftUI

/// Progress, then where to go next. iOS doesn't let a share extension open its app, so this says to.
struct ShareView: View {
  let session: ShareSession
  let close: () -> Void

  var body: some View {
    NavigationStack {
      ScrollView {
        content
          .padding(24)
          .frame(maxWidth: .infinity)
          .containerRelativeFrame(.vertical, alignment: .center) { height, _ in height * 0.8 }
      }
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("Ichido")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { toolbar }
    }
    .onChange(of: session.phase) { _, phase in
      if let text = phase.announcement {
        UIAccessibility.post(notification: .announcement, argument: text)
      }
    }
  }

  @ViewBuilder private var content: some View {
    switch session.phase {
    case .copying:
      ProgressView(session.progress)
        .progressViewStyle(CopyingStyle())
    case .saved:
      ContentUnavailableView(
        ShareText.ready, systemImage: "checkmark.circle",
        description: Text(ShareText.next))
    case .failed(let problem):
      ContentUnavailableView {
        Label(problem.title, systemImage: "exclamationmark.triangle")
      } description: {
        Text(problem.advice)
      } actions: {
        if problem.canRetry {
          Button("Try again") { session.start() }.buttonStyle(.borderedProminent)
        }
      }
    }
  }

  @ToolbarContentBuilder private var toolbar: some ToolbarContent {
    switch session.phase {
    case .copying:
      ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: close) }
    case .saved:
      ToolbarItem(placement: .confirmationAction) { Button("Done", action: close) }
    case .failed:
      ToolbarItem(placement: .cancellationAction) { Button("Close", action: close) }
    }
  }
}

/// A bar once the length of the wait is known, which it often isn't.
private struct CopyingStyle: ProgressViewStyle {
  func makeBody(configuration: Configuration) -> some View {
    VStack(spacing: 16) {
      if let done = configuration.fractionCompleted, done > 0 {
        ProgressView(value: done)
      } else {
        ProgressView().controlSize(.large)
      }
      Text("Copying the clip…")
    }
    .accessibilityElement(children: .combine)
  }
}

private enum ShareText {
  static let ready = "Ready in Ichido"
  static let next =
    "Open Ichido within \(SharedInbox.retentionDays) days to choose a phrase."
}

extension ShareSession.Phase {
  fileprivate var announcement: String? {
    switch self {
    case .copying: nil
    case .saved: "\(ShareText.ready). \(ShareText.next)"
    case .failed(let problem): "\(problem.title). \(problem.advice)"
    }
  }
}

extension ShareProblem {
  fileprivate var title: String {
    switch self {
    case .noAudio: "This video has no sound"
    case .noSpace: "Not enough space"
    case .inboxFull: "Too many clips are waiting"
    default: "Couldn’t add the clip"
    }
  }

  fileprivate var advice: String {
    switch self {
    case .unsupported: "Share one audio or video file from Files or Photos."
    case .notDelivered: "The file didn’t arrive. Check that it is on this iPhone, then try again."
    case .unreadable: "Ichido can’t read this file. Try another audio or video file."
    case .noAudio: "Try a video with sound or an audio file."
    case .noSpace: "Free up space on this iPhone, then try again."
    case .inboxFull: "Open Ichido to use the clips you already shared, then share this one again."
    case .unavailable: "Open Ichido and import the clip from its More menu."
    }
  }

  fileprivate var canRetry: Bool {
    switch self {
    case .notDelivered, .noSpace: true
    case .unsupported, .unreadable, .noAudio, .inboxFull, .unavailable: false
    }
  }
}
