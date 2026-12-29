import VoiceCoachCore

/// A creation-only choice. Adjusted phrases are transcribed again after trimming.
struct PracticeClipSelection: Equatable {
  let phraseID: Int?
  var start: Double
  var end: Double

  static let minimumDuration = 1.0
  /// Two times exactly one second apart can differ by a little less.
  private static let rounding = 1e-9

  var duration: Double { end - start }

  func isValid(in audioDuration: Double) -> Bool {
    audioDuration.isFinite && start.isFinite && end.isFinite
      && start >= 0 && end <= audioDuration
      && duration >= Self.minimumDuration - Self.rounding
  }
}

extension PracticeClipSelection {
  init(_ clip: SuggestedPracticeClip) {
    self.init(phraseID: clip.id, start: clip.start, end: clip.end)
  }
}

struct PracticeClipEditor {
  private(set) var clips: [SuggestedPracticeClip]
  let duration: Double
  private(set) var selectedIDs: Set<Int> = []
  private(set) var activeID: Int?
  private(set) var usesCustomClip = false
  /// The range chosen by ear was moved, so it is worth returning to.
  private(set) var customIsEdited = false
  private var adjusted: [Int: PracticeClipSelection] = [:]
  private(set) var custom: PracticeClipSelection

  init(clips: [SuggestedPracticeClip] = [], duration: Double = 0) {
    self.clips = clips
    self.duration = duration
    custom = PracticeClipSelection(phraseID: nil, start: 0, end: min(duration, 20))
    if let first = clips.first {
      selectedIDs = [first.id]
      activeID = first.id
    } else {
      usesCustomClip = true
    }
  }

  func selection(for clip: SuggestedPracticeClip) -> PracticeClipSelection {
    adjusted[clip.id] ?? PracticeClipSelection(clip)
  }

  var activeClip: SuggestedPracticeClip? { clips.first { $0.id == activeID } }
  var activeSelection: PracticeClipSelection {
    activeClip.map { selection(for: $0) } ?? custom
  }
  var activeIsAdjusted: Bool { activeID.map { adjusted[$0] != nil } ?? false }
  var creationSelections: [PracticeClipSelection] {
    if usesCustomClip { return [custom] }
    return clips.filter { selectedIDs.contains($0.id) }.map { selection(for: $0) }
  }

  mutating func select(_ id: Int) {
    guard clips.contains(where: { $0.id == id }) else { return }
    selectedIDs.insert(id)
    activeID = id
    usesCustomClip = false
  }

  mutating func setSelected(_ id: Int, selected: Bool) {
    guard clips.contains(where: { $0.id == id }) else { return }
    if selected {
      select(id)
    } else {
      selectedIDs.remove(id)
      if activeID == id { activeID = clips.first { selectedIDs.contains($0.id) }?.id }
      usesCustomClip = false
    }
  }

  mutating func chooseCustomClip() {
    let current = activeSelection
    custom = PracticeClipSelection(phraseID: nil, start: current.start, end: current.end)
    returnToCustomClip()
  }

  /// Back to the range chosen by ear, as it was left.
  mutating func returnToCustomClip() {
    selectedIDs = []
    activeID = nil
    usesCustomClip = true
  }

  /// Adds phrases found while the clip was already being cut. The selection stays as it is.
  mutating func offer(_ found: [SuggestedPracticeClip]) {
    if clips.isEmpty { clips = found }
  }

  mutating func setBoundary(_ value: Double, isStart: Bool) {
    guard value.isFinite, duration >= 1 else { return }
    var range = activeSelection
    if isStart {
      range.start = min(max(0, value), range.end - 1)
    } else {
      range.end = max(min(duration, value), range.start + 1)
    }
    if let clip = activeClip {
      selectedIDs.insert(clip.id)
      // Returning a keyboard nudge to its original value must not trigger new recognition.
      if abs(range.start - clip.start) < 1e-9 { range.start = clip.start }
      if abs(range.end - clip.end) < 1e-9 { range.end = clip.end }
      if range.start == clip.start && range.end == clip.end {
        adjusted[clip.id] = nil
      } else {
        adjusted[clip.id] = range
      }
    } else {
      if range != custom { customIsEdited = true }
      custom = range
      usesCustomClip = true
    }
  }

  mutating func resetActiveClip() {
    if let id = activeID { adjusted[id] = nil }
  }
}
