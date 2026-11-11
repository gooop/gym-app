import SwiftUI

struct RootView: View {
    let session: Session

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
            switch session.screen {
            case .list: ListView(session: session)
            case .workout: WorkoutView(session: session)
            case .done: DoneView(session: session)
            case .new: NewWorkoutView(session: session)
            }
        }
        .ignoresSafeArea()
    }
}
