import Foundation
import SwiftData

let repSeconds = 40
let holdSeconds = 0.5 // hold-to-exit duration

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

    init(name: String, exercises: [Exercise]) {
        self.name = name
        self.exercises = exercises
    }

    var preview: String {
        exercises.map(\.name).joined(separator: " · ")
    }

    var meta: String {
        "\(exercises.count) exercises · ~\(estMinutes(steps)) min"
    }

    var steps: [Step] {
        expand(exercises)
    }
}

struct Step: Equatable, Sendable {
    enum Kind: Sendable { case work, rest }
    var kind: Kind
    var name: String
    var secs: Int
    var reps: Int
    var set: Int
    var sets: Int

    var setLabel: String {
        sets > 1 ? "Set \(set) of \(sets)" : "Single set"
    }
}

func expand(_ exercises: [Exercise]) -> [Step] {
    var out: [Step] = []
    for exercise in exercises {
        for set in 1 ... exercise.sets {
            out.append(Step(kind: .work, name: exercise.name, secs: exercise.timeSecs, reps: exercise.reps, set: set, sets: exercise.sets))
            if exercise.restSecs > 0 {
                out.append(Step(kind: .rest, name: "Rest", secs: exercise.restSecs, reps: 0, set: set, sets: exercise.sets))
            }
        }
    }
    while out.last?.kind == .rest {
        out.removeLast()
    }
    return out
}

func clock(_ seconds: Double) -> String {
    let whole = max(0, Int(seconds.rounded(.up)))
    return "\(whole / 60):" + String(format: "%02d", whole % 60)
}

/// "3 min 24 sec"; a zero part is dropped.
func spoken(_ secs: Int) -> String {
    [(secs / 60, "min"), (secs % 60, "sec")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: " ")
}

/// "3 minutes, 24 seconds", for a screen reader.
func words(_ secs: Int) -> String {
    Duration.seconds(secs).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
}

func estMinutes(_ steps: [Step]) -> Int {
    let total = steps.reduce(0) { $0 + ($1.secs > 0 ? $1.secs : repSeconds) }
    return max(1, Int((Double(total) / 60).rounded()))
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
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
