import SwiftUI

@main
struct GymApp: App {
    @State private var session = Session()
    var body: some Scene {
        WindowGroup {
            RootView(session: session)
        }
    }
}
