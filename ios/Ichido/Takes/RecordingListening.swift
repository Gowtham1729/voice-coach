import Foundation
import Observation
import VoiceCoachCore
import VoiceCoachSession

enum CompareView: String, CaseIterable, Identifiable {
  case words = "Words"
  case pitch = "Pitch"
  case timing = "Timing"
  case emphasis = "Emphasis"
  var id: Self { self }
}

/// The voice, the word and the view someone is on in one recording. Its details and Measurements
/// share it, so the sound and the place stay the same on both.
@MainActor
@Observable
final class RecordingListening {
  let id: UUID
  /// The words on screen belong to this voice.
  private(set) var voice = Voice.recording
  var view = CompareView.words { didSet { touched = nil } }
  /// The word both clips have in focus, by its place in the reference.
  private(set) var place: Int?
  /// A word of this voice alone that was tapped last, by its place in its transcript.
  private(set) var lone: Int?
  /// The word that was tapped last. Tapping it again offers more instead of playing it.
  private(set) var touched: Int?
  /// Where the chart looks, on the reference’s timeline, while a chosen word is in focus.
  private(set) var focus: Double?
  /// A word was chosen by hand, and nothing has moved since.
  private(set) var isChosen = false
  var isExpanded = false
  var showsReadings = false
  var plot = AnalysisPlot.pitch
  /// Where each voice waits when their words can't be lined up.
  private var waiting: [Voice: Double] = [:]
  @ObservationIgnored private unowned let app: AppState

  init(id: UUID, app: AppState) {
    self.id = id
    self.app = app
    if app.player.openClip?.isReference == true { voice = .reference }
  }

  private var player: SoundPlayer { app.player }

  // MARK: - What is open

  func clip(_ voice: Voice) -> SoundClip? {
    guard voice == .reference else { return app.clip(id) }
    return app.session?.mimicReference.map { SoundClip(reference: $0) }
  }
  var clip: SoundClip? { clip(voice) }

  func take(_ voice: Voice) -> PracticeSession? {
    voice == .reference ? app.session?.mimicReference?.take : app.recording(id)
  }
  var take: PracticeSession? { take(voice) }
  var hidesWords: Bool { app.session?.hidesWords ?? false }

  /// Nil when the two clips can't be compared, or when one of them can't be heard.
  var data: ComparisonData? {
    guard clip(.reference)?.isAvailable == true, clip(.recording)?.isAvailable == true else {
      return nil
    }
    return app.comparisonData(for: id)
  }

  /// The word in focus. A new transcript can take the old one away.
  func word(in data: ComparisonData) -> ComparisonData.Word? {
    data.places.first { $0.id == place } ?? data.places.first
  }

  /// The highlighted word in the transcript of this voice.
  var token: Int? {
    if let lone { return lone }
    if let data { return word(in: data)?.token(in: voice) }
    guard let clip, let position = player.position(in: clip) else { return nil }
    return token(at: position)
  }

  private func token(at time: Double) -> Int? {
    guard let words = take?.transcription?.words, !words.isEmpty else { return nil }
    return words.lastIndex { $0.start <= time + 0.02 } ?? 0
  }

  // MARK: - Opening

  /// Starts at the word there is advice about, or where the clip already is.
  func open() {
    guard place == nil, let data else { return }
    if let clip, player.position(in: clip) != nil {
      follow()
      return
    }
    let advised =
      switch app.recording(id).flatMap(app.insight) {
      case .suggestion(let suggestion): suggestion.target.referenceWordIndex
      case .check(let check): check.referenceIndex
      case .result(let result):
        data.places.first { $0.reference == result.referenceRange }?.id
      default: data.places.first?.id
      }
    if let word = data.places.first(where: { $0.id == advised }) { settle(on: word, in: data) }
  }

  private func settle(on word: ComparisonData.Word, in data: ComparisonData) {
    place = word.id
    lone = nil
    focus = data.focus(of: word)
  }

  // MARK: - The full clip

  /// While a word plays, the same button only stops it.
  func togglePlayback() {
    if player.isPreviewing { return player.endPreview() }
    guard let clip, clip.isAvailable else { return }
    if !player.isPlaying(clip) { release() }
    player.toggle(clip)
    follow()
  }

  func stop() {
    player.stop()
    release()
    waiting = [:]
    if let first = data?.places.first { place = first.id }
  }

