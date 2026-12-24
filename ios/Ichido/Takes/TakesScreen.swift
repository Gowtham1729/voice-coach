import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Every take, newest first. The triangle previews, the name selects, Details explains.
struct TakesScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @State private var deleting: PracticeSession?
  @State private var asksDelete = false

  var body: some View {
    if let session = app.session {
      StudioList {
        if let reference = session.mimicReference {
          Section {
            PlayerRow(clip: SoundClip(reference: reference))
              .listRowInsets(EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14))
          }
        }
        Section {
          ForEach(session.takes.reversed()) { take in
            TakeRow(take: take, session: session)
              .listRowInsets(EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14))
              .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                if model.canModifySession(session.id) {
                  Button("Delete", systemImage: "trash") { delete(take, in: session) }
                    .tint(Phone.record)
                }
              }
          }
        } header: {
          Eyebrow("Listen or select")
        } footer: {
          Footnote(
            session.takes.isEmpty
              ? "Your takes appear here after you record."
              : "Play to preview. Tap a take’s name to use it in Practice.")
        }
      }
      .navigationTitle("Takes")
      .navigationBarTitleDisplayMode(.inline)
      .deleteTakeQuestion(isPresented: $asksDelete, take: deleting, session: session)
    }
  }

  private func delete(_ take: PracticeSession, in session: CoachingSession) {
    if model.asksBeforeDeleting(take.id, in: session) {
      deleting = take
      asksDelete = true
    } else {
      app.deleteTake(take.id)
    }
  }
}

private struct TakeRow: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size
  let take: PracticeSession
  let session: CoachingSession

  var body: some View {
    let clip = SoundClip(take: take, in: session)
    let isPartial = session.isPartial(take.id)
    let isCurrent = app.take?.id == take.id
    let layout =
      size.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      : AnyLayout(HStackLayout(spacing: 8))
    layout {
      PlayButton(clip: clip, verb: "Preview")
        .disabled(isMissing)
      Button {
        // A take that stopped early can be heard and inspected, but not practiced.
        if isPartial { app.path.append(.takeDetails(take.id)) } else { app.use(take) }
      } label: {
        VStack(alignment: .leading, spacing: 3) {
          Spread {
            Text(clip.name).fontWeight(.medium).foregroundStyle(Studio.ink)
            if isCurrent {
              HStack(spacing: 4) {
                Image(systemName: "checkmark")
                Text("Current")
              }
              .font(.subheadline.weight(.medium))
              .foregroundStyle(Studio.accent)
            }
            if app.player.isPlaying(clip) {
              Text("Playing").font(.subheadline.weight(.medium)).foregroundStyle(Studio.accent)
            }
          }
          TakeRowDetail(clip: clip, detail: detail(isPartial: isPartial))
        }
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(isPartial ? "\(clip.name), stopped early" : "Use \(clip.name)")
      .accessibilityValue(
        [
          isCurrent ? "Current" : nil, app.player.isPlaying(clip) ? "Playing" : nil,
          detail(isPartial: isPartial), Phone.spoken(clip.duration),
        ].compactMap { $0 }.joined(separator: ", "))
      Button {
        app.path.append(.takeDetails(take.id))
      } label: {
        HStack(spacing: 6) {
          Text("Details").foregroundStyle(Studio.accent)
          Chevron()
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(clip.name) details")
    }
  }

  private var isMissing: Bool { !FileManager.default.fileExists(atPath: take.audioURL.path) }

  private func detail(isPartial: Bool) -> String {
    if isMissing { return "Audio is missing" }
    if isPartial { return "Stopped early" }
    if session.isMimic, InsightPicker.style(of: take, in: session) == .speakAlong {
      return PracticeStart.speakAlong.title
    }
    return Calendar.current.isDateInToday(take.createdAt)
      ? take.createdAt.formatted(date: .omitted, time: .shortened)
      : take.createdAt.formatted(.dateTime.day().month(.abbreviated))
  }
}

private struct TakeRowDetail: View {
  @Environment(AppState.self) private var app
  let clip: SoundClip
  let detail: String

  var body: some View {
    Group {
      if app.player.isActive(clip) {
        Text("\(Phone.clock(app.player.time)) / \(Phone.clock(clip.duration))")
      } else {
        Text("\(detail)   \(Phone.clock(clip.duration))")
      }
    }
    .font(.subheadline.monospacedDigit())
    .foregroundStyle(Studio.secondary)
  }
}
