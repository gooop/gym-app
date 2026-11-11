import SwiftUI

struct DoneView: View {
    let name: String
    let exit: () -> Void
    @State private var quote = quotes.randomElement() ?? "" // state: chosen one time for each finish
    @State private var badge = CGPoint.zero // center of the check mark: the confetti starts there
    @State private var confetti = true

    var body: some View {
        ZStack {
            VStack(spacing: 10) {
                Image(systemName: "checkmark").font(.system(size: 34, weight: .semibold)).foregroundStyle(Color.orange)
                    .frame(width: 76, height: 76)
                    .background(Color.orange.opacity(0.24), in: .circle)
                    .overlay(Circle().stroke(Color.orange.opacity(0.55)))
                    .onGeometryChange(for: CGPoint.self) { proxy in
                        let frame = proxy.frame(in: .named("done"))
                        return CGPoint(x: frame.midX, y: frame.midY)
                    } action: { badge = $0 }
                    .padding(.bottom, 10)
                Text("Workout complete").font(.system(size: 30, weight: .bold))
                Text(name).font(.system(size: 16)).foregroundStyle(.secondary)
                Text("“\(quote)”").font(.system(size: 16, weight: .medium, design: .rounded)).foregroundStyle(Color.orange)
                    .multilineTextAlignment(.center)
                Button(action: exit) {
                    Text("Back to workouts").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 56)
                }
                .primaryCapsule()
                .padding(.top, 22)
            }
            .padding(.horizontal, 28).padding(.top, 40).padding(.bottom, 28)
            .card(38)
            .padding(.horizontal, 16)
            if confetti {
                Confetti(origin: badge)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity) // the full screen, for the confetti
        .coordinateSpace(.named("done"))
        .task {
            try? await Task.sleep(for: .seconds(confettiSeconds))
            confetti = false // stops the frame timer
        }
    }
}
