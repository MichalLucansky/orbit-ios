import SwiftUI

/// Standalone view of the ball — used for previews. The in-game ball is drawn
/// directly inside `GameView`'s `Canvas` so it shares the world transform with
/// the rings.
struct BallView: View {
    var radius: Double = 14

    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [.white, Color(white: 0.85)],
                    center: .init(x: 0.4, y: 0.35),
                    startRadius: 0,
                    endRadius: radius
                )
            )
            .overlay(
                Circle()
                    .stroke(Color.white.opacity(0.4), lineWidth: 1)
            )
            .frame(width: radius * 2, height: radius * 2)
            .shadow(color: .white.opacity(0.4), radius: 6)
    }
}

#Preview {
    ZStack {
        Color.black
        BallView(radius: 18)
    }
}
