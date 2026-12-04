import SwiftUI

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
