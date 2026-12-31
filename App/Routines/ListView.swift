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
    @State private var confirming = false // the delete button of select mode is expanded: the text and the Delete button
    @State private var pressed: PersistentIdentifier? // the row under a finger
    @Namespace private var glass

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                HStack {
                    Text("Workouts").font(.system(size: 34, weight: .bold)).tracking(-0.8)
                    Spacer(minLength: 0)
                    moreButton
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
                    .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 110) // the last workout can scroll up clear of the add button
                }
                .scrollIndicators(.hidden)
                .swipeActionsContainer() // one open row at a time; a scroll or a tap outside closes it
            }

            addOrDone // over the list, at the bottom right: a long list scrolls under it
        }
        .overlay {
            if confirming { // a tap outside the expanded delete button closes it, and does no other thing
                Color.clear.contentShape(.rect).ignoresSafeArea().onTapGesture { confirming = false }
                    .accessibilityLabel("Cancel").accessibilityAddTraits(.isButton)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if let chosen = selected {
                GlassEffectContainer { // the two states have one glass ID: the system changes the trash button into the card, like the Photos app
                    ZStack(alignment: .bottomLeading) {
                        if confirming { // the card of the Photos app: the text, then a wide button with red text
                            VStack(alignment: .leading, spacing: 18) {
                                Text(cannotBeUndone).font(.system(size: 17)).padding(.horizontal, 8)
                                Button { delete(routines.filter { chosen.contains($0.id) }, in: context); selected = nil } label: {
                                    Text("Delete").font(.system(size: 17, weight: .semibold)).foregroundStyle(.red)
                                        .frame(maxWidth: .infinity).frame(height: 50).background(Color.primary.opacity(0.12), in: .capsule)
                                }
                            }
                            .padding(18).frame(width: 270)
                            .glassEffect(.regular, in: .rect(cornerRadius: 36)).glassEffectID("delete", in: glass)
                        } else {
                            Button { confirming = true } label: {
                                Image(systemName: "trash").font(.system(size: 20, weight: .semibold)).frame(width: 56, height: 56)
                            }
                            .glassEffect(.clear.interactive(), in: .rect(cornerRadius: 28)).glassEffectID("delete", in: glass) // a circle, as a rectangle: the corners stay round in the change to the card. No color, like the add button
                            .accessibilityLabel("Delete selected")
                            .disabled(chosen.isEmpty)
                        }
                    }
                }
                .buttonStyle(.plain)
                .padding(.leading, 20).padding(.bottom, 40)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.3), value: selected)
        .animation(.smooth(duration: 0.3), value: pressed)
        .animation(.smooth(duration: 0.3), value: confirming)
        .onChange(of: selected) { confirming = false } // the end of select mode closes the expanded button
        .task(id: pressed) { // a timer, because a phone ends the long press gesture only at the release
            guard let pressed, (try? await Task.sleep(for: .seconds(selectHoldSeconds))) != nil else { return } // the sleep throws when the finger goes up first
            selected = (selected ?? []).symmetricDifference([pressed])
        }
        .sensoryFeedback(trigger: selected == nil) { _, closed in closed ? nil : .impact(weight: .medium) } // only when select mode opens
        .alert("Delete workout?", isPresented: $asking) { // only the swipe asks here, for one workout
            Button("Delete", role: .destructive) { delete(toDelete, in: context); selected = nil }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(cannotBeUndone)
        }
    }

    private var moreButton: some View {
        Menu {
            Button("Select", systemImage: "checkmark.circle") { selected = selected ?? [] } // in select mode it keeps the selection
            Button("About", systemImage: "info.circle") {} // shortcut: does nothing, until there is an About screen
        } label: {
            Image(systemName: "ellipsis").font(.system(size: 20, weight: .semibold)).frame(width: 48, height: 48)
                .glassEffect(.clear.interactive(), in: .circle) // on the label: the menu expands out of the glass
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More")
    }

    private var addOrDone: some View {
        Button {
            if selected == nil {
                new()
            } else {
                selected = nil
            }
        } label: {
            Image(systemName: selected == nil ? "plus" : "checkmark").contentTransition(.symbolEffect(.replace))
                .font(.system(size: 20, weight: .semibold)).frame(width: 56, height: 56) // the size of the trash button
        }
        .buttonStyle(.plain)
        .glassEffect(selected == nil ? .clear.interactive() : .clear.tint(Color.orange.opacity(0.26)).interactive(), in: .circle)
        .accessibilityLabel(selected == nil ? "New workout" : "Done")
        .padding(.trailing, 20).padding(.bottom, 40) // from the bottom of the screen, like the trash button
        .ignoresSafeArea(.container, edges: .bottom)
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
private let cannotBeUndone = "This action cannot be undone"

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
