import SwiftUI

struct RootView: View {
    enum Screen { case list, new, workout(Session) }

    @State private var screen = Screen.list

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
            Group {
                switch screen {
                case .list: ListView(start: { show(.workout(Session($0))) }, new: { show(.new) })
                case .new: NewWorkoutView { show(.list) }
                case .workout(let session): WorkoutView(session: session) { show(.list) }
                }
            }
            .transition(.opacity.combined(with: .scale(0.96))) // each screen comes in a little small, then settles
        }
        .ignoresSafeArea()
    }

    private func show(_ next: Screen) {
        withAnimation(.smooth(duration: 0.3)) { screen = next }
    }
}
