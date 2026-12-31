import Foundation
import SwiftData
import SwiftUI

struct Exercise: Identifiable, Sendable, Codable {
    var id = UUID()
    var name: String
    var timeSecs = 0
    var reps = 0
    var restSecs = 0
    var sets = 1
}

@Model final class Routine {
    var name: String
    var exercises: [Exercise]
    var created = Date.now
    var order = Int.max // the place in the list; a workout that was never moved goes last, by date

    init(name: String, exercises: [Exercise]) {
        self.name = name
        self.exercises = exercises
    }

    var preview: String {
        exercises.map(\.name).joined(separator: " · ")
    }

    var meta: String {
        "\(exercises.count) exercises · ~\(estMinutes) min"
    }

    /// All sets and the rests between them. There is no rest after the last set of the workout.
    var estMinutes: Int {
        let total = exercises.reduce(0) { $0 + $1.sets * (($1.timeSecs > 0 ? $1.timeSecs : repSeconds) + $1.restSecs) }
            - (exercises.last?.restSecs ?? 0)
        return max(1, Int((Double(total) / 60).rounded()))
    }
}

let repSeconds = 40 // assumed duration of a reps step

/// Moves the workouts with `ids` in the list, and saves the new places.
func move(_ routines: [Routine], ids: [Routine.ID], before: ReorderDifference<Routine.ID, ReorderableSingleCollectionIdentifier>.Destination.Position, in context: ModelContext) {
    var sorted = routines
    sorted.move(ids: ids, before: before)
    sorted.enumerated().forEach { $1.order = $0 }
    try? context.save() // shortcut: a failed save is silent, show an error when the app has an error UI
}

/// Saves at once: the autosave loses the delete if the app stops soon after.
func delete(_ routines: [Routine], in context: ModelContext) {
    routines.forEach(context.delete)
    try? context.save() // shortcut: a failed save is silent, show an error when the app has an error UI
}
