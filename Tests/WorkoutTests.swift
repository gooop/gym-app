import Foundation
@testable import GymApp
import SwiftUI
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

    @Test func expandKeepsRestBetweenExercisesAndCopiesTheAmounts() {
        let steps = expand([hang, Exercise(name: "A", reps: 5)])
        #expect(steps.map(\.kind) == [.work, .rest, .work, .rest, .work, .rest, .work])
        #expect(steps[0] == Step(kind: .work, name: "Hangboard", secs: 30, reps: 0, set: 1, sets: 3))
        #expect(steps[1] == Step(kind: .rest, name: "Rest", secs: 15, reps: 0, set: 1, sets: 3))
        #expect(steps[6] == Step(kind: .work, name: "A", secs: 0, reps: 5, set: 1, sets: 1))
    }

    @Test func expandWithoutRestHasOnlyWork() {
        #expect(expand([Exercise(name: "A", reps: 5, sets: 3)]).map(\.set) == [1, 2, 3])
        #expect(expand([]).isEmpty)
    }

    @Test func exerciseWithNoSetsHasNoSteps() {
        #expect(expand([Exercise(name: "A", reps: 5, sets: 0), Exercise(name: "B", reps: 5)]).map(\.name) == ["B"])
    }

    @Test func setLabelNamesTheSetOnlyWhenThereAreSeveral() {
        let steps = expand([hang, Exercise(name: "A", reps: 5)])
        #expect(steps[2].setLabel == "Set 2 of 3")
        #expect(steps[6].setLabel == "Single set")
    }

    @Test func safeSubscriptIsNilOutOfRange() {
        #expect([1, 2][safe: 1] == 2)
        #expect([1, 2][safe: 2] == nil)
        #expect([1, 2][safe: -1] == nil)
    }

    @Test func restIsGreenAndWorkIsOrange() {
        let steps = expand([hang])
        #expect(tone(for: steps[0]) == .orange)
        #expect(tone(for: steps[1]) == .green)
    }

    @MainActor @Test func chipOnARestShowsWhatIsNext() {
        func chip(_ step: Step, _ next: Step?) -> String {
            StageCard(step: step, next: next, remaining: 0, tint: .orange) {}.chip
        }
        let hangs = expand([hang])
        #expect(chip(hangs[0], hangs[1]) == "Set 1 of 3")
        #expect(chip(hangs[1], hangs[2]) == "Next · Hangboard · set 2 of 3")
        let pair = expand([Exercise(name: "A", reps: 5, restSecs: 10), Exercise(name: "B", reps: 5)])
        #expect(chip(pair[1], pair[2]) == "Next · B")
        #expect(chip(pair[1], nil) == "Single set")
    }
}

struct DoneTests {
    @Test func quotesFileHasQuotesAndNoEmptyLine() {
        #expect(quotes.contains("Go you!") && !quotes.contains(""))
    }

    @Test func confettiPieceGoesUpFromTheBurstThenFallsAway() {
        let piece = Piece(angle: -.pi / 2, speed: 900, fall: 300, spin: 0) // straight up
        #expect(piece.offset(at: 0) == .zero)
        #expect(piece.offset(at: 0.3).height < -100)
        #expect(piece.offset(at: confettiSeconds).height > 900) // more than the height of the screen
    }
}

struct ActivityTests {
    @Test func timedStepCountsDownAndRepStepDoesNot() {
        let now = Date(timeIntervalSince1970: 0)
        let timed = WorkoutActivity.ContentState(Step(kind: .rest, name: "Rest", secs: 30, reps: 0, set: 1, sets: 2), now: now)
        #expect(timed.timer == now ... now.addingTimeInterval(30))
        #expect(timed.isRest)
        #expect(timed.setLabel == "Set 1 of 2")
        let counted = WorkoutActivity.ContentState(Step(kind: .work, name: "Squat", secs: 0, reps: 5, set: 1, sets: 1), now: now)
        #expect(counted.timer == nil)
        #expect(counted.reps == 5)
        #expect(counted.setLabel == nil)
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

    @Test func screenStaysOnOnlyWhileStepsRun() {
        let session = Session(Routine(name: "T", exercises: [Exercise(name: "A", reps: 5)]))
        #expect(UIApplication.shared.isIdleTimerDisabled)
        session.advance() // the last step: the workout is done
        #expect(!UIApplication.shared.isIdleTimerDisabled)
    }

    @Test func lastStepFinishes() {
        let session = Session(Routine(name: "T", exercises: [Exercise(name: "A", reps: 5)]))
        session.advance()
        #expect(session.isDone)
    }

    @Test func startsOnTheFirstStepWithItsFullTime() {
        let session = Session(Routine(name: "T", exercises: [hang]))
        #expect(session.name == "T" && session.index == 0 && session.remaining == 30)
        #expect(session.current?.name == "Hangboard" && !session.isLast && !session.isDone)
        session.stop()
    }

    @Test func nextStepStartsWhenThePreviousOneEnds() {
        let session = Session(Routine(name: "T", exercises: [hang]))
        let start = Date.now
        session.tick(now: start.addingTimeInterval(31)) // the 15s rest starts at second 31, not 30
        #expect(session.current?.kind == .rest && session.remaining == 15)
        session.tick(now: start.addingTimeInterval(45))
        #expect(session.index == 1 && session.remaining == 1)
        session.tick(now: start.addingTimeInterval(46.5))
        #expect(session.index == 2)
        session.stop()
    }

    @Test func repsStepWaitsForAdvance() {
        let session = Session(Routine(name: "T", exercises: [Exercise(name: "A", reps: 5, sets: 2)]))
        session.tick(now: .distantFuture)
        #expect(session.index == 0 && session.remaining == 0)
        session.advance()
        #expect(session.index == 1 && session.isLast && !session.isDone)
        session.stop()
    }

    @Test func timerEndOfTheLastStepFinishes() {
        let session = Session(Routine(name: "T", exercises: [Exercise(name: "A", timeSecs: 10)]))
        session.tick(now: .distantFuture)
        #expect(session.isDone)
    }

    @Test func sessionWithNoStepsIsDoneAtOnce() {
        let session = Session(Routine(name: "T", exercises: []))
        #expect(session.isDone && session.current == nil)
        session.tick(now: .distantFuture); session.advance()
        #expect(session.isDone && session.index == 0)
    }

    @Test func stoppedSessionIgnoresTicks() {
        let session = Session(Routine(name: "T", exercises: [hang]))
        session.stop()
        session.tick(now: .distantFuture)
        #expect(session.index == 0 && !session.isDone)
    }
}
