import Foundation

let repSeconds = 40
let holdSeconds = 0.5 // hold-to-exit duration

struct Group: Identifiable, Sendable {
    var id = UUID()
    var name: String
    var timeSecs = 0
    var reps = 0
    var restSecs = 0
    var sets = 1
}

struct Routine: Identifiable, Sendable {
    var id: String
    var name: String
    var groups: [Group]

    var preview: String { groups.map(\.name).joined(separator: " · ") }
    var meta: String { "\(groups.count) exercises · ~\(estMinutes(steps)) min" }
    var steps: [Step] { expand(groups) }
}

struct Step: Equatable, Sendable {
    enum Kind: Sendable { case work, rest }
    var kind: Kind
    var name: String
    var secs: Int
    var reps: Int
    var set: Int
    var sets: Int

    var setLabel: String { sets > 1 ? "Set \(set) of \(sets)" : "Single set" }
}

func expand(_ groups: [Group]) -> [Step] {
    var out: [Step] = []
    for g in groups {
        for s in 1...g.sets {
            out.append(Step(kind: .work, name: g.name, secs: g.timeSecs, reps: g.reps, set: s, sets: g.sets))
            if g.restSecs > 0 {
                out.append(Step(kind: .rest, name: "Rest", secs: g.restSecs, reps: 0, set: s, sets: g.sets))
            }
        }
    }
    while out.last?.kind == .rest { out.removeLast() }
    return out
}

func clock(_ seconds: Double) -> String {
    let s = max(0, Int(seconds.rounded(.up)))
    return "\(s / 60):" + String(format: "%02d", s % 60)
}

/// "3 min 24 sec"; a zero part is dropped.
func spoken(_ secs: Int) -> String {
    [(secs / 60, "min"), (secs % 60, "sec")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: " ")
}

func estMinutes(_ steps: [Step]) -> Int {
    let total = steps.reduce(0) { $0 + ($1.secs > 0 ? $1.secs : repSeconds) }
    return max(1, Int((Double(total) / 60).rounded()))
}

extension Routine {
    static let all: [Routine] = [
        Routine(id: "climb", name: "Climbing Warmup", groups: [
            Group(name: "Hangboard", timeSecs: 30, restSecs: 15, sets: 3),
            Group(name: "Step calf raises", reps: 12),
            Group(name: "Horse stance squats", reps: 10),
            Group(name: "Jefferson curl", reps: 8),
            Group(name: "Long lunge pulse", reps: 12)]),
        Routine(id: "upper", name: "Upper Body Lifting", groups: [
            Group(name: "Bench Press", reps: 8, restSecs: 180, sets: 3),
            Group(name: "Tricep cable pull", reps: 12, restSecs: 180, sets: 3),
            Group(name: "Overhead press", reps: 8, restSecs: 180, sets: 3),
            Group(name: "Seated cable row", reps: 10, restSecs: 180, sets: 3)]),
        Routine(id: "pull", name: "Pull Day", groups: [
            Group(name: "Pull-ups", reps: 6, restSecs: 150, sets: 4),
            Group(name: "Barbell row", reps: 8, restSecs: 120, sets: 3),
            Group(name: "Face pull", reps: 15, restSecs: 60, sets: 3),
            Group(name: "Bicep curl", reps: 12, restSecs: 60, sets: 3)]),
        Routine(id: "lower", name: "Lower Body", groups: [
            Group(name: "Back squat", reps: 5, restSecs: 180, sets: 4),
            Group(name: "Romanian deadlift", reps: 8, restSecs: 150, sets: 3),
            Group(name: "Walking lunges", reps: 12, restSecs: 90, sets: 3),
            Group(name: "Standing calf raise", reps: 15, restSecs: 60, sets: 3)]),
        Routine(id: "core", name: "Core Circuit", groups: [
            Group(name: "Plank", timeSecs: 45, restSecs: 15, sets: 3),
            Group(name: "Dead bug", reps: 12, restSecs: 30, sets: 3),
            Group(name: "Hanging knee raise", reps: 10, restSecs: 45, sets: 3),
            Group(name: "Side plank", timeSecs: 30, restSecs: 15, sets: 2)]),
        Routine(id: "finger", name: "Finger Strength", groups: [
            Group(name: "Max hang", timeSecs: 10, restSecs: 120, sets: 5),
            Group(name: "Pinch hold", timeSecs: 20, restSecs: 60, sets: 3),
            Group(name: "Reverse wrist curl", reps: 15, restSecs: 45, sets: 3)]),
        Routine(id: "cool", name: "Cooldown Stretch", groups: [
            Group(name: "Doorway chest stretch", timeSecs: 30),
            Group(name: "Pigeon pose", timeSecs: 45, restSecs: 10, sets: 2),
            Group(name: "Hamstring fold", timeSecs: 30),
            Group(name: "Cat-cow", reps: 10)]),
    ]
}

/// Form state of the New Workout card.
struct Draft: Equatable {
    var name = ""
    var timed = false
    var secs = 30
    var reps = ""
    var sets = ""

    init() {}
    init(_ g: Group) {
        name = g.name; timed = g.timeSecs > 0; secs = max(g.timeSecs, 30)
        reps = g.reps > 0 ? String(g.reps) : ""; sets = g.sets > 1 ? String(g.sets) : ""
    }

    var setCount: Int { min(Int(sets) ?? 0, 99) } // expand() makes a step per set
    /// nil until the name and the time or reps are valid.
    var group: Group? {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return nil }
        if timed { return Group(name: n, timeSecs: secs, sets: max(1, setCount)) }
        guard let r = Int(reps), r > 0 else { return nil }
        return Group(name: n, reps: r, sets: max(1, setCount))
    }
}
