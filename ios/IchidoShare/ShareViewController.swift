import SwiftUI
import UIKit

/// What the share sheet opens for “Ichido”.
@objc(ShareViewController)
final class ShareViewController: UIViewController {
  private var session: ShareSession?

  override func viewDidLoad() {
    super.viewDidLoad()
    let session = ShareSession(
      items: extensionContext?.inputItems as? [NSExtensionItem] ?? [], inbox: .live)
    self.session = session
    show(ShareView(session: session) { [weak self] in self?.close() })
    session.start()
  }

  /// Swiping the sheet away is a cancel too.
  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    session?.cancel()
  }

  private func close() {
    if session?.phase == .saved {
      extensionContext?.completeRequest(returningItems: nil)
    } else {
      session?.cancel()
      extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
    }
  }

  private func show(_ content: some View) {
    let host = UIHostingController(rootView: content)
    addChild(host)
    host.view.frame = view.bounds
    host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(host.view)
    host.didMove(toParent: self)
  }
}
