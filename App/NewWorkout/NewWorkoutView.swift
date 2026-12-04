import SwiftData
import SwiftUI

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
