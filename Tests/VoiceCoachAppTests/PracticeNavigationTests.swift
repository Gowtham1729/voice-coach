import Foundation
import Testing
import VoiceCoachSession


#if os(iOS)
  @testable import Ichido
#else
  @testable import VoiceCoachApp
#endif

@Suite("Practice list navigation", .serialized)
@MainActor
struct PracticeNavigationTests {
  @Test("Cancelling New practice returns to where the sheet opened")
  func cancelReturnsToPreviousList() throws {
    let fixture = try QuickPracticeFixture()
    defer { fixture.cleanUp() }
    fixture.model.showList(.withReference)
    #expect(fixture.model.destination == .mimics)

    fixture.model.destination = .mimicStart
    fixture.model.returnFromCreateSheet()

    #expect(fixture.model.destination == .mimics)
    #expect(fixture.model.listFilter == .withReference)
  }

  @Test("A practice that no longer exists falls back to the start panel")
  func cancelFallsBackWhenPracticeIsGone() throws {
    let fixture = try QuickPracticeFixture()
    defer { fixture.cleanUp() }
    fixture.model.destination = .practice(UUID())
    fixture.model.destination = .mimicStart
    fixture.model.returnFromCreateSheet()

    #expect(fixture.model.destination == .home)
  }
}
