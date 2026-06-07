import SwiftUI

struct GameOverOverlay: View {
    let score: Int
    let bestCombo: Int
    let newHighScore: Bool
    var canWatchAd: Bool = false
    var onWatchAd: () -> Void = {}
    let onPlayAgain: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.65)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                if newHighScore {
                    Text("NEW HIGH SCORE")
                        .font(.title3)
                        .fontWeight(.heavy)
                        .foregroundStyle(LinearGradient(
                            colors: [.orange, .yellow],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .tracking(2)
                        .transition(.scale.combined(with: .opacity))
                }

                VStack(spacing: 8) {
                    Text("GAME OVER")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                        .tracking(2)

                    Text("\(score)")
                        .font(.system(size: 64, weight: .heavy, design: .rounded))
                        .foregroundColor(.cyan)
                }

                HStack(spacing: 32) {
                    VStack(spacing: 2) {
                        Text("BEST COMBO")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text("x\(bestCombo)")
                            .font(.headline)
                            .foregroundColor(.orange)
                    }
                }

                VStack(spacing: 12) {
                    if canWatchAd {
                        Button(action: onWatchAd) {
                            Label("CONTINUE", systemImage: "play.rectangle.fill")
                                .font(.headline)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.green, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .shadow(color: .green.opacity(0.4), radius: 12)
                        .transition(.scale.combined(with: .opacity))
                    }

                    Button(action: onPlayAgain) {
                        Text("PLAY AGAIN")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.cyan, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .shadow(color: .cyan.opacity(0.4), radius: 12)
                }
                .frame(maxWidth: 260)
            }
            .padding(36)
            .background(Color(.systemBackground).opacity(0.92), in: RoundedRectangle(cornerRadius: 24))
            .shadow(radius: 16)
            .padding(.horizontal, 24)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: newHighScore)
    }
}

#Preview {
    GameOverOverlay(
        score: 42,
        bestCombo: 38,
        newHighScore: true,
        canWatchAd: true,
        onWatchAd: {},
        onPlayAgain: {}
    )
    .preferredColorScheme(.dark)
}
