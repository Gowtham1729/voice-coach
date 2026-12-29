import XCTest

/// Never sends anything. See docs/ios/device-ui.md.
@MainActor
final class AskAITests: XCTestCase {
  /// What GOW-14 shares for Recording 2 of the synthetic practice, character for character.
  private let question = """
    Give me a 10-second speaking drill. Use only these estimates. In under 60 words, cite one \
    supplied number with its unit, say what to try and explain what to listen for on replay when \
    I repeat it. If evidence is weak, say so. Don’t infer pronunciation, accent, fluency or health.

    3.04 s total · 2.41 s speaking · 0 internal pauses · Pitch range 5.01 semitones · \
    Ending level +3.3 dB vs. start
    """

  private let opening = "Give me a 10-second speaking drill"

  override func setUp() async throws {
    continueAfterFailure = false
    // XCTest answers system prompts by itself unless a monitor does. This one stops the test.
    addUIInterruptionMonitor(withDescription: "Never answer a prompt") { _ in
      XCTFail("BLOCKED A prompt interrupted the test. Someone has to answer it")
      return true
    }
  }

  func test1OpensSamplePractices() throws {
    let sample = SampleApp()
    try sample.launch()
    _ = try sample.practiceRow()
  }

  func test2AskAICancelsTwice() throws {
    let first = try reviewAndCancel(round: 1)
    let second = try reviewAndCancel(round: 2)
    let sample = SampleApp()
    try sample.require(first == second, "The iOS sheet preview changed between rounds")
    sample.evidence("complete: 2 rounds, same preview, nothing chosen or sent")
  }

  /// Opens a new sample library, reads the whole question, then opens and closes the iOS sheet.
  /// Returns the question as the iOS sheet shows it.
  private func reviewAndCancel(round: Int) throws -> String {
    let sample = SampleApp()
    let app = sample.app
    sample.evidence("round \(round)")
    try sample.launch()
    try sample.tap(.practice, sample.practiceRow())
    try sample.tap(.recording, sample.button(.recording))
    let details = app.navigationBars["Recording 2 details"]
    try sample.require(details.waitForExistence(timeout: 10), "Recording 2 details did not open")

    // Ichido's own sheet. Only this one proves the full text.
    // Take More from Ichido's own bar. The iOS sheet has a More too, which lists apps.
    try sample.tap(.more, details.buttons[SampleApp.Control.more.rawValue])
    try sample.tap(.share, sample.button(.share))
    try sample.require(
      app.navigationBars["Share Recording 2"].waitForExistence(timeout: 10),
      "Share Recording 2 did not open")
    try sample.tap(.reviewQuestion, sample.button(.reviewQuestion))
    let review = app.staticTexts.matching(startsWith: opening).firstMatch
    try sample.require(review.waitForExistence(timeout: 10), "The question is missing from review")
    try sample.require(review.label == question, "The reviewed question is not the expected one")
    sample.evidence("review: full text matches, \(question.count) characters")
    try sample.tap(.close, sample.button(.close))
    try sample.require(review.waitForNonExistence(timeout: 10), "The review did not close")

    // Look only for this question and Close. The rest of the iOS sheet can be personal.
    try sample.tap(.askAI, sample.button(.askAI))
    let preview = app.descendants(matching: .any).matching(startsWith: opening).firstMatch
    try sample.require(preview.waitForExistence(timeout: 15), "The iOS sheet has no question")
    let shown = preview.label
    if shown == question {
      sample.evidence("Ask AI: iOS sheet preview has the full text")
    } else {
      let start = shown.hasSuffix("…") ? String(shown.dropLast()) : shown
      try sample.require(question.hasPrefix(start), "The iOS sheet shows a different question")
      sample.evidence(
        "Ask AI: iOS sheet preview is shortened, first \(start.count) characters match")
    }
    try sample.tap(.close, sample.button(.close))
    try sample.require(preview.waitForNonExistence(timeout: 10), "The iOS sheet did not close")
    try sample.require(
      details.exists && sample.button(.askAI).isHittable, "Recording 2 details did not return")
    sample.evidence("Ask AI: cancelled, back on Recording 2 details")
    return shown
  }
}

extension XCUIElementQuery {
  @MainActor
  func matching(startsWith text: String) -> XCUIElementQuery {
    matching(NSPredicate(format: "label BEGINSWITH %@", text))
  }
}
