import SwiftData
import SwiftUI

/// Clock-app palette: system orange for work, system green for rest.
func tone(for step: Step?) -> Color {
    step?.kind == .rest ? .green : .orange
}

/// Opaque grouped-list card, like the Clock app rows.
extension View {
    func card(_ radius: CGFloat) -> some View {
        background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: radius))
    }
}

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

struct ListView: View {
    let session: Session
    @Query(sort: \Routine.created) private var routines: [Routine]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Workouts").font(.system(size: 34, weight: .bold)).tracking(-0.8)
                Spacer(minLength: 0)
                Button { session.openNew() } label: {
                    Image(systemName: "plus").font(.system(size: 20, weight: .semibold)).frame(width: 48, height: 48)
                }
                .buttonStyle(.plain).glassEffect(.clear.interactive(), in: .circle)
                .accessibilityLabel("New workout")
            }
            .padding(.top, 62).padding(.leading, 22).padding(.trailing, 20).padding(.bottom, 14)

            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(routines) { r in
                        Button { session.start(r) } label: { RoutineRow(routine: r) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 44)
            }
            .scrollIndicators(.hidden)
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

struct WorkoutView: View {
    let session: Session

    var body: some View {
        if let cur = session.current {
            let t = tone(for: cur)
            let ups = Array(session.steps.dropFirst(session.index + 1))
            ZStack(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.routine?.name ?? "").font(.system(size: 28, weight: .bold)).lineLimit(1)
                    Text("Step \(session.index + 1) of \(session.steps.count)")
                        .font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
                }
                .padding(.horizontal, 22).padding(.top, 60)

                StageCard(step: cur, next: session.steps[safe: session.index + 1], remaining: session.remaining, tint: t) { [i = session.index] in
                    if session.index == i { // timer may have advanced during the fling
                        session.advance()
                    }
                }
                .id(session.index)
                .transition(.asymmetric(insertion: .opacity, removal: .discard)) // thrown to the left, slightly down
                .padding(.horizontal, 16).padding(.top, 128)

                Text(ups.isEmpty ? "LAST STEP" : "UP NEXT")
                    .font(.system(size: 12, weight: .bold)).tracking(1).foregroundStyle(.secondary)
                    .padding(.leading, 24).padding(.top, 534)

                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(ups.enumerated().map { (id: session.index + 1 + $0, step: $1) }), id: \.id) { row in
                            let (i, st) = (row.id - session.index - 1, row.step) // id is the absolute step number, so rows slide up
                            UpcomingRow(step: st).opacity(max(0.5, 1 - Double(i) * 0.07))
                                .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 140)
                }
                .scrollIndicators(.hidden)
                .padding(.top, 560)

                HoldToExit(tint: t, label: "Hold for half a second to exit workout") { session.exit() }
                    .padding(.leading, 20).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 30)
            }
            .animation(.smooth(duration: 0.45), value: session.index)
        }
    }
}

extension AnyTransition {
    static var discard: AnyTransition {
        .offset(x: -450, y: 40).combined(with: .opacity)
    }
}

extension Array {
    subscript(safe i: Int) -> Element? {
        indices.contains(i) ? self[i] : nil
    }
}

struct StageCard: View {
    let step: Step
    let next: Step?
    let remaining: Double
    let tint: Color
    let onSwipe: () -> Void
    @State private var drag = 0.0
    @State private var flung = false // hides the card so the removal transition (always leftward) is not seen after a right fling
    /// One linear animation per step (see .id below): smooth, and never retargeted by ticks.
    @State private var filled = false

    var chip: String {
        if step.kind == .rest, let next {
            return "Next · \(next.name)" + (next.sets > 1 ? " · set \(next.set) of \(next.sets)" : "")
        }
        return step.setLabel
    }

