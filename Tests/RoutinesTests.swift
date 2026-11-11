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
}
