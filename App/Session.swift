import Foundation
import Observation

@MainActor @Observable
final class Session {
    enum Screen { case list, workout, done }

    private(set) var screen = Screen.list
    private(set) var routine: Routine?
    private(set) var steps: [Step] = []
    private(set) var index = 0
    private(set) var remaining = 0.0
    private(set) var hold = 0.0

    private var endAt: Date?
    private var holdAt: Date?
    private var ticker: Task<Void, Never>?

    var current: Step? { steps.indices.contains(index) ? steps[index] : nil }
    var isLast: Bool { index == steps.count - 1 }

    func start(_ r: Routine) {
        routine = r
        steps = r.steps
        holdAt = nil
        hold = 0
        enter(0)
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                self?.tick(now: .now)
            }
        }
    }

    func advance(now: Date = .now) {
        if index + 1 >= steps.count { finish(.done) } else { enter(index + 1, now: now) }
    }

    func exit() { finish(.list) }

    func holdStart(now: Date = .now) { holdAt = now; hold = 0.001 }
    func holdEnd() { holdAt = nil; hold = 0 }

    func tick(now: Date) {
        guard screen == .workout else { return }
        if let holdAt {
            hold = now.timeIntervalSince(holdAt) / holdSeconds
            if hold >= 1 { exit(); return }
        }
        if let endAt {
            let rem = endAt.timeIntervalSince(now)
            if rem <= 0 { advance(now: now) } else if rem.rounded(.up) != remaining { remaining = rem.rounded(.up) } // whole seconds: the UI shows nothing finer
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
        endAt = nil; holdAt = nil; hold = 0
        ticker?.cancel(); ticker = nil
        screen = to
    }
}
