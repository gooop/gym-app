import Foundation
@testable import GymApp
import SwiftData
import Testing

let hang = Exercise(name: "Hangboard", timeSecs: 30, restSecs: 15, sets: 3)

struct RoutineTests {
    @Test func metaCountsExercisesAndMinutes() {
        let routine = Routine(name: "T", exercises: [hang] + (1 ... 4).map { Exercise(name: "E\($0)", reps: 10) })
        #expect(expand(routine.exercises).count == 10) // 3 hangs + 3 rests + 4 rep exercises
        #expect(routine.meta == "5 exercises · ~5 min") // 90s + 45s rest + 4×40s = 295s
        let restLast = Routine(name: "T", exercises: [Exercise(name: "A", timeSecs: 30, restSecs: 60)])
        #expect(restLast.estMinutes == 1) // 30s: the rest after the last set does not count
    }

    @Test func previewJoinsExerciseNames() {
        let routine = Routine(name: "T", exercises: [hang, Exercise(name: "Squat", reps: 5)])
        #expect(routine.preview == "Hangboard · Squat")
    }

    @Test func estimateIsAtLeastOneMinute() {
        #expect(Routine(name: "T", exercises: [Exercise(name: "A", timeSecs: 5)]).estMinutes == 1)
        #expect(Routine(name: "T", exercises: []).estMinutes == 1)
    }

    @Test func deletedWorkoutIsGoneFromDisk() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString) // a directory, because SQLite adds -wal and -shm files
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = ModelConfiguration(url: dir.appending(path: "t.store"))
        let open = { try ModelContext(ModelContainer(for: Routine.self, configurations: file)) }
        let context = try open()
        let (keep, remove) = (Routine(name: "Keep", exercises: [hang]), Routine(name: "Remove", exercises: [hang]))
        context.insert(keep); context.insert(remove)
        try context.save()
        delete([remove], in: context)
        #expect(try open().fetch(FetchDescriptor<Routine>()).map(\.name) == ["Keep"])
    }

    @Test func movedWorkoutsKeepTheirPlacesAndANewOneGoesLast() throws {
        let context = try ModelContext(ModelContainer(for: Routine.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true)))
        let routines = ["A", "B", "C"].map { Routine(name: $0, exercises: [hang]) }
        routines.forEach(context.insert)
        move(routines, ids: [routines[2].id], before: .before(routines[0].id), in: context)
        context.insert(Routine(name: "New", exercises: [hang]))
        try context.save()
        let sorted = FetchDescriptor<Routine>(sortBy: [SortDescriptor(\.order), SortDescriptor(\.created)])
        #expect(try context.fetch(sorted).map(\.name) == ["C", "A", "B", "New"])
    }

    /// The estimate and expand() each know that the last rest is dropped; this keeps them the same.
    @Test func estimateAgreesWithTheExpandedSteps() {
        let exercises = [hang, Exercise(name: "A", reps: 5, restSecs: 100, sets: 4), hang]
        let seconds = expand(exercises).reduce(0) { $0 + ($1.secs > 0 ? $1.secs : repSeconds) }
        #expect(seconds == 815)
        #expect(Routine(name: "T", exercises: exercises).estMinutes == 14)
    }
}