    var body: some View {
        VStack(spacing: 12) {
            Text(chip.uppercased()).font(.system(size: 12, weight: .bold)).tracking(1).lineLimit(1)
                .foregroundStyle(tint).padding(.horizontal, 14).padding(.vertical, 7)
                .background(tint.opacity(0.18), in: .capsule)
            Text(step.name).font(.system(size: 28, weight: .bold)).multilineTextAlignment(.center)
            Spacer(minLength: 0)
            if step.secs > 0 {
                ZStack {
                    Circle().stroke(Color(.systemFill), lineWidth: 14)
                    Circle().trim(from: 0, to: filled ? 1 : 0)
                        .stroke(tint, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: Double(step.secs)), value: filled)
                        .opacity(filled ? 1 : 0) // not animated: hides the round-cap dot while empty
                    VStack(spacing: 2) {
                        Text(clock(remaining)).font(.system(size: 68, weight: .light)).monospacedDigit().tracking(-2)
                        Text(step.kind == .rest ? "rest remaining" : "remaining")
                            .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 232, height: 232).padding(7)
                .accessibilityElement(children: .combine).accessibilityLabel("Time remaining")
            } else {
                VStack(spacing: 0) {
                    Text("\(step.reps)").font(.system(size: 156, weight: .ultraLight)).monospacedDigit().tracking(-6)
                    Text("reps").font(.system(size: 22, weight: .medium)).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 24)
        .frame(maxWidth: .infinity).frame(height: 388)
        .card(38)
        .offset(x: drag).rotationEffect(.degrees(drag / 40)).opacity(flung ? 0 : 1)
        .gesture(
            DragGesture()
                .onChanged { drag = $0.translation.width }
                .onEnded { v in
                    let end = v.predictedEndTranslation.width
                    guard abs(v.translation.width) > 100 || abs(end) > 250 else {
                        withAnimation(.smooth) { drag = 0 }
                        return
                    }
                    withAnimation(.easeIn(duration: 0.2)) { drag = end < 0 ? -500 : 500 } completion: {
                        flung = true // must render hidden before removal starts, or the leaving card snapshots as visible
                        Task { try? await Task.sleep(for: .milliseconds(50)); onSwipe() }
                    }
                }
        )
        .onAppear { filled = true }
    }
}

struct UpcomingRow: View {
    let step: Step

    var body: some View {
        let rest = step.kind == .rest
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(step.name).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    .foregroundStyle(rest ? Color.green : .primary)
                Text(rest ? "Recover" : step.setLabel).font(.system(size: 13)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text(step.secs > 0 ? clock(Double(step.secs)) : "×\(step.reps)")
                .font(.system(size: 22, weight: .light)).monospacedDigit()
                .foregroundStyle(rest ? Color.green : .primary.opacity(0.85))
        }
        .padding(.horizontal, 22).frame(height: 72)
        .card(26)
    }
}

struct HoldToExit: View {
    let tint: Color
    let label: String
    let action: () -> Void
    @State private var holding = false
    @State private var timer: Task<Void, Never>?

    var body: some View {
        ZStack {
            Circle().trim(from: 0, to: holding ? 1 : 0).stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                .animation(holding ? .linear(duration: holdSeconds) : .easeOut(duration: 0.2), value: holding)
                .opacity(holding ? 1 : 0) // not animated: hides the round-cap dot at rest
            Image(systemName: "xmark").font(.system(size: 20, weight: .bold)).frame(width: 60, height: 60)
                .glassEffect(.regular, in: .circle)
                .accessibilityLabel(label)
                .accessibilityAddTraits(.isButton)
                .onLongPressGesture(minimumDuration: 60, perform: {}, onPressingChanged: { down in
                    holding = down
                    timer?.cancel()
                    timer = down ? Task {
                        try? await Task.sleep(for: .seconds(holdSeconds)); if !Task.isCancelled {
                            action()
                        }
                    } : nil
                })
        }
        .frame(width: 68, height: 68)
    }
}

struct DoneView: View {
    let session: Session

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark").font(.system(size: 34, weight: .semibold)).foregroundStyle(Color.orange)
                .frame(width: 76, height: 76)
                .background(Color.orange.opacity(0.24), in: .circle)
                .overlay(Circle().stroke(Color.orange.opacity(0.55)))
                .padding(.bottom, 10)
            Text("Workout complete").font(.system(size: 30, weight: .bold))
            Text(session.routine?.name ?? "").font(.system(size: 16)).foregroundStyle(.secondary)
            Button { session.exit() } label: {
                Text("Back to workouts").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 56)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.tint(Color.orange.opacity(0.26)).interactive(), in: .capsule)
            .padding(.top, 22)
        }
        .padding(.horizontal, 28).padding(.top, 40).padding(.bottom, 28)
        .card(38)
        .padding(.horizontal, 16)
    }
}

/// Glass circle button, sized to sit in a card corner.
struct CircleButton: View {
    let icon: String
    let label: String
    var tint: Color?
    var size: CGFloat = 52
    let action: () -> Void

    var body: some View {
        Button(action: action) { Image(systemName: icon).font(.system(size: size * 0.38, weight: .semibold)).frame(width: size, height: size) }
            .buttonStyle(.plain)
            .glassEffect(tint.map { .regular.tint($0.opacity(0.3)).interactive() } ?? .regular.interactive(), in: .circle)
            .accessibilityLabel(label)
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

    private func wheel(_ v: Binding<Int>, _ r: Range<Int>, _ unit: String) -> some View {
        Picker(unit, selection: v) { ForEach(r, id: \.self) { Text("\($0) \(unit)").tag($0) } }
            .pickerStyle(.wheel)
    }
}

struct NewWorkoutView: View {
    let session: Session
    @Environment(\.modelContext) private var context
    @State private var title = "New Workout"
    @State private var duplicate = false
    @State private var draft = Draft()
    @State private var items: [Exercise] = []
    @State private var editing: Int?
    @State private var pending: Exercise? // set while asking about rest
    @State private var rest = 60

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
                .font(.system(size: 12, weight: .bold)).tracking(1).foregroundStyle(.secondary)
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
                    }
                    .reorderable() // hold and drag
                }
                .disabled(pending != nil) // an edit now would be overwritten by the pending exercise
                .reorderContainer(for: Exercise.self, isEnabled: editing == nil) { d in
                    withAnimation { items.move(ids: d.sources, before: d.destination.position) }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)

            HStack {
                HoldToExit(tint: .orange, label: "Hold for half a second to discard workout") { session.exit() }
                Spacer()
                Button { duplicate = !session.save(title, items, in: context) } label: { Text("Save").font(.system(size: 17, weight: .semibold)).padding(.horizontal, 28).frame(height: 60) }
                    .buttonStyle(.plain).glassEffect(.regular.tint(Color.orange.opacity(0.26)).interactive(), in: .capsule)
                    .disabled(items.isEmpty || title.trimmingCharacters(in: .whitespaces).isEmpty).opacity(items.isEmpty ? 0.4 : 1)
            }
            .padding(.horizontal, 16).padding(.bottom, 26)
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
        .frame(maxWidth: .infinity).frame(height: 388)
        .card(38)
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
        .frame(maxWidth: .infinity).frame(height: 388)
        .card(38)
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

    private func finish(rest r: Int) {
        guard var exercise = pending else { return }
        exercise.restSecs = r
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
        removeAll { e in ids.contains { $0 == e.id } }
        if case .before(let id) = before, let i = firstIndex(where: { $0.id == id }) {
            insert(contentsOf: moved, at: i)
        } else {
            append(contentsOf: moved)
        }
    }
}
