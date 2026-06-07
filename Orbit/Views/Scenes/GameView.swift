import SwiftUI
import FactoryKit
import CoreHaptics

struct GameView: View {
    @State private var viewModel = Container.shared.gameViewModel()
    @Injected(.adManager) private var adManager: AdManager

    /// Haptic engine — lightweight tick on pass, medium impact on death.
    @State private var impactGenerator = UIImpactFeedbackGenerator(style: .light)
    @State private var lastHapticScore: Int = -1
    @State private var lastHapticCombo: Int = -1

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
                // Resume if we were paused (e.g. tab switch)
                if viewModel.status == .paused {
                    viewModel.resume()
                }
            }
            .onDisappear {
                // Pause the loop when switching away — prevents CPU burn and
                // off-screen game-over.
                if viewModel.status == .playing {
                    viewModel.pause()
                }
            }
            .onChange(of: geo.size) { _, newSize in
                viewModel.updateWorld(size: newSize)
            }
            .onChange(of: viewModel.justDied) { _, died in
                if died {
                    impactGenerator.impactStyle = .heavy
                    impactGenerator.prepare()
                    impactGenerator.impactOccurred()
                    impactGenerator.impactStyle = .light
                    viewModel.justDied = false
                }
            }
            .onChange(of: viewModel.lastPassedRingId) { _, _ in
                // Light tick on each successful pass
                impactGenerator.prepare()
                impactGenerator.impactOccurred()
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
                    .id(viewModel.score)
                    .transition(.scale.combined(with: .opacity))
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("BEST")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                Text("\(viewModel.highScore)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(.orange)
                if viewModel.combo >= 2 {
                    let multiplier = min(3, 1 + (viewModel.combo - 1) / 5)
                    Text("COMBO x\(viewModel.combo) (\(multiplier)x)")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(multiplier >= 3 ? .yellow : .cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(
                            (multiplier >= 3 ? Color.yellow : Color.cyan).opacity(0.18),
                            in: Capsule()
                        )
                        .id(viewModel.combo)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .animation(.easeInOut(duration: 0.15), value: viewModel.combo)
        .animation(.easeInOut(duration: 0.15), value: viewModel.score)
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
                // Glow behind ring stroke for visual pop.
                context.stroke(
                    path,
                    with: .color(ring.color.opacity(0.25)),
                    style: StrokeStyle(lineWidth: ring.thickness + 8, lineCap: .round)
                )
                context.stroke(
                    path,
                    with: .color(ring.color),
                    style: StrokeStyle(lineWidth: ring.thickness, lineCap: .round)
                )
                // Gap edge highlights — small bright dots at gap boundaries
                // so the player can read the gap even at speed.
                for i in 0..<max(1, ring.gapCount) {
                    let gapCenter = ring.rotation + step * Double(i)
                    for edgeAngle in [gapCenter - half, gapCenter + half] {
                        let edgeX = center.x + cos(edgeAngle) * ring.radius
                        let edgeY = center.y + sin(edgeAngle) * ring.radius
                        let edgeRect = CGRect(
                            x: edgeX - 2, y: edgeY - 2,
                            width: 4, height: 4
                        )
                        context.fill(
                            Path(ellipseIn: edgeRect),
                            with: .color(.white.opacity(0.7))
                        )
                    }
                }
            }

            // Ball — radial gradient with glow halo (matches BallView preview).
            let r = viewModel.ball.radius
            let ballCenter = CGPoint(x: viewModel.ball.x, y: viewModel.ball.y)
            // Outer glow.
            let glowRect = CGRect(
                x: ballCenter.x - r * 2, y: ballCenter.y - r * 2,
                width: r * 4, height: r * 4
            )
            let glowGradient = RadialGradient(
                center: .center,
                startRadius: 0,
                endRadius: r * 2,
                colors: [.white.opacity(0.3), .clear]
            )
            context.fill(Path(ellipseIn: glowRect), with: glowGradient)
            // Inner ball with gradient.
            let ballRect = CGRect(
                x: ballCenter.x - r, y: ballCenter.y - r,
                width: r * 2, height: r * 2
            )
            let ballGradient = RadialGradient(
                center: CGPoint(x: ballRect.midX, y: ballRect.midY),
                startRadius: 0,
                endRadius: r,
                colors: [.white, .white.opacity(0.85)]
            )
            context.fill(Path(ellipseIn: ballRect), with: ballGradient)
            // Bright center highlight.
            let highlightRect = CGRect(
                x: ballCenter.x - r * 0.3, y: ballCenter.y - r * 0.3,
                width: r * 0.6, height: r * 0.6
            )
            context.fill(
                Path(ellipseIn: highlightRect),
                with: .color(.white.opacity(0.9))
            )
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
