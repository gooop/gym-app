import SwiftData
import SwiftUI

struct ListView: View {
    let start: (Routine) -> Void
    let new: () -> Void
    let edit: (Routine) -> Void
    @Environment(\.modelContext) private var context
    @Query(sort: \Routine.created) private var routines: [Routine]
    @State private var selected: Set<PersistentIdentifier>? // nil: not in select mode
    @State private var toDelete: [Routine] = [] // the alert asks before these are deleted
    @State private var asking = false
    @State private var pressed: PersistentIdentifier? // the row under a finger

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Workouts").font(.system(size: 34, weight: .bold)).tracking(-0.8)
                Spacer(minLength: 0)
                Button {
                    if selected == nil {
                        new()
                    } else {
                        selected = nil
                    }
                } label: {
                    Image(systemName: selected == nil ? "plus" : "checkmark").contentTransition(.symbolEffect(.replace))
                        .font(.system(size: 20, weight: .semibold)).frame(width: 48, height: 48)
                }
                .buttonStyle(.plain)
                .glassEffect(selected == nil ? .clear.interactive() : .clear.tint(Color.orange.opacity(0.26)).interactive(), in: .circle)
                .accessibilityLabel(selected == nil ? "New workout" : "Done")
            }
            .padding(.top, 62).padding(.leading, 22).padding(.trailing, 20).padding(.bottom, 14)

            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(routines) { routine in
                        Button { tap(routine) } label: { RoutineRow(routine: routine, selected: selected?.contains(routine.id), pressed: pressed == routine.id) } // the button action is for VoiceOver: a touch goes to the tap gesture
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected?.contains(routine.id) == true ? .isSelected : [])
                            .highPriorityGesture( // high priority: the button does not take the touch
                                LongPressGesture(minimumDuration: selectHoldSeconds).exclusively(before: TapGesture().onEnded { tap(routine) }) // only one of the two: the release of a long press is not a tap
                            )
                            .onLongPressGesture(minimumDuration: 60, perform: {}, onPressingChanged: { pressed = $0 ? routine.id : nil }) // the pressed look, and the start of the hold timer
                            .swipeActions { // the system does the full swipe: the haptic, then the first action
                                Button("Delete", systemImage: "trash") { ask([routine]) }.labelStyle(.iconOnly)
                                    .tint(.red) // no destructive role: the row must stay until the answer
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
        .overlay(alignment: .bottomTrailing) {
            if let chosen = selected {
                Button { ask(routines.filter { chosen.contains($0.id) }) } label: {
                    Image(systemName: "trash").font(.system(size: 20, weight: .semibold)).frame(width: 56, height: 56)
                }
                .buttonStyle(.plain).glassEffect(.clear.interactive(), in: .circle) // no color, like the add button
                .accessibilityLabel("Delete selected")
                .disabled(chosen.isEmpty)
                .padding(.trailing, 20).padding(.bottom, 40)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.3), value: selected)
        .animation(.smooth(duration: 0.3), value: pressed)
        .task(id: pressed) { // a timer, because a phone ends the long press gesture only at the release
            guard let pressed, (try? await Task.sleep(for: .seconds(selectHoldSeconds))) != nil else { return } // the sleep throws when the finger goes up first
            selected = (selected ?? []).symmetricDifference([pressed])
        }
        .sensoryFeedback(trigger: selected == nil) { _, closed in closed ? nil : .impact(weight: .medium) } // only when the long press opens select mode
        .alert(toDelete.count == 1 ? "Delete workout?" : "Delete \(toDelete.count) workouts?", isPresented: $asking) {
            Button("Delete", role: .destructive) { delete(toDelete, in: context); selected = nil }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You cannot undo this.")
        }
    }

    private func tap(_ routine: Routine) {
        if selected == nil {
            start(routine)
        } else {
            selected?.formSymmetricDifference([routine.id])
        }
    }

    private func ask(_ routines: [Routine]) {
        toDelete = routines
        asking = true
    }
}

private let selectHoldSeconds = 0.15

struct RoutineRow: View {
    let routine: Routine
    var selected: Bool? // nil: not in select mode
    var pressed = false

    var body: some View {
        HStack(spacing: 14) {
            if let selected { // the circle of the system lists, on the left
                Image(systemName: selected ? "checkmark.circle.fill" : "circle").font(.system(size: 24))
                    .foregroundStyle(selected ? Color.orange : Color(.tertiaryLabel))
                    .accessibilityHidden(true) // the row has the selected trait
                    .transition(.scale.combined(with: .opacity))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(routine.name).font(.system(size: 19, weight: .semibold)).lineLimit(1)
                Text(routine.preview).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
                Text(routine.meta).font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if selected == nil { // a tap does not start a workout in select mode
                Image(systemName: "play.fill").font(.system(size: 18)).foregroundStyle(Color.green)
                    .frame(width: 46, height: 46)
                    .background(Color.green.opacity(0.22), in: .circle)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.leading, 22).padding(.trailing, 14)
        .frame(maxWidth: .infinity).frame(height: 96)
        .background(Color.primary.opacity(pressed ? 0.12 : 0), in: .rect(cornerRadius: 30)) // lighter in dark mode, darker in light mode
        .card(30)
        .scaleEffect(pressed ? 1.03 : 1)
    }
}
