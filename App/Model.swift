import Foundation
import SwiftData

let repSeconds = 40
let holdSeconds = 0.5 // hold-to-exit duration

struct Group: Identifiable, Sendable, Codable {
    var id = UUID()
    var name: String
    var timeSecs = 0
    var reps = 0
    var restSecs = 0
    var sets = 1
}

@Model final class Routine {
    var name: String
    var groups: [Group]
    var created = Date.now

    init(name: String, groups: [Group]) {
        self.name = name
        self.groups = groups
    }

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
