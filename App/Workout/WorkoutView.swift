import SwiftUI

/// Clock-app palette: system orange for work, system green for rest.
func tone(for step: Step) -> Color {
    step.kind == .rest ? .green : .orange
}

struct WorkoutView: View {
    let session: Session
    let exit: () -> Void

    var body: some View {
        ZStack {
            if session.isDone {
                DoneView(name: session.name, exit: exit)
                    .zIndex(1).transition(.identity) // its flood covers the workout while the workout fades
            } else if let step = session.current {
                let tint = tone(for: step)
                ZStack(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.name).font(.system(size: 28, weight: .bold)).lineLimit(1)
                        Text("Step \(session.index + 1) of \(session.steps.count)")
                            .font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 22).padding(.top, 60)

                    StageCard(step: step, next: session.steps[safe: session.index + 1], remaining: session.remaining, tint: tint) { [shown = session.index] in
                        if session.index == shown { // timer may have advanced during the fling
                            session.advance()
                        }
                    }
                    .id(session.index)
                    .transition(.asymmetric(insertion: .opacity, removal: .discard)) // thrown to the left, slightly down
                    .padding(.horizontal, 16).padding(.top, 128)

                    Text(session.isLast ? "LAST STEP" : "UP NEXT")
                        .sectionLabel()
                        .padding(.leading, 24).padding(.top, 534)

                    ScrollView {
                        LazyVStack(spacing: 10) {
                            // The id is the absolute step number, so rows slide up.
                            ForEach(session.steps.indices.dropFirst(session.index + 1), id: \.self) { number in
                                UpcomingRow(step: session.steps[number]).opacity(max(0.5, 1 - Double(number - session.index - 1) * 0.07))
                                    .transition(.opacity)
                            }
                        }
                        .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 140)
                    }
                    .scrollIndicators(.hidden)
                    .padding(.top, 560)

                    HoldToExit(tint: tint, purpose: "exit workout") { session.stop(); exit() }
                        .padding(.leading, 20).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 30)
                }
                .animation(.smooth(duration: 0.45), value: session.index)
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: session.isDone)
    }
}

extension AnyTransition {
    static var discard: AnyTransition {
        .offset(x: -450, y: 40).combined(with: .opacity)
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
            } else {
                VStack(spacing: 0) {
                    Text("\(step.reps)").font(.system(size: 156, weight: .ultraLight)).monospacedDigit().tracking(-6)
                    Text("reps").font(.system(size: 22, weight: .medium)).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 24)
        .tallCard()
        // One element: a screen reader cannot swipe the card, and the clock text alone reads badly.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(step.name), \(chip)")
        .accessibilityValue(step.secs > 0 ? "\(words(Int(remaining))) remaining" : "\(step.reps) reps")
        .accessibilityAddTraits(step.secs > 0 ? .updatesFrequently : [])
        .accessibilityAction(named: "Next step", onSwipe)
        .offset(x: drag).rotationEffect(.degrees(drag / 40)).opacity(flung ? 0 : 1)
        .gesture(
            DragGesture()
                .onChanged { drag = $0.translation.width }
                .onEnded { value in
                    let end = value.predictedEndTranslation.width
                    guard abs(value.translation.width) > 100 || abs(end) > 250 else {
                        withAnimation(.smooth) { drag = 0 }
                        return
                    }
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred() // not sensoryFeedback: the card is removed after the fling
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
                .accessibilityLabel(step.secs > 0 ? words(step.secs) : "\(step.reps) reps")
                .font(.system(size: 22, weight: .light)).monospacedDigit()
                .foregroundStyle(rest ? Color.green : .primary.opacity(0.85))
        }
        .padding(.horizontal, 22).frame(height: 72)
        .card(26)
        .accessibilityElement(children: .combine)
    }
}
