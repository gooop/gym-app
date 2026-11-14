import Foundation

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
        for set in stride(from: 1, through: exercise.sets, by: 1) { // not 1 ... sets: that range traps on 0 sets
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

/// "3 minutes, 24 seconds", for a screen reader.
func words(_ secs: Int) -> String {
    Duration.seconds(secs).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
