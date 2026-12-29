import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// One recording. Its words, and the charts next to its reference, share one player at the bottom.
/// Everything opened from here stays with this recording.
struct RecordingDetailsScreen: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let id: UUID

  var body: some View {
    if let session = app.session, let take = session.takes.first(where: { $0.id == id }),
      let listening = app.listening, listening.id == id
    {
      let data = listening.data
      page(listening, data: data, take: take, session: session)
        .safeAreaInset(edge: .top, spacing: 0) {
          if data != nil { viewPicker(listening) }
        }
        .recordingPage(listening, take: take, session: session, title: session.name(of: id))
        .onChange(of: data == nil, initial: true) {
          if data == nil { listening.view = .words } else { listening.open() }
        }
    }
  }

  @ViewBuilder
  private func page(
    _ listening: RecordingListening, data: ComparisonData?, take: PracticeSession,
    session: CoachingSession
  ) -> some View {
    switch listening.view {
    case .timing where data != nil, .emphasis where data != nil:
      if let data {
        CompareBars(
          kind: listening.view == .timing ? .timing : .emphasis, data: data, listening: listening)
      }
    case .pitch where data != nil:
      if let data {
        CenteredPage { ComparePitch(data: data, listening: listening) }
      }
    default:
      RecordingWords(listening: listening, take: take, session: session, data: data)
    }
  }

  private func viewPicker(_ listening: RecordingListening) -> some View {
    @Bindable var listening = listening
    let picker = Picker("Compare", selection: $listening.view) {
      ForEach(CompareView.allCases) { Text($0.rawValue).tag($0) }
    }
    return Group {
      if size.isAccessibilitySize {
        picker.pickerStyle(.menu).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      } else {
        picker.pickerStyle(.segmented).controlSize(.large)
      }
    }
    .padding(.horizontal, Phone.margin)
    .padding(.vertical, 6)
    .frame(maxWidth: 640)
    .frame(maxWidth: .infinity)
    .background(Studio.background)
  }
}

/// Content that sits in the middle of the page while it is short, and scrolls when it isn't.
struct CenteredPage<Content: View>: View {
  @ViewBuilder let content: Content
  @State private var height: CGFloat = 0

  var body: some View {
    ScrollView {
      content
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity, minHeight: height)
    }
    .scrollBounceBehavior(.basedOnSize)
    .onGeometryChange(for: CGFloat.self) {
      $0.size.height
    } action: {
      height = $0
    }
    .background(Studio.background)
  }
}

// MARK: - What both screens of a recording share

extension View {
  /// The player, the menu and the title around the content of one recording.
  func recordingPage(
    _ listening: RecordingListening, take: PracticeSession, session: CoachingSession,
    title: String, isMeasurements: Bool = false
  ) -> some View {
    safeAreaInset(edge: .bottom, spacing: 0) {
      RecordingPlayer(listening: listening, showsLines: !isMeasurements && listening.view == .pitch)
    }
    .background(Studio.background)
    .navigationTitle(title)
    .navigationBarTitleDisplayMode(.inline)
    .modifier(
      RecordingMenu(
        listening: listening, take: take, session: session, isMeasurements: isMeasurements))
  }
}

private struct RecordingMenu: ViewModifier {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  let listening: RecordingListening
  let take: PracticeSession
  let session: CoachingSession
  let isMeasurements: Bool
  @State private var shares = false
  @State private var asksDelete = false

  func body(content: Content) -> some View {
    content
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Menu("More", systemImage: "ellipsis") {
            if !isMeasurements {
              Button("Measurements", systemImage: "slider.horizontal.3") {
                app.path.append(.measurements(take.id))
              }
            }
            Button("Share…", systemImage: "square.and.arrow.up") {
              app.player.endPreview()
              app.player.pause()
              shares = true
            }
            Divider()
            Button("Delete recording…", systemImage: "trash", role: .destructive) {
              asksDelete = true
            }
            .tint(Phone.recordText)
            .disabled(!model.canModifySession(session.id))
          }
        }
      }
      .sheet(isPresented: $shares) {
        ShareTakeSheet(
          take: take, session: session, plot: listening.plot, comparison: comparison)
      }
      .deleteTakeQuestion(isPresented: $asksDelete, take: take, session: session)
  }

  /// The chart on screen is the one to share.
  private var comparison: ComparisonChart? {
    guard !isMeasurements, listening.view != .words, let data = listening.data else { return nil }
    return ComparisonChart(
      view: listening.view, data: data, name: session.name(of: take.id),
      word: listening.word(in: data))
  }
}
