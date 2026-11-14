import SwiftUI

extension View {
    /// Opaque grouped-list card, like the Clock app rows.
    func card(_ radius: CGFloat) -> some View {
        background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: radius))
    }

    /// The tall card at the top of the workout and new-workout screens.
    func tallCard() -> some View {
        frame(maxWidth: .infinity).frame(height: 388).card(38)
    }

    /// A list row: the same height and card in each list.
    func rowCard() -> some View {
        frame(height: rowHeight).card(26)
    }

    /// Rows lower in a list are fainter, to a minimum of one half.
    func fade(at position: Int) -> some View {
        opacity(max(0.5, 1 - Double(position) * 0.07))
    }

    /// Small gray line below a title.
    func subtitle() -> some View {
        font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
    }

    /// Small capital heading above a list.
    func sectionLabel() -> some View {
        font(.system(size: 12, weight: .bold)).tracking(1).foregroundStyle(.secondary)
    }

    /// Orange glass capsule, for the main action of a screen.
    func primaryCapsule() -> some View {
        buttonStyle(.plain).glassEffect(.regular.tint(Color.orange.opacity(0.26)).interactive(), in: .capsule)
    }
}

let holdSeconds = 0.5 // hold-to-exit duration
let rowHeight: CGFloat = 72 // each list row
let rowSpacing: CGFloat = 10 // between list rows

struct HoldToExit: View {
    let tint: Color
    let purpose: String
    let action: () -> Void
    @State private var holding = false
    @State private var timer: Task<Void, Never>?

    var body: some View {
        ZStack {
            Ring(filled: holding, tint: tint, lineWidth: 5, animation: holding ? .linear(duration: holdSeconds) : .easeOut(duration: 0.2))
            Image(systemName: "xmark").font(.system(size: 20, weight: .bold)).frame(width: 60, height: 60)
                .glassEffect(.regular, in: .circle)
                .accessibilityLabel("Hold for half a second to \(purpose)") // holdSeconds, in words
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, action) // VoiceOver double-tap sends a tap, not a hold
                .onLongPressGesture(minimumDuration: 60, perform: {}, onPressingChanged: { down in
                    holding = down
                    timer?.cancel()
                    timer = down ? Task {
                        try? await Task.sleep(for: .seconds(holdSeconds)); if !Task.isCancelled {
                            UINotificationFeedbackGenerator().notificationOccurred(.success) // not sensoryFeedback: action() removes this view
                            action()
                        }
                    } : nil
                })
        }
        .frame(width: 68, height: 68)
        .sensoryFeedback(trigger: holding) { _, down in .impact(weight: down ? .medium : .light) } // press, then early release
    }
}

/// A circle line that draws itself clockwise from the top.
struct Ring: View {
    let filled: Bool
    let tint: Color
    let lineWidth: CGFloat
    let animation: Animation

    var body: some View {
        Circle().trim(from: 0, to: filled ? 1 : 0).stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .animation(animation, value: filled)
            .opacity(filled ? 1 : 0) // not animated: hides the round-cap dot while empty
    }
}

/// Title above a detail line, in a list row.
struct RowText: View {
    let title: String
    let detail: String
    var tint = Color.primary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(tint).lineLimit(1)
            Text(detail).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
        }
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
