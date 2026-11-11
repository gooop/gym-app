import SwiftUI

struct RootView: View {
    let session: Session

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
            switch session.screen {
            case .list: ListView(start: session.start, new: session.openNew)
            case .workout: WorkoutView(session: session)
            case .done: DoneView(name: session.routine?.name ?? "", exit: session.exit)
            case .new: NewWorkoutView(exit: session.exit)
            }
        }
        .ignoresSafeArea()
    }
}
