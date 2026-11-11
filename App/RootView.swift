import SwiftUI

struct RootView: View {
    enum Screen { case list, new, workout(Session) }

    @State private var screen = Screen.list

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
            switch screen {
            case .list: ListView(start: { screen = .workout(Session($0)) }, new: { screen = .new })
            case .new: NewWorkoutView { screen = .list }
            case .workout(let session): WorkoutView(session: session) { screen = .list }
            }
        }
        .ignoresSafeArea()
    }
}
