import SwiftUI
import VoiceCoachCore
import VoiceCoachSession

/// The reference at full width, opened from Practice. It works before anything is recorded.
struct ReferencePlayerScreen: View {
  @Environment(AppState.self) private var app
  @Environment(\.dynamicTypeSize) private var size

  var body: some View {
    if let session = app.session, let reference = session.mimicReference {
      let clip = SoundClip(reference: reference)
      let words = reference.take.transcription?.words ?? []
      CardPage {
        VStack(alignment: .leading, spacing: 12) {
          HStack {
            Eyebrow(clip.name)
            Spacer()
            SpeedMenu().padding(.vertical, -12).disabled(!clip.isAvailable)
          }
          if session.hidesWords {
            Text("Words are hidden.").foregroundStyle(Studio.secondary)
          } else if let text = reference.take.transcription?.text {
            Text(text).font(text.count > 90 ? .headline : .title3.weight(.semibold))
          }
          if clip.isAvailable {
            track(clip)
            transport(clip)
          } else {
            Label("Audio is unavailable", systemImage: "speaker.slash")
          }
        }
        .card()
        if clip.isAvailable {
          if words.isEmpty {
            jumps(clip)
          } else {
            WordStepper(
              clip: clip, recording: reference.take, words: words, position: position(clip),
              isHidden: session.hidesWords
            ) { app.player.seek(clip, to: $0) }
          }
        }
      }
      .navigationTitle("Playback")
    }
  }

  private func position(_ clip: SoundClip) -> Double { app.player.position(in: clip) ?? 0 }

  private func track(_ clip: SoundClip) -> some View {
    VStack(spacing: 8) {
      SeekableWave(clip: clip, height: 108)
      HStack {
        Text(Phone.clock(position(clip))).fontWeight(.medium)
        Spacer()
        Text(Phone.clock(clip.duration)).foregroundStyle(Studio.secondary)
      }
      .monospacedDigit()
      .accessibilityHidden(true)
    }
  }

  private func transport(_ clip: SoundClip) -> some View {
    let isPlaying = app.player.isPlaying(clip)
    let time = position(clip)
    let replay = !isPlaying && clip.isAtEnd(time)
    let verb = isPlaying ? "Pause" : replay ? "Replay" : time > 0 ? "Resume" : "Play"
    let layout =
      size.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      : AnyLayout(HStackLayout(spacing: 48))
    return layout {
      TextButton(
        title: verb,
        symbol: isPlaying ? "pause.fill" : replay ? "arrow.counterclockwise" : "play.fill"
      ) {
        // A word that plays gives way to the full clip, from where that was.
        app.player.endPreview()
        app.player.toggle(clip)
      }
      .accessibilityLabel("\(verb) reference")
      TextButton(title: "Stop", symbol: "stop.fill") { app.player.stop() }
        .accessibilityLabel("Stop playback")
    }
    .frame(maxWidth: .infinity, alignment: size.isAccessibilitySize ? .leading : .center)
  }

  private func jumps(_ clip: SoundClip) -> some View {
    Spread {
      TextButton(title: "Back 5 seconds", symbol: "gobackward.5") {
        app.player.seek(clip, to: position(clip) - 5)
      }
      Spacer(minLength: 0)
      TextButton(title: "Forward 5 seconds", symbol: "goforward.5") {
        app.player.seek(clip, to: position(clip) + 5)
      }
    }
    .font(.subheadline)
    .card()
  }
}
