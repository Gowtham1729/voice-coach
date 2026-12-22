import Foundation

/// Copy and button rules the take screen, Home, and Words pane read.
/// Kept here so the contract can be tested without rendering SwiftUI.
public enum TakeScreenCopy {
  public static let homeSubtitle = "Record a phrase, or practice with a reference."
  public static let missingTranscriptLine = "No transcript for this take."
  public static let retranscribe = "Re-transcribe"
  public static let record = "Record take"
  public static let export = "Export…"
  public static let tryAgain = "Try again"
  /// Existing analysis status. Not a new sentence.
  public static let analyzing = "Analyzing…"

  /// A zero count is never shown, including while transcription is still running.
  public static func wordCountLabel(wordCount: Int, transcriptionRunning: Bool) -> String? {
    if transcriptionRunning, wordCount <= 0 { return nil }
    guard wordCount > 0 else { return nil }
    return "\(wordCount) words"
  }
}

public struct TakeActionChrome: Equatable {
  public var filledTitles: [String]
  public var exportSitsWithDelete: Bool

  public func isFilled(_ title: String) -> Bool {
    filledTitles.contains(title)
  }

  /// Saved plain take: Record is the only filled control. Export is not.
  public static func plainTake() -> TakeActionChrome {
    TakeActionChrome(filledTitles: [TakeScreenCopy.record], exportSitsWithDelete: true)
  }

  /// Compare while the reference and the take are both showing.
  public static func compare(bothTargetsShowing: Bool) -> TakeActionChrome {
    TakeActionChrome(
      filledTitles: bothTargetsShowing ? [TakeScreenCopy.tryAgain] : [],
      exportSitsWithDelete: true
    )
  }
}

public struct WordsPaneChrome: Equatable {
  public var lines: [String]
  public var actions: [String]
  public var showsComposer: Bool
  public var showsAskField: Bool
  public var showsExploreWords: Bool
  public var showsZero: Bool
  public var keepsConversation: Bool

  public static func make(hasTranscript: Bool, transcriptionRunning: Bool) -> WordsPaneChrome {
    if transcriptionRunning {
      return WordsPaneChrome(
        lines: [TakeScreenCopy.analyzing],
        actions: [],
        showsComposer: false,
        showsAskField: false,
        showsExploreWords: false,
        showsZero: false,
        keepsConversation: hasTranscript
      )
    }
    if !hasTranscript {
      // Transcript already owns Re-transcribe. Words is the line only.
      return WordsPaneChrome(
        lines: [TakeScreenCopy.missingTranscriptLine],
        actions: [],
        showsComposer: false,
        showsAskField: false,
        showsExploreWords: false,
        showsZero: false,
        keepsConversation: false
      )
    }
    return WordsPaneChrome(
      lines: [],
      actions: [],
      showsComposer: true,
      showsAskField: true,
      showsExploreWords: true,
      showsZero: false,
      keepsConversation: true
    )
  }
}
