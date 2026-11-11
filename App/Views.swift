import SwiftUI

enum Tone {
    static let teal = Color(red: 54/255, green: 214/255, blue: 190/255)
    static let tealLight = Color(hex: 0x5EEBD2)
    static let amber = Color(hex: 0xFFC15E)
    static let amberFill = Color(red: 1, green: 176/255, blue: 64/255)
    static let peri = Color(hex: 0xA9B8FF)
    static let periFill = Color(red: 128/255, green: 150/255, blue: 1)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// (text/ring colour, ambient fill colour) for the current step.
func tone(for step: Step?) -> (hex: Color, fill: Color) {
    guard let step else { return (Tone.tealLight, Tone.teal) }
    if step.kind == .rest { return (Tone.amber, Tone.amberFill) }
    return step.secs > 0 ? (Tone.tealLight, Tone.teal) : (Tone.peri, Tone.periFill)
}

struct RootView: View {
    let session: Session

    var body: some View {
        let t = tone(for: session.screen == .workout ? session.current : nil)
        ZStack {
            Color(red: 8/255, green: 10/255, blue: 16/255)
            GeometryReader { g in
                Circle().fill(t.fill.opacity(0.42)).frame(width: 360).blur(radius: 70).position(x: 90, y: 120)
                Circle().fill(Tone.periFill.opacity(0.30)).frame(width: 340).blur(radius: 80).position(x: g.size.width - 30, y: 470)
                Circle().fill(t.fill.opacity(0.22)).frame(width: 380).blur(radius: 80).position(x: 70, y: g.size.height - 20)
            }
            .animation(.easeInOut(duration: 0.6), value: session.index)
            .allowsHitTesting(false)

            switch session.screen {
            case .list: ListView(session: session)
            case .workout: WorkoutView(session: session)
            case .done: DoneView(session: session)
            }
        }
        .ignoresSafeArea()
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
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
                Text(routine.preview).font(.system(size: 13)).foregroundStyle(.white.opacity(0.68)).lineLimit(1)
                Text(routine.meta).font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(.white.opacity(0.56))
            }
            Spacer(minLength: 0)
            Image(systemName: "play.fill").font(.system(size: 18)).foregroundStyle(Color(hex: 0x7DF0DB))
                .frame(width: 46, height: 46)
                .background(Tone.teal.opacity(0.22), in: .circle)
                .overlay(Circle().stroke(Tone.teal.opacity(0.5)))
        }
        .padding(.leading, 22).padding(.trailing, 14)
        .frame(maxWidth: .infinity).frame(height: 96)
        .glassEffect(.regular, in: .rect(cornerRadius: 30))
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
                        .font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(.white.opacity(0.62))
                }
                .padding(.horizontal, 22).padding(.top, 60)

                StageCard(step: cur, next: session.steps[safe: session.index + 1], remaining: session.remaining, tint: t.hex, fill: t.fill)
                    .id(session.index)
                    .padding(.horizontal, 16).padding(.top, 128)

                Text(ups.isEmpty ? "LAST STEP" : "UP NEXT")
                    .font(.system(size: 12, weight: .bold)).tracking(1).foregroundStyle(.white.opacity(0.58))
                    .padding(.leading, 24).padding(.top, 534)

                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(ups.enumerated()), id: \.offset) { i, st in
                            UpcomingRow(step: st).opacity(max(0.5, 1 - Double(i) * 0.07))
                        }
                    }
                    .padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 140)
                }
                .scrollIndicators(.hidden)
                .padding(.top, 560)

                HoldToExit(session: session, tint: t.hex)
                    .padding(.leading, 20).frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 30)
                Text("Keep holding to exit").font(.system(size: 13, weight: .semibold)).foregroundStyle(t.hex)
                    .opacity(session.hold > 0.05 ? 1 : 0).padding(.leading, 100)
                    .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 52)

                Button { session.advance() } label: {
                    Image(systemName: session.isLast ? "checkmark" : "arrow.right")
                        .font(.system(size: 28, weight: .semibold)).frame(width: 76, height: 76)
                }
                .accessibilityLabel(session.isLast ? "Finish workout" : "Next")
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(t.fill.opacity(0.30)).interactive(), in: .circle)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, 20).padding(.bottom, 26)
            }
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

