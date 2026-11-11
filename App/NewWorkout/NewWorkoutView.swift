import SwiftData
import SwiftUI

struct TimePicker: View {
    @Binding var secs: Int

    var body: some View {
        HStack(spacing: 0) {
            wheel(Binding(get: { secs / 60 }, set: { secs = $0 * 60 + secs % 60 }), 0..<100, "min")
            wheel(Binding(get: { secs % 60 }, set: { secs = secs / 60 * 60 + $0 }), 0..<60, "sec")
        }
        .frame(height: 140)
    }

    private func wheel(_ value: Binding<Int>, _ range: Range<Int>, _ unit: String) -> some View {
        Picker(unit, selection: value) { ForEach(range, id: \.self) { Text("\($0) \(unit)").tag($0) } }
            .pickerStyle(.wheel)
    }
}

struct NewWorkoutView: View {
    let exit: () -> Void
    @Environment(\.modelContext) private var context
    @State private var title = "New Workout"
    @State private var duplicate = false
    @State private var draft = Draft()
    @State private var items: [Exercise] = []
    @State private var editing: Int?
    @State private var pending: Exercise? // set while asking about rest
    @State private var rest = 60
    @State private var tickHeight = 0.0 // drag height of the last reorder haptic

    /// With a routine, the screen opens on that workout.
    /// shortcut: Save does not change the routine (the same name is refused, a new name makes a copy), upgrade in the edit story.
    init(routine: Routine? = nil, exit: @escaping () -> Void) {
        self.exit = exit
        if let routine {
            _title = State(initialValue: routine.name); _items = State(initialValue: routine.exercises)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                TextField("Workout Name", text: $title).font(.system(size: 28, weight: .bold))
                    .onChange(of: title) { duplicate = false }
                Text(duplicate ? "A workout with that name already exists" : "\(items.count) added")
                    .font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(duplicate ? Color.red : .secondary)
            }
            .padding(.horizontal, 22).padding(.top, 60).padding(.bottom, 14)

            ZStack {
                if pending == nil {
                    form
                } else {
                    restCard
                }
            }
            .padding(.horizontal, 16)

            Text(items.isEmpty ? "NOTHING ADDED YET" : "ADDED")
                .sectionLabel()
                .padding(.leading, 24).padding(.top, 18)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(items) { exercise in
                        ExerciseRow(exercise: exercise) {
                            editing = items.firstIndex { $0.id == exercise.id }; draft = Draft(exercise)
                            if exercise.restSecs > 0 {
                                rest = exercise.restSecs
                            }
                        }
                        // shortcut: same fade as WorkoutView, copied not shared; share it when a third list needs it.
                        .opacity(max(0.5, 1 - Double(items.firstIndex { $0.id == exercise.id } ?? 0) * 0.07))
                    }
                    .reorderable() // hold and drag
                }
                .disabled(pending != nil) // an edit now would be overwritten by the pending exercise
                .reorderContainer(for: Exercise.self, isEnabled: editing == nil) { difference in
                    withAnimation { items.move(ids: difference.sources, before: difference.destination.position) }
                }
                .onDropSessionUpdated { session in // outside the container: inside, it does not fire, and reorderDestination is nil here
                    if session.phase == .entering || abs(session.location.y - tickHeight) >= 82 { // 82: row height 72 + spacing 10
                        tickHeight = session.location.y
                    }
                }
                .sensoryFeedback(.selection, trigger: tickHeight) // a tick on lift, then one for each row passed
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 110) // room to scroll the last card above the buttons
            }
            .scrollIndicators(.hidden)
            .overlay(alignment: .bottom) { // over the list, so cards scroll under the buttons
                HStack {
                    HoldToExit(tint: .orange, purpose: "discard workout", action: exit)
                    Spacer()
                    Button {
                        if save(title, items, in: context) {
                            exit()
                        } else {
                            duplicate = true
                        }
                    } label: { Text("Save").font(.system(size: 17, weight: .semibold)).padding(.horizontal, 28).frame(height: 60) }
                        .primaryCapsule()
                        .disabled(items.isEmpty || title.trimmingCharacters(in: .whitespaces).isEmpty).opacity(items.isEmpty ? 0.4 : 1)
                }
                .padding(.horizontal, 16).padding(.bottom, 26)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var form: some View {
        VStack(spacing: 14) {
            TextField("Exercise", text: $draft.name)
                .font(.system(size: 24, weight: .bold)).multilineTextAlignment(.center)
            Toggle("Timed", isOn: $draft.timed.animation()).tint(.orange)
            if draft.timed {
                TimePicker(secs: $draft.secs)
            } else {
                TextField("Reps", text: $draft.reps).keyboardType(.numberPad)
                    .font(.system(size: 56, weight: .ultraLight)).multilineTextAlignment(.center)
            }
            TextField("Sets (optional)", text: $draft.sets).keyboardType(.numberPad).multilineTextAlignment(.center)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22).padding(.top, 74).padding(.bottom, 20)
        .tallCard()
        .overlay(alignment: .topLeading) {
            CircleButton(icon: "arrow.counterclockwise", label: "Reset") { draft = Draft(); editing = nil }
                .disabled(draft == Draft() && editing == nil).padding(14)
        }
        .overlay(alignment: .topTrailing) {
            CircleButton(icon: "checkmark", label: "Add", tint: .orange, action: commit)
                .disabled(draft.exercise == nil).padding(14)
        }
    }

    private var restCard: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            Text("Rest between sets?").font(.system(size: 24, weight: .bold))
            TimePicker(secs: $rest)
            Spacer(minLength: 0)
        }
        .padding(22)
        .tallCard()
        .overlay(alignment: .bottomLeading) { CircleButton(icon: "xmark", label: "No rest") { finish(rest: 0) }.padding(14) }
        .overlay(alignment: .bottomTrailing) { CircleButton(icon: "checkmark", label: "Add rest", tint: .green) { finish(rest: rest) }.padding(14) }
    }

    private func commit() {
        guard let exercise = draft.exercise else { return }
        if draft.setCount > 0 {
            pending = exercise
        } else {
            store(exercise)
        }
    }

    private func finish(rest seconds: Int) {
        guard var exercise = pending else { return }
        exercise.restSecs = seconds
        store(exercise)
    }

    private func store(_ exercise: Exercise) {
        if let editing {
            items[editing] = exercise
        } else {
            items.append(exercise)
        }
        editing = nil; pending = nil; draft = Draft()
    }
}

