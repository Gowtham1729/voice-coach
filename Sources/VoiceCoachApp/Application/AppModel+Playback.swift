import Foundation

extension AppModel {
  func playCurrent() {
    guard !isRecording, !isAnalyzing else { return }
    cancelSoundListen()
    if isPlaying {
      pausePlayback()
      return
    }
    guard let take = selectedTake else { return }
    mimicPlaybackEnd = nil
    let duration = take.result.metrics.duration
    let startTime = playbackTime >= max(duration - 0.05, 0) ? 0 : playbackTime
    recorder.playbackVolume = 1
    do {
      try recorder.play(url: take.audioURL, from: startTime)
      playbackTime = startTime
      isPlaying = true
      startPlaybackTimer()
    } catch {
      presentError(
        title: "Playback failed",
        message: "This recording’s audio file is missing or unreadable.")
    }
  }

  func pausePlayback() {
    cancelSoundListen()
    recorder.pausePlayback()
    stopPlaybackTimer()
    isPlaying = false
  }

  func stopPlayback() {
    cancelSoundListen()
    replayBothPendingAttempt = false
    recorder.stopPlayback()
    stopPlaybackTimer()
    isPlaying = false
    playbackTime = 0
    mimicPlaybackEnd = nil
    if mimicPhase == .playingReference {
      if mimicShouldRecordAfterPlayback { pendingRetryTarget = nil }
      mimicShouldRecordAfterPlayback = false
      mimicPhase = .ready
    }
  }

  func seek(to time: TimeInterval, autoplay: Bool = false) {
    guard let take = selectedTake, !isRecording, !isAnalyzing else { return }
    mimicPlaybackEnd = nil
    let clamped = max(0, min(time, take.result.metrics.duration))
    playbackTime = clamped
    if isPlaying {
      recorder.seek(to: clamped)
    } else if autoplay {
      recorder.playbackVolume = 1
      do {
        try recorder.play(url: take.audioURL, from: clamped)
        isPlaying = true
        startPlaybackTimer()
      } catch {
        presentError(
          title: "Playback failed",
          message: "This recording’s audio file is missing or unreadable.")
      }
    }
  }

  func exportCurrent() {
    #if os(macOS)
      guard let parent = Platform.chooseFolder(title: "Export Take", prompt: "Export") else {
        return
      }
      do {
        let folder = try writeExport(in: parent)
        toastMessage = "Export complete"
        Platform.reveal(folder)
      } catch {
        presentError(
          title: "Export failed", message: "Couldn’t write the audio and report files.")
      }
    #endif
  }

  /// Writes the selected take's audio and report into a new folder and returns it.
  func writeExport(in parent: URL) throws -> URL {
    guard let take = selectedTake else { throw CocoaError(.fileNoSuchFile) }
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss"
    let folder = parent.appendingPathComponent(
      "Ichido \(formatter.string(from: take.createdAt))", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    let extensionName = take.audioURL.pathExtension.isEmpty ? "m4a" : take.audioURL.pathExtension
    try FileManager.default.copyItem(
      at: take.audioURL, to: folder.appendingPathComponent("recording.\(extensionName)"))
    try report.write(
      to: folder.appendingPathComponent("voice-report.json"), atomically: true, encoding: .utf8)
    return folder
  }

  func revealStorage() { Platform.reveal(storageLocation) }
}
