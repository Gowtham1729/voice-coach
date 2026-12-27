import SwiftUI
import UIKit
import VoiceCoachCore
import VoiceCoachSession

/// The one working screen: the sentence, one useful thing about the current take, the player and
/// the microphone. Recording happens here too, so nothing moves away between two takes.
struct PracticeScreen: View {
  @Environment(AppState.self) private var app
  @EnvironmentObject private var model: AppModel
  @Environment(\.dynamicTypeSize) private var size
  @Environment(\.accessibilityReduceMotion) private var reducesMotion
  @State private var confirmsLeaving = false

  var body: some View {
    let recorder = app.recorder
    Group {
      if let draft = app.draft, recorder.phase == .ready {
        SaveTakeScreen(draft: draft, confirmsLeaving: $confirmsLeaving)
      } else {
        practice
      }
    }
    .background(Studio.background)
    .navigationTitle(showsLargeTitle ? "" : title)
    .navigationBarTitleDisplayMode(.inline)
    // While a take is being made, Cancel, Stop and Discard are the only ways out.
    .navigationBarBackButtonHidden(recorder.isBusy || leavingLosesDraft)
    .toolbar {
      if leavingLosesDraft, !recorder.isBusy {
        ToolbarItem(placement: .topBarLeading) {
          Button("Back", systemImage: "chevron.left") { confirmsLeaving = true }
        }
      }
      if let session = app.session, !recorder.isBusy, app.draft == nil {
        ToolbarItem(placement: .topBarTrailing) { PracticeMenu(session: session) }
      }
    }
  }

  private var leavingLosesDraft: Bool {
    app.draft.map { app.recorder.hasAudio($0) && !app.recorder.canRecover($0) } ?? false
  }

  private var showsLargeTitle: Bool {
    size.isAccessibilitySize && !app.recorder.isBusy && app.draft == nil
  }

  private var title: String {
    switch app.recorder.phase {
    case .listening: return PracticeStart.listenAndRepeat.title
    case .countdown: return "Get ready"
    case .recording:
      return app.recorder.request?.start == .speakAlong
        ? PracticeStart.speakAlong.title : "Recording"
    case .ready where app.draft != nil: return "Save recording"
    case .ready, .starting, .saving: break
    }
    if let session = app.session {
      guard !session.hidesWords else { return "Practice" }
      let name = model.safeTitle(of: session)
      let sentence = session.mimicReference?.take.transcription?.text ?? session.prompt
      return name == sentence || name == String(sentence.prefix(80)) ? "Practice" : name
    }
    return app.newPractice == .freeSpeech ? "Free speech" : "Your line"
  }

  private var practice: some View {
    ScrollViewReader { reader in
      CardPage {
        if showsLargeTitle {
          Text(title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
        }
        if let session = app.session, let take = app.take, !app.recorder.isBusy,
          take.id != session.completeTakes.last?.id
        {
          OlderTakeRow(session: session, take: take)
        }
        SentenceCard().id("sentence")
        if app.recorder.isBusy {
          LiveCards()
        } else {
          ReadyCards()
        }
      }
      .onChange(of: app.recorder.isBusy) { _, busy in
        if busy { reader.scrollTo("sentence", anchor: .top) }
      }
      .onChange(of: app.canUndo(.check)) { _, available in
        if available { reader.scrollTo(Skippable.check, anchor: .top) }
      }
      .onChange(of: app.canUndo(.suggestion)) { _, available in
        if available { reader.scrollTo(Skippable.suggestion, anchor: .top) }
      }
      .onChange(of: app.recorder.savedTakeID) { _, saved in
        guard let saved else { return }
        if let session = app.session {
          let name = session.name(of: saved)
          UIAccessibility.post(
            notification: .announcement,
            argument: session.isPartial(saved)
              ? "\(name) stopped early. Audio saved." : "\(name) saved")
        }
        // Move only enough to reveal coaching. Never scroll to the history links.
        withAnimation(reducesMotion ? nil : .default) {
          reader.scrollTo("feedback", anchor: size.isAccessibilitySize ? .top : nil)
        }
      }
    }
    .safeAreaInset(edge: .bottom, spacing: 0) { RecordPanel() }
  }
}

/// Everything under the sentence while the microphone is off.
private struct ReadyCards: View {
  @Environment(AppState.self) private var app

