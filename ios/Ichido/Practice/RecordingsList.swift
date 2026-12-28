import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// Every recording of a practice, newest first. The round button previews one here, and the rest
/// of the row opens its details.
struct RecordingsList: View {
  let session: CoachingSession

  var body: some View {
    if !session.takes.isEmpty {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("Recordings").font(.title3.weight(.semibold))
        Text("\(session.takeCount)").foregroundStyle(Studio.secondary)
      }
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
      .padding(.horizontal, 4)
      .padding(.top, 8)
      let newestFirst = Array(session.takes.reversed())
      // Each row looks for its audio file, so only the ones on screen are made.
      LazyVStack(spacing: 0) {
        ForEach(newestFirst) { take in
          RecordingRow(take: take, session: session).id(take.id)
          if take.id != newestFirst.last?.id { Divider().padding(.horizontal, 10) }
        }
      }
      .studioCard(cornerRadius: Phone.cardRadius)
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
      Button {
        app.path.append(.details(take.id))
      } label: {
        HStack(spacing: 12) {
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
    }
    .padding(.leading, 8)
    .padding(.trailing, 14)
  }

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
