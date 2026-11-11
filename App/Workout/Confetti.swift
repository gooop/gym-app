import SwiftUI

let confettiSeconds = 4.5 // from the burst until the last piece is gone

/// One piece of confetti. Its flight is a function of time, so no frame keeps a state.
struct Piece {
    var angle = Double.random(in: -3.5 ... 0.35) // launch direction in radians: up, and a little below level
    var speed = Double.random(in: 300 ... 2000) // launch speed, points for each second
    var fall = Double.random(in: 200 ... 420) // fall speed after the air stops the launch
    var spin = Double.random(in: -9 ... 9)
    var size = Double.random(in: 7 ... 13)
    var color = Color(hue: .random(in: 0 ... 1), saturation: 0.75, brightness: 1)

    /// Distance from the burst point.
    func offset(at time: Double) -> CGSize {
        let reach = (1 - exp(-3 * time)) / 3 // air drag: the launch moves the piece a third of its speed at most
        return CGSize(width: cos(angle) * speed * reach + sin(time * 4 + spin) * 14 * min(time, 1), // sways while it falls
                      height: sin(angle) * speed * reach + fall * (time - reach))
    }
}

/// A burst of confetti from `origin`. It fills the space it gets and does not take touches.
struct Confetti: View {
    let origin: CGPoint
    @State private var pieces = (0 ..< 150).map { _ in Piece() }
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, _ in
                let time = timeline.date.timeIntervalSince(start)
                context.opacity = max(0, min(1, (confettiSeconds - time) * 2)) // fades out in the last half second
                for piece in pieces {
                    var layer = context
                    let offset = piece.offset(at: time)
                    layer.translateBy(x: origin.x + offset.width, y: origin.y + offset.height)
                    layer.rotate(by: .radians(piece.spin * time))
                    layer.scaleBy(x: 1, y: cos(piece.spin * time * 1.7)) // the piece turns over while it falls
                    let shape = CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)
                    layer.fill(Path(roundedRect: shape, cornerRadius: 1.5), with: .color(piece.color))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
