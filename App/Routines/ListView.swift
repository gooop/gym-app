import SwiftData
import SwiftUI

struct ListView: View {
    let start: (Routine) -> Void
    let new: () -> Void
    let edit: (Routine) -> Void
    @Environment(\.modelContext) private var context
    @Query(sort: \Routine.created) private var routines: [Routine]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Workouts").font(.system(size: 34, weight: .bold)).tracking(-0.8)
                Spacer(minLength: 0)
                Button(action: new) {
                    Image(systemName: "plus").font(.system(size: 20, weight: .semibold)).frame(width: 48, height: 48)
                }
                .buttonStyle(.plain).glassEffect(.clear.interactive(), in: .circle)
                .accessibilityLabel("New workout")
            }
            .padding(.top, 62).padding(.leading, 22).padding(.trailing, 20).padding(.bottom, 14)

            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(routines) { routine in
                        Button { start(routine) } label: { RoutineRow(routine: routine) }
                            .buttonStyle(.plain)
                            .swipeActions { // the system does the full swipe: the haptic, then the first action
                                Button("Delete", systemImage: "trash", role: .destructive) { delete(routine, in: context) }.labelStyle(.iconOnly)
                                Button("Edit", systemImage: "pencil") { edit(routine) }.labelStyle(.iconOnly)
                                    .tint(Color(.secondarySystemGroupedBackground)).foregroundStyle(Color.primary) // no color, like the add button
                            }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 44)
            }
            .scrollIndicators(.hidden)
            .swipeActionsContainer() // one open row at a time; a scroll or a tap outside closes it
        }
    }
}

struct RoutineRow: View {
    let routine: Routine

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(routine.name).font(.system(size: 19, weight: .semibold)).lineLimit(1)
                Text(routine.preview).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
                Text(routine.meta).font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "play.fill").font(.system(size: 18)).foregroundStyle(Color.green)
                .frame(width: 46, height: 46)
                .background(Color.green.opacity(0.22), in: .circle)
        }
        .padding(.leading, 22).padding(.trailing, 14)
        .frame(maxWidth: .infinity).frame(height: 96)
        .card(30)
    }
}
