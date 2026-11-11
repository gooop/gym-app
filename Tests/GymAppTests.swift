import Foundation
import Testing
@testable import GymApp

struct ModelTests {
    @Test func clockRoundsUpAndPads() {
        #expect(clock(0) == "0:00")
        #expect(clock(0.2) == "0:01")
        #expect(clock(180) == "3:00")
        #expect(clock(-5) == "0:00")
    }

    @Test func expandInterleavesRestAndDropsTrailingRest() {
        let steps = expand(Routine(id: "t", name: "T", groups: [Group(name: "A", reps: 5, restSecs: 30, sets: 2)]))
        #expect(steps.map(\.kind) == [.work, .rest, .work])
        #expect(steps.last?.set == 2)
    }

    @Test func climbingWarmupMatchesMockup() {
        let r = Routine.all[0]
        #expect(r.steps.count == 10) // 3 hangs + 3 rests + 4 rep exercises
        #expect(r.meta == "5 exercises · ~5 min") // 90s + 45s rest + 4×40s = 295s
    }

    @Test(arguments: Routine.all)
    func everyRoutineEndsOnWork(r: Routine) {
        #expect(r.steps.last?.kind == .work)
    }
}

@MainActor struct SessionTests {
    let t0 = Date(timeIntervalSince1970: 0)

    @Test func timedStepAdvancesWhenTimerEnds() {
        let s = Session()
        s.start(Routine.all[0]) // first step: 30s hang
        s.tick(now: .now.addingTimeInterval(31))
        #expect(s.index == 1)
        s.exit()
    }

    @Test func remainingChangesOnlyOnWholeSeconds() {
        let s = Session()
        s.start(Routine.all[0]) // 30s hang
        s.tick(now: .now.addingTimeInterval(10.5))
        #expect(s.remaining == 20)
        s.tick(now: .now.addingTimeInterval(10.7))
        #expect(s.remaining == 20)
        s.exit()
    }

    @Test func lastStepFinishes() {
        let s = Session()
        s.start(Routine(id: "t", name: "T", groups: [Group(name: "A", reps: 5)]))
        s.advance()
        #expect(s.screen == .done)
    }

    @Test func holdExitsAfterHoldSeconds() {
        let s = Session()
        s.start(Routine.all[1])
        s.holdStart(now: t0)
        s.tick(now: t0.addingTimeInterval(holdSeconds - 0.1))
        #expect(s.screen == .workout)
        s.tick(now: t0.addingTimeInterval(holdSeconds))
        #expect(s.screen == .list)
    }
}
