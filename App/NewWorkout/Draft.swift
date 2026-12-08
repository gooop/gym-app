import Foundation
import SwiftData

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
        name = exercise.name; timed = exercise.timeSecs > 0; secs = timed ? exercise.timeSecs : 30
        reps = exercise.reps > 0 ? String(exercise.reps) : ""
        sets = exercise.sets > 1 || exercise.restSecs > 0 ? String(exercise.sets) : "" // one set with a rest: empty sets would drop the rest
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
            return secs > 0 ? Exercise(name: trimmed, timeSecs: secs, sets: count) : nil
        }
        guard let repCount = Int(reps), repCount > 0 else { return nil }
        return Exercise(name: trimmed, reps: repCount, sets: count)
    }
}

/// The add, edit and rest-question flow of the New Workout screen.
struct Form {
    var draft = Draft()
    var items: [Exercise] = []
    var editing: Int?
    var pending: Exercise? // set while asking about rest
    var rest = 60

    mutating func edit(_ exercise: Exercise) {
        editing = items.firstIndex { $0.id == exercise.id }; draft = Draft(exercise)
        if exercise.restSecs > 0 {
            rest = exercise.restSecs
        }
    }

    mutating func delete(_ exercise: Exercise) {
        guard let index = items.firstIndex(where: { $0.id == exercise.id }) else { return }
        items.remove(at: index)
        if let editing {
            if editing == index {
                reset()
            } else if editing > index {
                self.editing = editing - 1
            }
        }
    }

    mutating func reset() {
        draft = Draft(); editing = nil
    }

    mutating func commit() {
        guard let exercise = draft.exercise else { return }
        if draft.setCount > 0 {
            pending = exercise
        } else {
            store(exercise)
        }
    }

    mutating func finish(rest seconds: Int) {
        guard var exercise = pending else { return }
        exercise.restSecs = seconds
        store(exercise)
    }

    private mutating func store(_ exercise: Exercise) {
        if let editing {
            items[editing] = exercise
        } else {
            items.append(exercise)
        }
        editing = nil; pending = nil; draft = Draft()
    }
}

/// Overwrites `routine`, or makes a new workout. Returns false when a different workout already has that name.
func save(_ name: String, _ exercises: [Exercise], to routine: Routine? = nil, in context: ModelContext) -> Bool {
    let trimmed = name.trimmingCharacters(in: .whitespaces)
    let same = FetchDescriptor<Routine>(predicate: #Predicate { $0.name == trimmed })
    let others = ((try? context.fetch(same)) ?? []).filter { $0 !== routine } // a failed check is not a duplicate
    guard !trimmed.isEmpty, others.isEmpty else { return false }
    if let routine {
        routine.name = trimmed; routine.exercises = exercises
    } else {
        context.insert(Routine(name: trimmed, exercises: exercises))
    }
    try? context.save() // shortcut: a failed save is silent, show an error when the app has an error UI
    return true
}
