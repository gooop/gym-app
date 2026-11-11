import Foundation
import SwiftData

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

let repSeconds = 40 // assumed duration of a reps step

func estMinutes(_ steps: [Step]) -> Int {
    let total = steps.reduce(0) { $0 + ($1.secs > 0 ? $1.secs : repSeconds) }
    return max(1, Int((Double(total) / 60).rounded()))
}