  func seek(to time: Double) {
    guard let clip, clip.isAvailable else { return }
    release()
    player.seek(clip, to: time)
    follow()
  }

  /// Moves on the reference’s timeline, which the pitch chart uses for both voices.
  func seekPitch(to time: Double) {
    guard let data else { return }
    seek(to: voice == .reference ? time : data.time(time, from: .reference))
  }

  /// Moves on the recording’s timeline, which its own charts use.
  func seekRecording(to time: Double) {
    if voice == .reference, let data {
      seek(to: data.time(time, from: .recording))
    } else {
      if voice == .reference { listen(to: .recording) }
      seek(to: time)
    }
  }

  /// Changes the voice. With words that line up it goes on from the same word. Without, each
  /// voice keeps its own place and waits for Play.
  func listen(to other: Voice) {
    guard other != voice, let from = clip, let to = clip(other) else {
      return player.endPreview()
    }
    player.endPreview()
    let position = player.position(in: from)
    if let data, let position {
      player.switchTo(to, at: data.time(position, from: voice))
    } else {
      waiting[voice] = position
      player.stop()
      if let time = waiting[other] { player.seek(to, to: time) }
    }
    voice = other
    lone = nil
    touched = nil
  }

  /// Keeps the word in step with the full clip. A word that plays by itself never moves it.
  func follow() {
    guard let data, let clip, let position = player.position(in: clip),
      let word = data.word(at: position, in: voice), word.id != place
    else { return }
    place = word.id
  }

  private func release() {
    lone = nil
    touched = nil
    focus = nil
    isChosen = false
  }

  /// Where the recording’s own charts are, or nil when nothing is open.
  var recordingTime: Double? {
    guard let clip, let position = player.position(in: clip) else { return nil }
    if voice == .recording { return position }
    return data?.time(position, from: .reference)
  }

  /// Where the pitch chart is.
  func pitchTime(in data: ComparisonData) -> Double {
    if let focus { return focus }
    if let clip, let position = player.position(in: clip) {
      return voice == .reference ? position : data.time(position, from: .recording)
    }
    return word(in: data).map(data.focus) ?? 0
  }

  /// The chart marks a moment only once someone listens to it or asks for its readings.
  var showsPitchTime: Bool {
    showsReadings || !isChosen && clip.flatMap(player.position) != nil
  }

  // MARK: - One word

  /// Plays one word of this voice, and stops it when it already plays.
  func hear(_ token: Int) {
    guard !hidesWords, let clip, clip.isAvailable, let take,
      let words = take.transcription?.words, words.indices.contains(token)
    else { return }
    if let data, let word = data.places.first(where: { $0.token(in: voice) == token }) {
      choose(word, in: data)
    } else {
      lone = token
    }
    let word = words[token]
    player.preview(
      [.word(word.start...max(word.start, word.end), in: clip, of: take)], label: "word \(token)")
    touched = token
  }

  /// Plays the same place in both clips, the reference first.
  func compare(_ word: ComparisonData.Word) {
    guard let data, let reference = clip(.reference), let recording = clip(.recording),
      let referenceTake = take(.reference), let recordingTake = take(.recording)
    else {
      return
    }
    choose(word, in: data)
    touched = nil
    player.preview(
      [
        .word(word.reference, in: reference, of: referenceTake),
        .word(word.take, in: recording, of: recordingTake),
      ],
      label: "compare \(word.id)")
  }

  func showSuggestion(_ suggestion: WordSuggestion) {
    guard let data,
      let word = data.places.first(where: { $0.id == suggestion.target.referenceWordIndex })
    else { return }
    player.endPreview()
    player.pause()
    choose(word, in: data)
    view = suggestion.target.kind == .pitch ? .pitch : .emphasis
  }

  private func choose(_ word: ComparisonData.Word, in data: ComparisonData) {
    settle(on: word, in: data)
    isChosen = true
  }

  /// The next tap on this word offers its menu.
  func offersMenu(for token: Int) -> Bool { touched == token && !player.isPlaying }

  /// The menu was used, so the next tap plays the word again.
  func menuClosed() { touched = nil }

  /// The voice that is heard right now in a word or a pair.
  var heardVoice: Voice? {
    guard player.isPreviewing, let clip = player.current?.clip else { return nil }
    if clip.isReference { return .reference }
    return clip.id == id ? .recording : nil
  }
}
