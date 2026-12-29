import Testing
import VoiceCoachCore

@Suite("Smart title rules")
struct SmartTitleRulesTests {
  @Test("Transcript gates reject underspecified input")
  func transcriptGates() {
    #expect(SmartTitleRules.transcriptPassesGates("Too short") == false)
    #expect(!SmartTitleRules.transcriptPassesGates("..... ..... ..... ..... ....."))
    #expect(
      SmartTitleRules.transcriptPassesGates(
        "A clear project update with enough useful spoken context"))
  }

  @Test("Short meaningful speech and unspaced sentences can be named")
  func shortSpeech() {
    #expect(SmartTitleRules.transcriptPassesGates("Plan the garden"))
    #expect(SmartTitleRules.transcriptPassesGates("明日は庭でトマトを育てます。"))
    #expect(SmartTitleRules.transcriptPassesGates("明天我们去花园种番茄。"))
    #expect(!SmartTitleRules.transcriptPassesGates("Good morning."))
    #expect(!SmartTitleRules.transcriptPassesGates("Testing testing testing."))
    #expect(!SmartTitleRules.transcriptPassesGates("ああああああああああああ"))
    #expect(!SmartTitleRules.transcriptPassesGates("12345 67890 12345"))
  }

  @Test("Sanitization accepts concise titles and rejects unsafe coaching claims")
  func sanitization() {
    #expect(SmartTitleRules.sanitize("  “Quarterly Launch Update”  ") == "Quarterly Launch Update")
    #expect(SmartTitleRules.sanitize("Medical throat diagnosis") == nil)
    #expect(SmartTitleRules.sanitize("Review\nMore details") == nil)
    #expect(SmartTitleRules.sanitize("—") == nil)
    #expect(SmartTitleRules.sanitize(String(repeating: "x", count: 57)) == nil)
  }
}
