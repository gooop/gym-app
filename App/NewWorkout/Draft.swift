import Foundation

/// "3 min 24 sec"; a zero part is dropped.
func spoken(_ secs: Int) -> String {
    [(secs / 60, "min"), (secs % 60, "sec")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: " ")
}

/// Form state of the New Workout card.
struct Draft: Equatable {
    var name = ""
    var timed = false
    var secs = 30
    var reps = ""
    var sets = ""

    init() {}
    init(_ exercise: Exercise) {
        name = exercise.name; timed = exercise.timeSecs > 0; secs = max(exercise.timeSecs, 30)
        reps = exercise.reps > 0 ? String(exercise.reps) : ""; sets = exercise.sets > 1 ? String(exercise.sets) : ""
    }

    /// Capped, because expand() makes a step per set.
    var setCount: Int {
        min(Int(sets) ?? 0, 99)
    }
    /// nil until the name and the time or reps are valid.
    var exercise: Exercise? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let count = max(1, setCount)
        if timed {
            return Exercise(name: trimmed, timeSecs: secs, sets: count)
        }
        guard let repCount = Int(reps), repCount > 0 else { return nil }
        return Exercise(name: trimmed, reps: repCount, sets: count)
    }
}
