import SwiftUI
import VoiceCoachCore

#if os(macOS)
  import AppKit
#else
  import UIKit
#endif

/// The few things the Mac and the iPhone do differently outside of layout.
@MainActor
enum Platform {
  static func copy(_ text: String) {
    #if os(macOS)
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(text, forType: .string)
    #else
      UIPasteboard.general.string = text
    #endif
  }

  static func copy(_ image: CGImage) {
    #if os(macOS)
      let bitmap = NSBitmapImageRep(cgImage: image)
      NSPasteboard.general.clearContents()
      NSPasteboard.general.writeObjects([NSImage(cgImage: image, size: bitmap.size)])
      if let data = bitmap.representation(using: .png, properties: [:]) {
        NSPasteboard.general.setData(data, forType: .png)
      }
    #else
      UIPasteboard.general.image = UIImage(cgImage: image)
    #endif
  }

  /// Shows a file in Finder. The iPhone has no equivalent, so its screens don't offer this.
  static func reveal(_ url: URL) {
    #if os(macOS)
      NSWorkspace.shared.activateFileViewerSelecting([url])
    #endif
  }

  #if os(macOS)
    static func chooseMedia(title: String, message: String, prompt: String) -> URL? {
      let panel = NSOpenPanel()
      panel.title = title
      panel.message = message
      panel.prompt = prompt
      panel.allowedContentTypes = AudioImportService.allowedContentTypes
      panel.allowsMultipleSelection = false
      return panel.runModal() == .OK ? panel.url : nil
    }

    static func chooseFolder(title: String, prompt: String) -> URL? {
      let panel = NSOpenPanel()
      panel.title = title
      panel.prompt = prompt
      panel.canChooseFiles = false
      panel.canChooseDirectories = true
      panel.canCreateDirectories = true
      panel.allowsMultipleSelection = false
      return panel.runModal() == .OK ? panel.url : nil
    }
  #endif
}
