import SwiftUI

struct RootView: View {
    enum Screen { case list, new(Routine?), workout(Session) } // new(routine) opens on that workout

    @State private var screen = Screen.list
    @State private var showingAbout = false
    @State private var visit = 0 // a new identity for each screen change: a screen that fades out is not used again for the next one

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
            Group {
                switch screen {
                case .list: ListView(start: { show(.workout(Session($0))) }, new: { show(.new(nil)) }, edit: { show(.new($0)) }, about: { showingAbout = true })
                case .new(let routine): NewWorkoutView(routine: routine) { show(.list) }
                case .workout(let session): WorkoutView(session: session) { show(.list) }
                }
            }
            .id(visit)
            .transition(.opacity.combined(with: .scale(0.96))) // each screen comes in a little small, then settles
        }
        .ignoresSafeArea()
        .sheet(isPresented: $showingAbout) {
            AboutView { showingAbout = false }.presentationDetents([.medium]) // half the screen: the system dims the list and rounds the corners
        }
    }

    private func show(_ next: Screen) {
        withAnimation(.smooth(duration: 0.3)) { screen = next; visit += 1 }
    }
}
