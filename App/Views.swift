import SwiftUI

/// Clock-app palette: system orange for work, system green for rest.
func tone(for step: Step?) -> Color { step?.kind == .rest ? .green : .orange }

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
            }
        }
        .ignoresSafeArea()
    }
}

struct ListView: View {
    let session: Session

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Workouts").font(.system(size: 34, weight: .bold)).tracking(-0.8)
            }
            .padding(.top, 62).padding(.leading, 22).padding(.trailing, 20).padding(.bottom, 14)

            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(Routine.all) { r in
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
                    if session.index == i { session.advance() } // timer may have advanced during the fling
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

                HoldToExit(session: session, tint: t)
                    .padding(.leading, 20).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 30)
                Text("Keep holding to exit").font(.system(size: 13, weight: .semibold)).foregroundStyle(t)
                    .opacity(session.hold > 0.05 ? 1 : 0).padding(.leading, 100)
                    .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 52)

                Button { session.advance() } label: {
                    Image(systemName: session.isLast ? "checkmark" : "arrow.right")
                        .font(.system(size: 28, weight: .semibold)).frame(width: 76, height: 76)
                }
                .accessibilityLabel(session.isLast ? "Finish workout" : "Next")
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(t.opacity(0.30)).interactive(), in: .circle)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, 20).padding(.bottom, 26)
            }
            .animation(.smooth(duration: 0.45), value: session.index)
        }
    }
}

extension AnyTransition {
    static var discard: AnyTransition { .offset(x: -450, y: 40).combined(with: .opacity) }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

struct StageCard: View {
    let step: Step
    let next: Step?
    let remaining: Double
    let tint: Color
    let onSwipe: () -> Void
    @State private var drag = 0.0
    @State private var flung = false // hides the card so the removal transition (always leftward) is not seen after a right fling
    // One linear animation per step (see .id below): smooth, and never retargeted by ticks.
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
    let session: Session
    let tint: Color
    @State private var holding = false

    var body: some View {
        ZStack {
            Circle().trim(from: 0, to: holding ? 1 : 0).stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                .animation(holding ? .linear(duration: holdSeconds) : .easeOut(duration: 0.2), value: holding)
                .opacity(holding ? 1 : 0) // not animated: hides the round-cap dot at rest
            Image(systemName: "xmark").font(.system(size: 20, weight: .bold)).frame(width: 60, height: 60)
                .glassEffect(.regular, in: .circle)
                .accessibilityLabel("Hold for 1.5 seconds to exit workout")
                .accessibilityAddTraits(.isButton)
                .onLongPressGesture(minimumDuration: 60, perform: {}, onPressingChanged: { down in
                    holding = down
                    down ? session.holdStart() : session.holdEnd()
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
