import SwiftData
import SwiftUI

@main
struct GymApp: App {
    private let inMemory = ProcessInfo.processInfo.arguments.contains("-uiTest")
    private let store: ModelContainer

    init() {
        store = try! ModelContainer(for: Routine.self, configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory))
        if ProcessInfo.processInfo.arguments.contains("-seededList") { // a UI test needs a long list without tapping through it
            (0 ..< seededListRows).forEach { store.mainContext.insert(Routine(name: "Workout \($0)", exercises: [Exercise(name: "Squat", reps: 5, sets: 2)])) }
            try? store.mainContext.save()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(store) // a UI test does not touch the saved workouts
    }
}

private let seededListRows = 12 // more than the screen shows
