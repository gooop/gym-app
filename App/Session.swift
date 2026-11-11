import Foundation
import Observation
import SwiftData

@MainActor @Observable
final class Session {
    enum Screen { case list, workout, done, new }

    private(set) var screen = Screen.list
    private(set) var routine: Routine?
    private(set) var steps: [Step] = []
    private(set) var index = 0
    private(set) var remaining = 0.0

    private var endAt: Date?
    private var ticker: Task<Void, Never>?

    var current: Step? {
        steps.indices.contains(index) ? steps[index] : nil
    }

    var isLast: Bool {
        index == steps.count - 1
    }

    func start(_ r: Routine) {
        routine = r
        steps = r.steps
        enter(0)
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                self?.tick(now: .now)
            }
        }
    }

    func advance(now: Date = .now) {
        if index + 1 >= steps.count {
            finish(.done)
        } else {
            enter(index + 1, now: now)
        }
    }

    func exit() {
        finish(.list)
    }

    func openNew() {
        screen = .new
    }

    /// Returns false when a workout already has that name.
    func save(_ name: String, _ exercises: [Exercise], in context: ModelContext) -> Bool {
        let n = name.trimmingCharacters(in: .whitespaces)
        let same = FetchDescriptor<Routine>(predicate: #Predicate { $0.name == n })
        guard !n.isEmpty, (try? context.fetchCount(same)) ?? 0 == 0 else { return false } // a failed check is not a duplicate
        context.insert(Routine(name: n, exercises: exercises))
        try? context.save() // shortcut: a failed save is silent, show an error when the app has an error UI
        screen = .list
        return true
    }

    func tick(now: Date) {
        guard screen == .workout else { return }
        if let endAt {
            let rem = endAt.timeIntervalSince(now)
            if rem <= 0 {
                advance(now: now)
            } else if rem.rounded(.up) != remaining {
                remaining = rem.rounded(.up)
            } // whole seconds: the UI shows nothing finer
        }
    }

    private func enter(_ i: Int, now: Date = .now) {
        let secs = steps[i].secs
        endAt = secs > 0 ? now.addingTimeInterval(Double(secs)) : nil
        index = i
        remaining = Double(secs)
        screen = .workout
    }

    private func finish(_ to: Screen) {
        endAt = nil
        ticker?.cancel(); ticker = nil
        screen = to
    }
}
