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
    let routine: Routine? // the workout that Save overwrites; nil makes a new one
    let exit: () -> Void
    @Environment(\.modelContext) private var context
    @State private var title = "New Workout"
    @State private var duplicate = false
    @State private var form = Form()
    @State private var selection: TextSelection?
    @FocusState private var naming: Bool
    @State private var selectName = true

    /// With a routine, the screen opens on that workout.
    init(routine: Routine? = nil, exit: @escaping () -> Void) {
        self.routine = routine; self.exit = exit
        if let routine {
            _title = State(initialValue: routine.name); _form = State(initialValue: Form(items: routine.exercises))
            _selectName = State(initialValue: false)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            DraftCard(form: $form)
                .padding(.horizontal, 16)

            Text(form.items.isEmpty ? "NOTHING ADDED YET" : "ADDED")
                .sectionLabel()
                .padding(.leading, 24).padding(.top, 18)

            ExerciseList(form: $form)
                .overlay(alignment: .bottom) { buttons } // over the list, so cards scroll under the buttons
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            TextField("Workout Name", text: $title, selection: $selection).font(.system(size: 28, weight: .bold))
                .focused($naming)
                .onChange(of: title) { duplicate = false }
                .onAppear { naming = selectName }
                .onChange(of: naming) { // not in onAppear: a selection set before the focus is lost
                    if naming, selectName {
                        selection = TextSelection(range: title.startIndex ..< title.endIndex); selectName = false // one time: a later tap puts the cursor
                    }
                }
            Text(duplicate ? "A workout with that name already exists" : "\(form.items.count) added")
                .foregroundStyle(duplicate ? Color.red : .secondary).subtitle() // the red is nearer to the text, so it wins
        }
        .padding(.horizontal, 22).padding(.top, 60).padding(.bottom, 14)
    }

    private var buttons: some View {
        HStack {
            HoldToExit(tint: .orange, purpose: "discard workout", action: exit)
            Spacer()
            Button {
                if save(title, form.items, to: routine, in: context) {
                    exit()
                } else {
                    duplicate = true
                }
            } label: { Text("Save").font(.system(size: 17, weight: .semibold)).padding(.horizontal, 28).frame(height: 60) }
                .primaryCapsule()
                .disabled(form.items.isEmpty || title.trimmingCharacters(in: .whitespaces).isEmpty).opacity(form.items.isEmpty ? 0.4 : 1)
        }
        .padding(.horizontal, 16).padding(.bottom, 26)
    }
}

/// The card that adds or changes an exercise, then asks about the rest.
struct DraftCard: View {
    @Binding var form: Form

    var body: some View {
        ZStack {
            if form.pending == nil {
                formCard
            } else {
                restCard
            }
        }
    }

    private var formCard: some View {
        VStack(spacing: 14) {
            TextField("Exercise", text: $form.draft.name)
                .font(.system(size: 24, weight: .bold)).multilineTextAlignment(.center)
            Toggle("Timed", isOn: $form.draft.timed.animation()).tint(.orange)
            if form.draft.timed {
                TimePicker(secs: $form.draft.secs)
            } else {
                TextField("Reps", text: $form.draft.reps).keyboardType(.numberPad)
                    .font(.system(size: 56, weight: .ultraLight)).multilineTextAlignment(.center)
            }
            TextField("Sets (optional)", text: $form.draft.sets).keyboardType(.numberPad).multilineTextAlignment(.center)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22).padding(.top, 74).padding(.bottom, 20)
        .tallCard()
        .overlay(alignment: .topLeading) {
            CircleButton(icon: "arrow.counterclockwise", label: "Reset") { form.reset() }
                .disabled(form.draft == Draft() && form.editing == nil).padding(14)
        }
        .overlay(alignment: .topTrailing) {
            CircleButton(icon: "checkmark", label: "Add", tint: .orange) { form.commit() }
                .disabled(form.draft.exercise == nil).padding(14)
        }
    }

    private var restCard: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            Text("Rest between sets?").font(.system(size: 24, weight: .bold))
            TimePicker(secs: $form.rest)
            Spacer(minLength: 0)
        }
        .padding(22)
        .tallCard()
        .overlay(alignment: .bottomLeading) { CircleButton(icon: "xmark", label: "No rest") { form.finish(rest: 0) }.padding(14) }
        .overlay(alignment: .bottomTrailing) { CircleButton(icon: "checkmark", label: "Add rest", tint: .green) { form.finish(rest: form.rest) }.padding(14) }
    }
}

/// The added exercises: hold and drag to reorder, the pencil to edit.
struct ExerciseList: View {
    @Binding var form: Form
    @State private var tickHeight = 0.0 // drag height of the last reorder haptic

    var body: some View {
        ScrollView {
            VStack(spacing: rowSpacing) {
                ForEach(form.items) { exercise in
                    ExerciseRow(exercise: exercise) { form.edit(exercise) }
                    .fade(at: form.items.firstIndex { $0.id == exercise.id } ?? 0)
                }
                .reorderable() // hold and drag
            }
            .frame(maxWidth: .infinity) // an empty list is not narrow: the buttons over it keep the full width
            .disabled(form.pending != nil) // an edit now would be overwritten by the pending exercise
            .reorderContainer(for: Exercise.self, isEnabled: form.editing == nil) { difference in
                withAnimation { form.items.move(ids: difference.sources, before: difference.destination.position) }
            }
            .onDropSessionUpdated { session in // outside the container: inside, it does not fire, and reorderDestination is nil here
                if session.phase == .entering || abs(session.location.y - tickHeight) >= rowHeight + rowSpacing { // one row passed
                    tickHeight = session.location.y
                }
            }
            .sensoryFeedback(.selection, trigger: tickHeight) // a tick on lift, then one for each row passed
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 110) // room to scroll the last card above the buttons
        }
        .scrollIndicators(.hidden)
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
            RowText(title: exercise.name, detail: detail)
            Spacer(minLength: 0)
            CircleButton(icon: "pencil", label: "Edit \(exercise.name)", size: 44, action: edit)
        }
        .padding(.leading, 18).padding(.trailing, 14).rowCard()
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
