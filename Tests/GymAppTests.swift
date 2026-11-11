import Foundation
@testable import GymApp
import SwiftData
import Testing

let hang = Exercise(name: "Hangboard", timeSecs: 30, restSecs: 15, sets: 3)

struct ModelTests {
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

    @Test func metaCountsExercisesAndMinutes() {
        let routine = Routine(name: "T", exercises: [hang] + (1 ... 4).map { Exercise(name: "E\($0)", reps: 10) })
        #expect(expand(routine.exercises).count == 10) // 3 hangs + 3 rests + 4 rep exercises
        #expect(routine.meta == "5 exercises · ~5 min") // 90s + 45s rest + 4×40s = 295s
        let restLast = Routine(name: "T", exercises: [Exercise(name: "A", timeSecs: 30, restSecs: 60)])
        #expect(restLast.estMinutes == 1) // 30s: the rest after the last set does not count
    }

    @Test func draftNeedsNameAndAmount() {
        var draft = Draft()
        #expect(draft.exercise == nil)
        draft.name = "Squat"; draft.reps = "5"; draft.sets = "3"
        #expect(draft.exercise?.reps == 5 && draft.exercise?.sets == 3)
        draft.timed = true
        #expect(draft.exercise?.timeSecs == 30)
    }

    @Test func spokenDropsZeroParts() {
        #expect(spoken(204) == "3 min 24 sec")
        #expect(spoken(180) == "3 min")
        #expect(spoken(24) == "24 sec")
    }

    @Test func wordsDropZeroParts() {
        #expect(words(204).contains("3") && words(204).contains("24")) // the unit words depend on the locale
        #expect(!words(180).contains("0"))
    }

    @Test func moveBeforeAndToEnd() {
        let (first, second, third) = (Exercise(name: "A"), Exercise(name: "B"), Exercise(name: "C"))
        var items = [first, second, third]
        items.move(ids: [third.id], before: .before(first.id))
        #expect(items.map(\.name) == ["C", "A", "B"])
        items.move(ids: [third.id], before: .end)
        #expect(items.map(\.name) == ["A", "B", "C"])
    }

    @Test func setsAreCapped() {
        var draft = Draft(); draft.sets = "1000000"
        #expect(draft.setCount == 99)
    }
}

@MainActor struct SessionTests {
    @Test func timedStepAdvancesWhenTimerEnds() {
        let session = Session()
        session.start(Routine(name: "T", exercises: [hang])) // first step: 30s hang
        session.tick(now: .now.addingTimeInterval(31))
        #expect(session.index == 1)
        session.exit()
    }

    @Test func remainingChangesOnlyOnWholeSeconds() {
        let session = Session()
        session.start(Routine(name: "T", exercises: [hang])) // 30s hang
        session.tick(now: .now.addingTimeInterval(10.5))
        #expect(session.remaining == 20)
        session.tick(now: .now.addingTimeInterval(10.7))
        #expect(session.remaining == 20)
        session.exit()
    }

    @Test func lastStepFinishes() {
        let session = Session()
        session.start(Routine(name: "T", exercises: [Exercise(name: "A", reps: 5)]))
        session.advance()
        #expect(session.screen == .done)
    }
}

@MainActor struct NewWorkoutTests {
    let container = try! ModelContainer(for: Routine.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))

    @Test func saveRejectsExistingNameCaseSensitively() {
        let (session, context) = (Session(), ModelContext(container))
        #expect(session.save("A", [Exercise(name: "x", reps: 1)], in: context))
        #expect(!session.save("A", [], in: context))
        #expect(session.save("a", [], in: context))
    }

    @Test func savedWorkoutReadsBackFromDisk() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) // a directory, because SQLite adds -wal and -shm files
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = ModelConfiguration(url: dir.appending(path: "t.store"))
        let open = { try ModelContext(ModelContainer(for: Routine.self, configurations: file)) }
        #expect(try Session().save("A", [hang, Exercise(name: "x", reps: 1)], in: open()))
        let routine = try #require(try open().fetch(FetchDescriptor<Routine>()).first)
        #expect(routine.exercises.map(\.name) == ["Hangboard", "x"])
        #expect(routine.exercises[0].restSecs == 15)
    }
}