struct ExerciseRow: View {
    let exercise: Exercise
    let edit: () -> Void

    var detail: String {
        var parts = [exercise.timeSecs > 0 ? spoken(exercise.timeSecs) : "\(exercise.reps) reps",
                        "\(exercise.sets) \(exercise.sets == 1 ? "set" : "sets")"]
        if exercise.restSecs > 0 {
            parts.append("rest \(spoken(exercise.restSecs))")
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal").font(.system(size: 18)).foregroundStyle(.secondary).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                Text(detail).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            CircleButton(icon: "pencil", label: "Edit \(exercise.name)", size: 44, action: edit)
        }
        .padding(.leading, 18).padding(.trailing, 14).frame(height: 72)
        .card(26)
    }
}

extension Array where Element: Identifiable {
    /// Moves the elements with `ids` (in that order) in front of `before`, or to the end.
    mutating func move(ids: [Element.ID], before: ReorderDifference<Element.ID, ReorderableSingleCollectionIdentifier>.Destination.Position) {
        let moved = ids.compactMap { id in first { $0.id == id } }
        removeAll { element in ids.contains { $0 == element.id } }
        if case .before(let id) = before, let index = firstIndex(where: { $0.id == id }) {
            insert(contentsOf: moved, at: index)
        } else {
            append(contentsOf: moved)
        }
    }
}
