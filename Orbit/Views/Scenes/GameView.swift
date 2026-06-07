import SwiftUI
import FactoryKit

struct GameView: View {
    @State private var viewModel = Container.shared.gameViewModel()
    @Injected(\.adManager) private var adManager: AdManager

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Backdrop — deep space gradient.
                LinearGradient(
                    colors: [
                        Color(red: 0.03, green: 0.04, blue: 0.10),
                        Color(red: 0.07, green: 0.05, blue: 0.18),
                        Color(red: 0.02, green: 0.02, blue: 0.08)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                // The playfield itself — Canvas draws rings + ball each frame.
                playfieldCanvas

                // Left/right tap zones drive manual rotation. They cover most of
                // the playfield but stay clear of HUD and banner so taps there
                // don't accidentally rotate.
                tapZones

                // Score / best / combo HUD.
                VStack {
                    headerHUD
                    Spacer()
                    BannerAdView()
                        .frame(width: 320, height: 50)
                        .padding(.bottom, 4)
                }
            }
            .onAppear {
                viewModel.updateWorld(size: geo.size)
                if viewModel.status == .ready {
                    viewModel.startNewGame()
                }
            }
            .onChange(of: geo.size) { _, newSize in
                viewModel.updateWorld(size: newSize)
            }
            .overlay {
                if viewModel.showGameOver {
                    GameOverOverlay(
                        score: viewModel.score,
                        bestCombo: viewModel.bestComboThisGame,
                        newHighScore: viewModel.newHighScore,
                        canWatchAd: viewModel.canRevive && adManager.isRewardedAdReady,
                        onWatchAd: {
                            adManager.showRewardedAd {
                                viewModel.revive()
                            }
                        },
                        onPlayAgain: {
                            viewModel.startNewGame()
                        }
                    )
                    .transition(.opacity)
                }
            }
        }
    }

    // MARK: - HUD

    private var headerHUD: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("SCORE")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                Text("\(viewModel.score)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("BEST")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                Text("\(viewModel.highScore)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(.orange)
                if viewModel.combo >= 3 {
                    Text("COMBO x\(viewModel.combo)")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.cyan.opacity(0.18), in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .animation(.easeInOut(duration: 0.15), value: viewModel.combo)
    }

    // MARK: - Playfield canvas

    private var playfieldCanvas: some View {
        Canvas { context, _ in
            // Faint vertical hint line so the player can visually see the
            // approach corridor the ball falls down.
            var guide = Path()
            guide.move(to: CGPoint(x: viewModel.ball.x, y: 0))
            guide.addLine(to: CGPoint(x: viewModel.ball.x, y: viewModel.worldSize.height))
            context.stroke(
                guide,
                with: .color(.white.opacity(0.04)),
                style: StrokeStyle(lineWidth: 1, dash: [2, 6])
            )

            // Rings — each is a thick stroked arc with one or more gaps.
            for ring in viewModel.rings {
                let center = CGPoint(x: viewModel.ball.x, y: ring.y)
                var path = Path()
                let half = ring.gapSize / 2
                let step = (2 * .pi) / Double(max(1, ring.gapCount))
                for i in 0..<max(1, ring.gapCount) {
                    let gapCenter = ring.rotation + step * Double(i)
                    let solidStart = gapCenter + half
                    let solidEnd = gapCenter + step - half
                    let startPoint = CGPoint(
                        x: center.x + cos(solidStart) * ring.radius,
                        y: center.y + sin(solidStart) * ring.radius
                    )
                    path.move(to: startPoint)
                    path.addArc(
                        center: center,
                        radius: ring.radius,
                        startAngle: .radians(solidStart),
                        endAngle: .radians(solidEnd),
                        clockwise: false
                    )
                }
                context.stroke(
                    path,
                    with: .color(ring.color),
                    style: StrokeStyle(lineWidth: ring.thickness, lineCap: .round)
                )
            }

            // Ball — glowing white circle.
            let r = viewModel.ball.radius
            let ballRect = CGRect(
                x: viewModel.ball.x - r,
                y: viewModel.ball.y - r,
                width: r * 2,
                height: r * 2
            )
            // Soft glow halo.
            let glow = ballRect.insetBy(dx: -r * 0.7, dy: -r * 0.7)
            context.fill(Path(ellipseIn: glow), with: .color(.white.opacity(0.12)))
            context.fill(Path(ellipseIn: ballRect), with: .color(.white))
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: - Tap zones

    private var tapZones: some View {
        HStack(spacing: 0) {
            Color.clear
                .contentShape(Rectangle())
                .gesture(holdGesture(.ccw))
            Color.clear
                .contentShape(Rectangle())
                .gesture(holdGesture(.cw))
        }
        .padding(.top, 80)
        .padding(.bottom, 70)
    }

    private func holdGesture(_ direction: GameViewModel.RotationInput) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                viewModel.beginRotate(direction)
            }
            .onEnded { _ in
                viewModel.endRotate()
            }
    }
}

#Preview {
    GameView()
        .preferredColorScheme(.dark)
}
