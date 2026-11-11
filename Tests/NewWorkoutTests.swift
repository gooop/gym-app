import Foundation
@testable import GymApp
import SwiftData
import Testing

struct DraftTests {
    @Test func draftNeedsNameAndAmount() {
        var draft = Draft()
        #expect(draft.exercise == nil)
        draft.name = "Squat"; draft.reps = "5"; draft.sets = "3"
        #expect(draft.exercise?.reps == 5 && draft.exercise?.sets == 3)
        draft.timed = true
        #expect(draft.exercise?.timeSecs == 30)
    }

    @Test func setsAreCapped() {
        var draft = Draft(); draft.sets = "1000000"
        #expect(draft.setCount == 99)
    }

    @Test func spokenDropsZeroParts() {
        #expect(spoken(204) == "3 min 24 sec")
        #expect(spoken(180) == "3 min")
        #expect(spoken(24) == "24 sec")
    }

    @Test func moveBeforeAndToEnd() {
        let (first, second, third) = (Exercise(name: "A"), Exercise(name: "B"), Exercise(name: "C"))
        var items = [first, second, third]
        items.move(ids: [third.id], before: .before(first.id))
        #expect(items.map(\.name) == ["C", "A", "B"])
        items.move(ids: [third.id], before: .end)
        #expect(items.map(\.name) == ["A", "B", "C"])
    }
}

@MainActor struct SaveTests {
    let container = try! ModelContainer(for: Routine.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))

    @Test func saveRejectsExistingNameCaseSensitively() {
        let context = ModelContext(container)
        #expect(save("A", [Exercise(name: "x", reps: 1)], in: context))
        #expect(!save("A", [], in: context))
        #expect(save("a", [], in: context))
    }

    @Test func savedWorkoutReadsBackFromDisk() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) // a directory, because SQLite adds -wal and -shm files
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = ModelConfiguration(url: dir.appending(path: "t.store"))
        let open = { try ModelContext(ModelContainer(for: Routine.self, configurations: file)) }
        #expect(try save("A", [hang, Exercise(name: "x", reps: 1)], in: open()))
        let routine = try #require(try open().fetch(FetchDescriptor<Routine>()).first)
        #expect(routine.exercises.map(\.name) == ["Hangboard", "x"])
        #expect(routine.exercises[0].restSecs == 15)
    }
}
