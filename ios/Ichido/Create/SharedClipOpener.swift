import SwiftUI
import UIKit
import VoiceCoachCore

extension View {
  /// Opens a file from the share sheet in Choose a phrase. Without an inbox, nothing is taken.
  func opensSharedClips(from inbox: SharedInbox?, model: AppModel, app: AppState) -> some View {
    modifier(SharedClipOpening(inbox: inbox, model: model, app: app))
  }
}

private struct SharedClipOpening: ViewModifier {
  let inbox: SharedInbox?
  let model: AppModel
  let app: AppState
  @Environment(\.scenePhase) private var scenePhase
  @State private var opener = SharedClipOpener()

  private struct Moment: Equatable {
    let isActive: Bool
    let isInLibrary: Bool
    let library: ObjectIdentifier
  }

  func body(content: Content) -> some View {
    let moment = Moment(
      isActive: scenePhase == .active, isInLibrary: app.path.isEmpty,
      library: ObjectIdentifier(model))
    content
      .onChange(of: moment.isActive, initial: true) { if moment.isActive { opener.appCameBack() } }
      .task(id: moment) {
        model.sharedInbox = inbox
        guard moment.isActive else { return }
        await opener.openWaiting(model: model, app: app)
      }
  }
}

/// Decides when a shared file may take the screen. Someone who comes to Ichido after sharing wants
/// to use the file, so it opens at once, unless that would interrupt something. Then it waits until
/// they are back in Library.
@MainActor
final class SharedClipOpener {
  /// Files that had their turn since the app came back. One that is still here couldn't be read
  /// for now, and asking again right away wouldn't help.
  private var tried: Set<UUID> = []
  private var justCameBack = false
  private let isCovered: @MainActor () -> Bool

  init(isCovered: @escaping @MainActor () -> Bool = SharedClipOpener.somethingIsPresented) {
    self.isCovered = isCovered
  }

  func appCameBack() {
    tried = []
    justCameBack = true
  }

  /// Returns once no file waits. Until then it looks again every second, because recording, saving
  /// and a sheet all end in their own way.
  func openWaiting(model: AppModel, app: AppState) async {
    while !Task.isCancelled, openNext(model: model, app: app) {
      try? await Task.sleep(for: .seconds(1))
    }
  }

  /// True while a file still waits for its turn.
  func openNext(model: AppModel, app: AppState) -> Bool {
    // An unreadable library may already have the practice, so nothing is taken or cleared.
    guard let inbox = model.sharedInbox, !model.libraryLoadFailed else { return false }
    let fromAnyScreen = justCameBack
    justCameBack = false
    // Not while the app is busy, which may be with reading one of these files.
    if model.canRecordTake { inbox.removeOld() }
    guard let file = waiting(in: inbox).first else { return false }
    guard isFree(model: model, app: app, fromAnyScreen: fromAnyScreen) else { return true }
    tried.insert(file.id)
    open(file, from: inbox, in: model)
    return !waiting(in: inbox).isEmpty
  }

  private func open(_ file: SharedInbox.File, from inbox: SharedInbox, in model: AppModel) {
    // The app was ended after it had read this file, but before the file was removed.
    if let clip = model.workingClips.first(where: { $0.id == file.id }) {
      inbox.remove(file.id)
      return model.resumeClip(clip)
    }
    if model.clipStore.read(file.id)?.isFinished == true { return inbox.remove(file.id) }
    model.startMimic()
    model.prepareMimicReference(from: file.url, clipID: file.id)
  }

  private func waiting(in inbox: SharedInbox) -> [SharedInbox.File] {
    inbox.files().filter { !tried.contains($0.id) }
  }

  private func isFree(model: AppModel, app: AppState, fromAnyScreen: Bool) -> Bool {
    let isOnScreen = fromAnyScreen ? app.path.allSatisfy(\.onlyShowsWhatIsSaved) : app.path.isEmpty
    return isOnScreen && model.canRecordTake && model.mimicPhase == .ready && model.openClip == nil
      && model.mimicDraft == nil && !app.recorder.isBusy && app.recorder.failedDraftID == nil
      && !app.player.isPlaying && !isCovered()
  }

  /// A picker, a sheet, a question or an error.
  private static func somethingIsPresented() -> Bool {
    UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows).contains { $0.rootViewController?.presentedViewController != nil }
  }
}

extension Route {
  /// Leaving it loses nothing. Every other screen has something that was started there.
  fileprivate var onlyShowsWhatIsSaved: Bool {
    switch self {
    case .practice, .details, .measurements, .compare, .playback, .referenceTranscript: true
    default: false
    }
  }
}
