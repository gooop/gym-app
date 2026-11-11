import Foundation
@testable import GymApp
import Testing

struct StepTests {
    @Test func clockRoundsUpAndPads() {
        #expect(clock(0) == "0:00")
        #expect(clock(0.2) == "0:01")
        #expect(clock(180) == "3:00")
        #expect(clock(-5) == "0:00")
    }

    @Test func expandInterleavesRestAndDropsTrailingRest() {
        let steps = expand([Exercise(name: "A", reps: 5, restSecs: 30, sets: 2)])
        #expect(steps.map(\.kind) == [.work, .rest, .work])
        #expect(steps.last?.set == 2)
    }

    @Test func wordsDropZeroParts() {
        #expect(words(204).contains("3") && words(204).contains("24")) // the unit words depend on the locale
        #expect(!words(180).contains("0"))
    }
}

@MainActor struct SessionTests {
    @Test func timedStepAdvancesWhenTimerEnds() {
        let session = Session(Routine(name: "T", exercises: [hang])) // first step: 30s hang
        session.tick(now: .now.addingTimeInterval(31))
        #expect(session.index == 1)
        session.stop()
    }

    @Test func remainingChangesOnlyOnWholeSeconds() {
        let session = Session(Routine(name: "T", exercises: [hang])) // 30s hang
        session.tick(now: .now.addingTimeInterval(10.5))
        #expect(session.remaining == 20)
        session.tick(now: .now.addingTimeInterval(10.7))
        #expect(session.remaining == 20)
        session.stop()
    }

    @Test func lastStepFinishes() {
        let session = Session(Routine(name: "T", exercises: [Exercise(name: "A", reps: 5)]))
        session.advance()
        #expect(session.isDone)
    }
}
