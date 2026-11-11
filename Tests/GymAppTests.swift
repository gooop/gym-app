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
        let r = Routine(name: "T", exercises: [hang] + (1 ... 4).map { Exercise(name: "E\($0)", reps: 10) })
        #expect(r.steps.count == 10) // 3 hangs + 3 rests + 4 rep exercises
        #expect(r.meta == "5 exercises · ~5 min") // 90s + 45s rest + 4×40s = 295s
    }
}

@MainActor struct SessionTests {
    let t0 = Date(timeIntervalSince1970: 0)

    @Test func timedStepAdvancesWhenTimerEnds() {
        let s = Session()
        s.start(Routine(name: "T", exercises: [hang])) // first step: 30s hang
        s.tick(now: .now.addingTimeInterval(31))
        #expect(s.index == 1)
        s.exit()
    }

    @Test func remainingChangesOnlyOnWholeSeconds() {
        let s = Session()
        s.start(Routine(name: "T", exercises: [hang])) // 30s hang
        s.tick(now: .now.addingTimeInterval(10.5))
        #expect(s.remaining == 20)
        s.tick(now: .now.addingTimeInterval(10.7))
        #expect(s.remaining == 20)
        s.exit()
    }

    @Test func lastStepFinishes() {
        let s = Session()
        s.start(Routine(name: "T", exercises: [Exercise(name: "A", reps: 5)]))
        s.advance()
        #expect(s.screen == .done)
    }

    @Test func draftNeedsNameAndAmount() {
        var d = Draft()
        #expect(d.exercise == nil)
        d.name = "Squat"; d.reps = "5"; d.sets = "3"
        #expect(d.exercise?.reps == 5 && d.exercise?.sets == 3)
        d.timed = true
        #expect(d.exercise?.timeSecs == 30)
    }

    @Test func spokenDropsZeroParts() {
        #expect(spoken(204) == "3 min 24 sec")
        #expect(spoken(180) == "3 min")
        #expect(spoken(24) == "24 sec")
    }

    @Test func moveBeforeAndToEnd() {
        let (a, b, c) = (Exercise(name: "A"), Exercise(name: "B"), Exercise(name: "C"))
        var items = [a, b, c]
        items.move(ids: [c.id], before: .before(a.id))
        #expect(items.map(\.name) == ["C", "A", "B"])
        items.move(ids: [c.id], before: .end)
        #expect(items.map(\.name) == ["A", "B", "C"])
    }

    @Test func setsAreCapped() {
        var d = Draft(); d.sets = "1000000"
        #expect(d.setCount == 99)
    }
}

@MainActor struct NewWorkoutTests {
    let container = try! ModelContainer(for: Routine.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))

    @Test func saveRejectsExistingNameCaseSensitively() {
        let (s, c) = (Session(), ModelContext(container))
        #expect(s.save("A", [Exercise(name: "x", reps: 1)], in: c))
        #expect(!s.save("A", [], in: c))
        #expect(s.save("a", [], in: c))
    }

    @Test func savedWorkoutReadsBackFromDisk() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) // a directory, because SQLite adds -wal and -shm files
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = ModelConfiguration(url: dir.appending(path: "t.store"))
        let open = { try ModelContext(ModelContainer(for: Routine.self, configurations: file)) }
        #expect(try Session().save("A", [hang, Exercise(name: "x", reps: 1)], in: open()))
        let r = try #require(try open().fetch(FetchDescriptor<Routine>()).first)
        #expect(r.exercises.map(\.name) == ["Hangboard", "x"])
        #expect(r.exercises[0].restSecs == 15)
    }
}
