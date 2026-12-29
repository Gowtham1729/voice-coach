import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Every recording of a practice, newest first. The round button previews one here, and the rest of
/// the row opens it. Holding a row offers a new practice from it.
struct RecordingsList: View {
  /// Free speech and a new line have no practice until their first recording is saved.
  let session: CoachingSession?

  var body: some View {
    let newestFirst = Array((session?.takes ?? []).reversed())
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text("Recordings").font(.title3.weight(.semibold))
      if !newestFirst.isEmpty {
        Text("\(newestFirst.count)").foregroundStyle(Studio.secondary)
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
    .padding(.horizontal, 4)
    .padding(.top, 8)
    if let session, !newestFirst.isEmpty {
      // Each row looks for its audio file, so only the ones on screen are made.
      LazyVStack(spacing: 0) {
        ForEach(newestFirst) { take in
          RecordingRow(take: take, session: session).id(take.id)
          if take.id != newestFirst.last?.id { Divider().padding(.horizontal, 10) }
        }
      }
      .studioCard(cornerRadius: Phone.cardRadius)
    } else {
      Text("No recordings yet").foregroundStyle(Studio.secondary).card()
    }
  }
}

private struct RecordingRow: View {
  @Environment(AppState.self) private var app
  let take: PracticeSession
  let session: CoachingSession

  var body: some View {
    let clip = SoundClip(take: take, in: session)
    let isActive = app.player.isActive(clip)
    HStack(spacing: 12) {
      PlayButton(clip: clip).disabled(!clip.isAvailable)
      Button(action: openDetails) {
        HStack(spacing: 8) {
          VStack(alignment: .leading, spacing: 3) {
            Text(clip.name).fontWeight(.medium).foregroundStyle(Studio.ink)
            Text(app.player.progressText(clip) ?? detail(clip))
              .font(.subheadline.monospacedDigit()).foregroundStyle(Studio.secondary)
            if isActive {
              ProgressView(value: min(app.player.time, clip.duration), total: clip.duration)
                .accessibilityHidden(true)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .multilineTextAlignment(.leading)
          Chevron()
        }
        .padding(.vertical, 10)
        .frame(minHeight: 66)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(clip.name) details")
      .accessibilityValue(detail(clip))
      .contextMenu {
        if app.canUseAsReference(take) {
          Button("Use as reference…", systemImage: "quote.bubble") { app.useAsReference(take) }
        }
      }
    }
    .padding(.leading, 8)
    .padding(.trailing, 14)
  }

  private func openDetails() { app.path.append(.details(take.id)) }

  private func detail(_ clip: SoundClip) -> String {
    [
      session.isPartial(take.id) ? "Stopped early" : nil,
      clip.isAvailable ? nil : "Audio is missing",
      take.createdAt.recordingTime, Phone.clock(clip.duration),
    ].compactMap { $0 }.joined(separator: " · ")
  }
}

extension Date {
  /// A time today, and a day before that.
  fileprivate var recordingTime: String {
    Calendar.current.isDateInToday(self)
      ? formatted(date: .omitted, time: .shortened)
      : formatted(.dateTime.day().month(.abbreviated).hour().minute())
  }
}
