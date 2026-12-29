import XCTest

/// Drives the installed Ichido, always in the made-up Sample practices library.
///
/// Every tap goes through `tap(_:_:)`, and `Control` lists everything that may be tapped. Nothing
/// on it records, plays, copies, shares or picks an app. Add a control only if the same holds.
@MainActor
struct SampleApp {
  enum Control: String {
    case practice = "Moving the review"
    case recording = "Recording 2 details"
    case more = "More"
    case share = "Share…"
    case reviewQuestion = "Review question"
    case askAI = "Ask AI"
    case close = "Close"
  }

  let app = XCUIApplication(bundleIdentifier: "com.gowtham1729.ichido")
  private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

  func launch() throws {
    // `launch()` ends a running copy first. scripts/device-ui.sh checks that nobody is using it.
    app.launchArguments = ["-ichido-scenario", "sample-practices"]
    app.launch()
    try require(
      app.wait(for: .runningForeground, timeout: 20), "Ichido did not reach the foreground")
    try requireSampleLibrary()
    evidence("launch: Sample practices banner present")
  }

  func tap(_ control: Control, _ element: XCUIElement) throws {
    try require(element.waitForExistence(timeout: 10), "“\(control.rawValue)” is missing")
    try requireSampleLibrary()
    try require(element.isHittable, "“\(control.rawValue)” can’t be tapped")
    element.tap()
    evidence("tapped: \(control.rawValue)")
  }

  func button(_ control: Control) -> XCUIElement {
    app.buttons[control.rawValue].firstMatch
  }

  /// The one library row with this exact title and details. A second match stops the test.
  func practiceRow() throws -> XCUIElement {
    let rows = app.buttons.matching(
      NSPredicate(
        format: "label == %@", "\(Control.practice.rawValue), 2 recordings · With reference"))
    try require(
      rows.firstMatch.waitForExistence(timeout: 10), "The synthetic practice is missing")
    try require(rows.count == 1, "\(rows.count) rows match the synthetic practice")
    evidence("library: one button matches the synthetic practice and its details")
    return rows.element
  }

  /// Stops before a tap could reach the real library, another app or a system prompt.
  func requireSampleLibrary() throws {
    try require(springboard.alerts.count == 0, "A system prompt is open. Someone has to answer it")
    try require(app.state == .runningForeground, "Ichido is not in the foreground")
    try require(
      app.buttons["Scenario: Sample practices · Switch"].waitForExistence(timeout: 10),
      "The Sample practices banner is missing")
  }

  func require(_ condition: Bool, _ problem: String) throws {
    if !condition { throw Blocked(problem: problem) }
  }

  /// The script keeps only these lines, so never pass text read from a share sheet.
  func evidence(_ line: String) { print("EVIDENCE \(line)") }
}

struct Blocked: Error, CustomStringConvertible {
  let problem: String
  var description: String { "BLOCKED \(problem)" }
}
