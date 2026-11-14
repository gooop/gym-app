import SwiftData
import SwiftUI

@main
struct GymApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: Routine.self, inMemory: ProcessInfo.processInfo.arguments.contains("-uiTest")) // UI tests do not touch the saved workouts
    }
}
