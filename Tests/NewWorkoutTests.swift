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

    @Test func draftRejectsBlankNameAndBadReps() {
        var draft = Draft(); draft.name = "  "; draft.reps = "5"
        #expect(draft.exercise == nil)
        draft.name = " Squat "
        #expect(draft.exercise?.name == "Squat")
        #expect(draft.exercise?.sets == 1) // no sets typed
        for bad in ["", "0", "-3", "abc"] {
            draft.reps = bad
            #expect(draft.exercise == nil)
        }
    }

    @Test func timedDraftIgnoresReps() {
        var draft = Draft(); draft.name = "Plank"; draft.timed = true; draft.secs = 90; draft.reps = "abc"
        #expect(draft.exercise?.timeSecs == 90 && draft.exercise?.reps == 0)
    }

    @Test func draftFromAnExerciseFillsTheForm() {
        let reps = Draft(Exercise(name: "Squat", reps: 5))
        #expect(reps.name == "Squat" && !reps.timed && reps.reps == "5" && reps.sets == "" && reps.secs == 30)
        let timed = Draft(hang)
        #expect(timed.timed && timed.secs == 30 && timed.reps == "" && timed.sets == "3")
        #expect(timed.exercise?.timeSecs == 30 && timed.exercise?.sets == 3)
    }

    @MainActor @Test func rowDetailListsAmountSetsAndRest() {
        #expect(ExerciseRow(exercise: hang, delete: {}) {}.detail == "30 sec · 3 sets · rest 15 sec")
        #expect(ExerciseRow(exercise: Exercise(name: "A", reps: 10), delete: {}) {}.detail == "10 reps · 1 set")
    }

    @Test func moveKeepsTheGivenOrderAndAppendsWhenTheTargetIsGone() {
        let all = ["A", "B", "C", "D"].map { Exercise(name: $0) }
        var items = all
        items.move(ids: [all[3].id, all[1].id], before: .before(all[0].id))
        #expect(items.map(\.name) == ["D", "B", "A", "C"])
        items.move(ids: [all[0].id], before: .before(UUID()))
        #expect(items.map(\.name) == ["D", "B", "C", "A"])
    }

    @Test func editKeepsATimeShorterThanTheDefault() {
        #expect(Draft(Exercise(name: "A", timeSecs: 10)).secs == 10)
    }

    @Test func timedDraftNeedsATime() {
        var draft = Draft(); draft.name = "Plank"; draft.timed = true; draft.secs = 0
        #expect(draft.exercise == nil)
    }
}

struct FormTests {
    @Test func addWithoutSetsDoesNotAskAboutRest() {
        var form = Form(); form.draft.name = "Squat"; form.draft.reps = "5"
        form.commit()
        #expect(form.items.map(\.name) == ["Squat"] && form.pending == nil && form.draft == Draft())
    }

    @Test func addWithSetsAsksAboutRestFirst() {
        var form = Form(); form.draft.name = "Squat"; form.draft.reps = "5"; form.draft.sets = "3"
        form.commit()
        #expect(form.items.isEmpty && form.pending?.sets == 3)
        form.finish(rest: 45)
        #expect(form.items.map(\.restSecs) == [45] && form.pending == nil && form.draft == Draft())
    }

    @Test func noRestStoresTheExerciseWithoutRest() {
        var form = Form(); form.draft.name = "Squat"; form.draft.reps = "5"; form.draft.sets = "3"
        form.commit(); form.finish(rest: 0)
        #expect(form.items.map(\.restSecs) == [0])
    }

    @Test func editReplacesTheExerciseInItsPosition() {
        var form = Form(items: [Exercise(name: "A", reps: 1), hang, Exercise(name: "C", reps: 1)])
        form.edit(hang)
        #expect(form.editing == 1 && form.draft.name == "Hangboard" && form.rest == 15)
        form.draft.name = "Hang"
        form.commit(); form.finish(rest: form.rest)
        #expect(form.items.map(\.name) == ["A", "Hang", "C"] && form.items[1].restSecs == 15 && form.editing == nil)
    }

    @Test func editOfOneSetWithARestKeepsTheRest() {
        let single = Exercise(name: "A", reps: 5, restSecs: 20)
        var form = Form(items: [single])
        form.edit(single); form.commit(); form.finish(rest: form.rest)
        #expect(form.items.map(\.restSecs) == [20] && form.items[0].sets == 1)
    }

    @Test func resetStopsTheEdit() {
        var form = Form(items: [hang])
        form.edit(hang); form.reset()
        #expect(form.editing == nil && form.draft == Draft() && form.items.count == 1)
    }

    @Test func deleteRemovesTheExercise() {
        var form = Form(items: [Exercise(name: "A", reps: 1), hang, Exercise(name: "C", reps: 1)])
        form.delete(hang)
        #expect(form.items.map(\.name) == ["A", "C"])
    }

    @Test func deleteAdjustsTheEditingIndexAndEndsTheEditOnTheExerciseItself() {
        var form = Form(items: [Exercise(name: "A", reps: 1), hang, Exercise(name: "C", reps: 1)])
        form.edit(hang)
        form.delete(form.items[0])
        #expect(form.editing == 0) // still the exercise being edited
        form.delete(form.items[0])
        #expect(form.editing == nil && form.items.count == 1)
    }

    @Test func commitOfAnInvalidDraftDoesNothing() {
        var form = Form()
        form.commit(); form.finish(rest: 30)
        #expect(form.items.isEmpty && form.pending == nil)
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

    @Test func saveToAWorkoutOverwritesItAndRejectsTheNameOfAnother() throws {
        let context = ModelContext(container)
        #expect(save("A", [hang], in: context) && save("B", [hang], in: context))
        let routine = try #require(try context.fetch(FetchDescriptor<Routine>()).first { $0.name == "A" })
        #expect(save("A", [], to: routine, in: context)) // its own name is not a duplicate
        #expect(routine.exercises.isEmpty)
        #expect(!save("B", [hang], to: routine, in: context))
        #expect(routine.name == "A" && routine.exercises.isEmpty) // a refused save changes nothing
        #expect(save(" C ", [hang], to: routine, in: context))
        #expect(try context.fetch(FetchDescriptor<Routine>()).map(\.name).sorted() == ["B", "C"])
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

    @Test func saveTrimsTheNameAndRejectsABlankOne() throws {
        let context = ModelContext(container)
        #expect(!save("   ", [hang], in: context))
        #expect(save("  Legs ", [hang], in: context))
        #expect(!save("Legs", [hang], in: context))
        #expect(try context.fetch(FetchDescriptor<Routine>()).map(\.name).filter { $0.contains("Legs") } == ["Legs"])
    }
}
