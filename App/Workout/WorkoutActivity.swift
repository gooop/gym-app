import ActivityKit
import Foundation

/// The live activity of a workout. The app and the widget extension both compile this file.
struct WorkoutActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var name: String
        var reps: Int
        var isRest: Bool
        var setLabel: String? // nil for a single set
        var timer: ClosedRange<Date>? // nil for a step counted in reps
    }
}
