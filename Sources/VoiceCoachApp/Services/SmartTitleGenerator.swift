import Foundation
import FoundationModels
import VoiceCoachCore

/// On-device Apple Foundation Models title suggestions. Soft-fails to `nil`.
enum SmartTitleGenerator {
  private static let instructions = """
    You name short voice-practice recordings for a local coaching studio.
    Return a concise, specific title (about 3 to 6 words) that reflects what was said.
    Neutral and descriptive. No medical or diagnostic language. No quotes. No trailing punctuation.
    """

  enum Status: Equatable {
    case available
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case unavailable

    var settingsLabel: String {
      switch self {
      case .available: "Ready"
      case .deviceNotEligible: "Not supported on this Mac"
      case .appleIntelligenceNotEnabled: "Turn on Apple Intelligence in System Settings"
      case .modelNotReady: "Apple Intelligence is still downloading"
      case .unavailable: "Unavailable"
      }
    }

    var settingsFooter: String {
      switch self {
      case .available:
        "On-device titles. Nothing is uploaded."
      case .deviceNotEligible:
        "Smart titles need an Apple Intelligence–compatible Mac."
      case .appleIntelligenceNotEnabled:
        "Enable Apple Intelligence in System Settings, then return here."
      case .modelNotReady:
        "Keep this Mac online until Apple Intelligence finishes downloading."
      case .unavailable:
        "Smart titles aren’t available. Date or filename titles are used instead."
      }
    }
  }

  static var status: Status {
    switch SystemLanguageModel.default.availability {
    case .available: .available
    case .unavailable(.deviceNotEligible): .deviceNotEligible
    case .unavailable(.appleIntelligenceNotEnabled): .appleIntelligenceNotEnabled
    case .unavailable(.modelNotReady): .modelNotReady
    case .unavailable: .unavailable
    }
  }

  /// A newly enabled model can still be preparing. Never hold up saving or wait indefinitely.
  @MainActor
  static func waitForModel(
    status: () -> Status,
    pause: () async throws -> Void = { try await Task.sleep(for: .seconds(2)) },
    now: () -> ContinuousClock.Instant = { .now },
    eligible: () -> Bool
  ) async -> Bool {
    let deadline = now().advanced(by: .seconds(60))
    for attempt in 0...30 {
      guard !Task.isCancelled, now() < deadline, eligible() else { return false }
      switch status() {
      case .available: return true
      case .modelNotReady where attempt < 30:
        do { try await pause() } catch { return false }
      default: return false
      }
    }
    return false
  }

  static func suggestTitle(from transcript: String) async -> String? {
    guard AutoTitlePreference.isEnabled, !Task.isCancelled,
      SmartTitleRules.transcriptPassesGates(transcript), status == .available
    else { return nil }

    let clipped = SmartTitleRules.clipTranscript(transcript)
    if let title = await generateGuidedTitle(clipped: clipped) {
      return title
    }
    guard !Task.isCancelled, AutoTitlePreference.isEnabled else { return nil }
    return await generatePlainTitle(clipped: clipped)
  }

  static func prewarmIfAvailable() {
    guard AutoTitlePreference.isEnabled, status == .available else { return }
    LanguageModelSession(instructions: instructions).prewarm()
  }

  private static func generateGuidedTitle(clipped: String) async -> String? {
    do {
      let session = LanguageModelSession(instructions: instructions)
      let response = try await session.respond(
        to: "Name this practice take from the transcript:\n\(clipped)",
        generating: PracticeTitle.self
      )
      return SmartTitleRules.sanitize(response.content.title)
    } catch {
      return nil
    }
  }

  private static func generatePlainTitle(clipped: String) async -> String? {
    do {
      let session = LanguageModelSession(instructions: instructions)
      let response = try await session.respond(
        to: "Name this practice take in 3 to 6 words. Reply with the title only.\n\(clipped)"
      )
      return SmartTitleRules.sanitize(response.content)
    } catch {
      return nil
    }
  }
}

@Generable
struct PracticeTitle {
  @Guide(description: "Short practice title, about 3 to 6 words, no quotes")
  var title: String
}
