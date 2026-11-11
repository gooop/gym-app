import SwiftUI

struct DoneView: View {
    /// The finish, in sequence: orange floods the screen from the badge, the check mark draws itself,
    /// the flood falls back into the badge, then the badge pops: confetti bursts and the text comes up.
    enum Phase: Comparable, CaseIterable {
        case start, flood, check, land, burst, settled

        /// The time that the phase stays.
        var seconds: Double {
            switch self {
            case .start, .settled: 0
            case .flood: 0.4
            case .check: 0.5
            case .land: 0.3
            case .burst: confettiSeconds
            }
        }
    }

    let name: String
    let exit: () -> Void
    @State private var phase = Phase.start
    @State private var quote = quotes.randomElement() ?? "" // state: chosen one time for each finish
    @State private var badge = CGPoint.zero // center of the check mark: the confetti starts there
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let covered = phase >= .check // the flood hides the workout screen
        let landed = phase >= .land
        let burst = phase >= .burst
        ZStack {
            VStack(spacing: 10) {
                Check().trim(from: 0, to: covered ? 1 : 0)
                    .stroke(burst ? Color.orange : .white, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    .animation(.easeOut(duration: 0.35), value: covered)
                    .frame(width: 32, height: 24)
                    .scaleEffect(burst ? 1 : landed ? 0.8 : 2.6)
                    .frame(width: 76, height: 76)
                    .background {
                        Circle().stroke(Color.orange, lineWidth: 2) // shock wave when the flood lands
                            .scaleEffect(burst ? 6 : 1).opacity(phase == .land ? 1 : 0)
                            .animation(burst ? .easeOut(duration: 0.6) : nil, value: phase)
                        Circle().fill(Color.orange.opacity(burst ? 0.24 : 1))
                            .overlay(Circle().stroke(Color.orange.opacity(0.55)))
                            // 28: larger than the screen. The badge lands a little small, then pops to its size.
                            .scaleEffect(burst ? 1 : landed ? 0.8 : phase == .start ? 0 : 28)
                    }
                    .onGeometryChange(for: CGPoint.self) { proxy in
                        let frame = proxy.frame(in: .named("done"))
                        return CGPoint(x: frame.midX, y: frame.midY)
                    } action: { badge = $0 }
                    .accessibilityHidden(true)
                    .padding(.bottom, 10)
                Text("Workout complete").font(.system(size: 30, weight: .bold)).rises(burst, order: 0)
                Text(name).font(.system(size: 16)).foregroundStyle(.secondary).rises(burst, order: 1)
                Text("“\(quote)”").font(.system(size: 16, weight: .medium, design: .rounded)).foregroundStyle(Color.orange)
                    .multilineTextAlignment(.center).rises(burst, order: 2)
                Button(action: exit) {
                    Text("Back to workouts").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 56)
                }
                .primaryCapsule()
                .padding(.top, 22).rises(burst, order: 3)
            }
            .padding(.horizontal, 28).padding(.top, 40).padding(.bottom, 28)
            // card(38), but not shown until the flood hides the workout screen
            .background(Color(.secondarySystemGroupedBackground).opacity(covered ? 1 : 0), in: .rect(cornerRadius: 38))
            .padding(.horizontal, 16)
            // The badge. 0.8: the move is complete a moment before the next phase starts.
            .animation(burst ? .spring(duration: 0.4, bounce: 0.5) : .easeIn(duration: phase.seconds * 0.8), value: phase)
            if phase == .burst, !reduceMotion {
                Confetti(origin: badge)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity) // the full screen, for the confetti
        .coordinateSpace(.named("done"))
        .sensoryFeedback(trigger: phase) { _, phase in // one for each beat: the flood, the check mark, the burst
            switch phase {
            case .flood: .impact(weight: .heavy)
            case .check: .impact(flexibility: .rigid)
            case .burst: .success
            default: nil
            }
        }
        .task {
            // Reduce Motion goes directly to the end: no flood, no confetti.
            for next in Phase.allCases.dropFirst() where !reduceMotion || next >= .burst {
                phase = next
                try? await Task.sleep(for: .seconds(next.seconds))
            }
        }
    }
}

/// A check mark as one line, so that `trim` can draw it.
struct Check: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.36, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        }
    }
}

private extension View {
    /// Comes up into its position; `order` makes the lines come one after the other.
    func rises(_ shown: Bool, order: Double) -> some View {
        opacity(shown ? 1 : 0).offset(y: shown ? 0 : 18)
            .animation(.spring(duration: 0.5, bounce: 0.35).delay(order * 0.07), value: shown)
    }
}