struct StageCard: View {
    let step: Step
    let next: Step?
    let remaining: Double
    let tint: Color
    let fill: Color
    // One linear animation per step (see .id below): smooth, and never retargeted by ticks.
    @State private var drained = false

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
                .background(fill.opacity(0.18), in: .capsule)
            Text(step.name).font(.system(size: 28, weight: .bold)).multilineTextAlignment(.center)
            Spacer(minLength: 0)
            if step.secs > 0 {
                ZStack {
                    Circle().stroke(.white.opacity(0.13), lineWidth: 14)
                    Circle().trim(from: 0, to: drained ? 0 : 1)
                        .stroke(tint, style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: Double(step.secs)), value: drained)
                    VStack(spacing: 2) {
                        Text(clock(remaining)).font(.system(size: 68, weight: .light)).monospacedDigit().tracking(-2)
                        Text(step.kind == .rest ? "rest remaining" : "remaining")
                            .font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.62))
                    }
                }
                .frame(width: 232, height: 232).padding(7)
                .accessibilityElement(children: .combine).accessibilityLabel("Time remaining")
            } else {
                VStack(spacing: 0) {
                    Text("\(step.reps)").font(.system(size: 156, weight: .ultraLight)).monospacedDigit().tracking(-6)
                    Text("reps").font(.system(size: 22, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 24)
        .frame(maxWidth: .infinity).frame(height: 388)
        .glassEffect(.regular, in: .rect(cornerRadius: 38))
        .onAppear { drained = true }
    }
}

struct UpcomingRow: View {
    let step: Step

    var body: some View {
        let rest = step.kind == .rest
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(step.name).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                    .foregroundStyle(rest ? Tone.amber : .white)
                Text(rest ? "Recover" : step.setLabel).font(.system(size: 13)).foregroundStyle(.white.opacity(0.62))
            }
            Spacer(minLength: 0)
            Text(step.secs > 0 ? clock(Double(step.secs)) : "×\(step.reps)")
                .font(.system(size: 22, weight: .light)).monospacedDigit()
                .foregroundStyle(rest ? Tone.amber : .white.opacity(0.85))
        }
        .padding(.horizontal, 22).frame(height: 72)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

struct HoldToExit: View {
    let session: Session
    let tint: Color
    @State private var holding = false

    var body: some View {
        ZStack {
            Circle().trim(from: 0, to: holding ? 1 : 0).stroke(tint, lineWidth: 5).rotationEffect(.degrees(-90))
                .animation(holding ? .linear(duration: holdSeconds) : .easeOut(duration: 0.2), value: holding)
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
            Image(systemName: "checkmark").font(.system(size: 34, weight: .semibold)).foregroundStyle(Color(hex: 0x7DF0DB))
                .frame(width: 76, height: 76)
                .background(Tone.teal.opacity(0.24), in: .circle)
                .overlay(Circle().stroke(Tone.teal.opacity(0.55)))
                .padding(.bottom, 10)
            Text("Workout complete").font(.system(size: 30, weight: .bold))
            Text(session.routine?.name ?? "").font(.system(size: 16)).foregroundStyle(.white.opacity(0.7))
            Button { session.exit() } label: {
                Text("Back to workouts").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 56)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.tint(Tone.teal.opacity(0.26)).interactive(), in: .capsule)
            .padding(.top, 22)
        }
        .padding(.horizontal, 28).padding(.top, 40).padding(.bottom, 28)
        .glassEffect(.regular, in: .rect(cornerRadius: 38))
        .padding(.horizontal, 16)
    }
}
