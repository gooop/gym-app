import ActivityKit
import Foundation
import Observation
import UIKit

/// One run of a routine: its steps and the timer.
@MainActor @Observable
final class Session {
    let name: String
    let steps: [Step]
    private(set) var index = 0
    private(set) var remaining = 0.0
    private(set) var isDone = false

    private var endAt: Date?
    private var ticker: Task<Void, Never>?
    private var activity: Activity<WorkoutActivity>?

    var current: Step? {
        steps[safe: index]
    }

    var isLast: Bool {
        index == steps.count - 1
    }

    init(_ routine: Routine) {
        name = routine.name
        steps = expand(routine.exercises)
        guard !steps.isEmpty else { isDone = true; return } // no first step to enter
        enter(0)
        UIApplication.shared.isIdleTimerDisabled = true
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self else { return } // nothing holds the session now
                tick(now: .now)
            }
        }
    }

    func advance(now: Date = .now) {
        if index + 1 >= steps.count {
            stop()
            isDone = true
        } else {
            enter(index + 1, now: now)
        }
    }

    func stop() {
        endAt = nil
        if let activity {
            nonisolated(unsafe) let activity = activity // ActivityKit does not mark it Sendable
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        activity = nil
        ticker?.cancel(); ticker = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    func tick(now: Date) {
        guard let endAt else { return }
        let left = endAt.timeIntervalSince(now)
        if left <= 0 {
            advance(now: now)
        } else if left.rounded(.up) != remaining { // whole seconds: the UI shows nothing finer
            remaining = left.rounded(.up)
        }
    }

    private func enter(_ number: Int, now: Date = .now) {
        let secs = steps[number].secs
        endAt = secs > 0 ? now.addingTimeInterval(Double(secs)) : nil
        index = number
        remaining = Double(secs)
        show(WorkoutActivity.ContentState(steps[number], now: now))
    }

    // shortcut: iOS suspends the app in the background, so the activity stays at 0:00 until the app opens again; push updates would fix it
    private func show(_ state: WorkoutActivity.ContentState) {
        let content = ActivityContent(state: state, staleDate: nil)
        if let activity {
            nonisolated(unsafe) let activity = activity
            Task { await activity.update(content) }
        } else {
            activity = try? Activity.request(attributes: WorkoutActivity(), content: content) // throws if the user turned live activities off
        }
    }
}

extension WorkoutActivity.ContentState {
    init(_ step: Step, now: Date) {
        self.init(name: step.name, reps: step.reps, isRest: step.kind == .rest,
                  setLabel: step.sets > 1 ? step.setLabel : nil,
                  timer: step.secs > 0 ? now ... now.addingTimeInterval(Double(step.secs)) : nil)
    }
}