  var body: some View {
    @Bindable var app = app
    if app.recorder.microphoneIsDenied {
      NoticeCard(
        symbol: "mic.slash", title: "Microphone access is off",
        text: "Turn it on in iPhone Settings to record. You can still listen to your saved clips.")
    } else if let message = app.recorder.message {
      NoticeCard(symbol: "info.circle", title: nil, text: message)
    } else if app.needsMissingReference {
      NoticeCard(
        symbol: "speaker.slash", title: "The reference audio is missing",
        text: "Choose Direct to keep recording. Your recordings are still here.")
    }
    if let session = app.session {
      if let partial = app.pendingPartial {
        PartialCard(session: session, take: partial).id("feedback")
      } else {
        InsightCard(session: session).id("feedback")
      }
      if session.start == .speakAlong, !app.recorder.usesHeadphones, !app.isCoaching {
        NoticeCard(
          symbol: "headphones", title: "Use headphones",
          text:
            "Headphones help keep the reference out of your recording. If sound lags, try a wired pair.")
      }
      if !app.pair.isEmpty {
        ListeningPlayer(pair: app.pair.compactMap { app.clip($0.id) }, source: $app.listeningSource)
      }
      if !session.takes.isEmpty { links(session) }
    }
  }

  private var suggestionWord: Int? {
    if case .suggestion(let suggestion) = app.insight { return suggestion.target.referenceWordIndex }
    return nil
  }

  private func links(_ session: CoachingSession) -> some View {
    Spread {
      if app.take != nil {
        if app.comparisonData != nil, !session.hidesWords {
          link("Compare", symbol: "waveform") {
            app.path.append(.wordComparison(app.exploredWord ?? suggestionWord))
          }
        } else {
          link("Analysis", symbol: "chart.xyaxis.line") { app.openCharts() }
        }
        Spacer(minLength: 0)
      }
      link("History (\(session.takeCount))", symbol: "clock.arrow.circlepath") {
        app.path.append(.takes)
      }
    }
    .padding(.horizontal, 8)
  }

  private func link(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Label(title, systemImage: symbol).fontWeight(.medium).foregroundStyle(Studio.accent)
        Chevron()
      }
      .frame(minHeight: 48)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}

/// Shown when newer takes exist than the one being practiced.
private struct OlderTakeRow: View {
  @Environment(AppState.self) private var app
  let session: CoachingSession
  let take: PracticeSession

  var body: some View {
    Spread {
      Text(position).font(.subheadline.weight(.semibold))
      Spacer(minLength: 0)
      TextButton(title: "Latest", symbol: "arrow.turn.right.up") {
        if let latest = session.completeTakes.last { app.use(latest) }
      }
      .font(.subheadline)
    }
    .padding(.horizontal, 8)
  }

  /// "Recording 3 of 5" is only true while no take was deleted.
  private var position: String {
    let number = session.number(of: take.id)
    let hasGaps = session.nextTakeNumber - 1 != session.takeCount
    return hasGaps
      ? "Recording \(number) · \(session.takeCount) saved" : "Recording \(number) of \(session.takeCount)"
  }
}

private struct PartialCard: View {
  @Environment(AppState.self) private var app
  let session: CoachingSession
  let take: PracticeSession
  @State private var confirmsDelete = false

  var body: some View {
    let clip = SoundClip(take: take, in: session)
    VStack(alignment: .leading, spacing: 6) {
      Label("\(clip.name) stopped early", systemImage: "phone.down").font(.title3.weight(.semibold))
      Text(text).font(.subheadline).foregroundStyle(Studio.secondary)
      if let current = app.take {
        TextButton(title: "Continue with \(session.name(of: current.id))") { app.use(current) }
      }
      Spread {
        SequenceButton(title: "Play \(clip.name)", id: "partial", items: [SoundItem(clip: clip)])
        Spacer(minLength: 0)
        TextButton(title: "Delete \(clip.name)…", role: .destructive) { confirmsDelete = true }
      }
    }
    .card()
    .deleteTakeQuestion(isPresented: $confirmsDelete, take: take, session: session)
  }

  private var text: String {
    let base = "We saved the audio and left it out of comparisons."
    guard let current = app.take else { return base }
    return "\(base) \(session.name(of: current.id)) is still selected."
  }
}

struct NoticeCard: View {
  let symbol: String
  let title: String?
  let text: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Image(systemName: symbol).foregroundStyle(Studio.accent).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        if let title { Text(title).font(.title3.weight(.semibold)) }
        Text(text).foregroundStyle(title == nil ? Studio.ink : Studio.secondary)
      }
    }
    .card()
    .accessibilityElement(children: .combine)
  }
}
