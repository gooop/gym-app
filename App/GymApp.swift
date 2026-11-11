import SwiftData
import SwiftUI

@main
struct GymApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: Routine.self)
    }
}
