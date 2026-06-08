import SwiftUI
import FactoryKit
import AdMobKit

/// A one-shot death explosion anchored at the ball's final position. Identity
/// changes each death so the overlay restarts its animation from zero.
private struct DeathBurst: Identifiable {
    let id = UUID()
    let center: CGPoint
    let radius: Double
}

struct GameView: View {
    @State private var viewModel = Container.shared.gameViewModel()

    /// Haptic engine — lightweight tick on pass, medium impact on death.
    @State private var impactGenerator = UIImpactFeedbackGenerator(style: .light)

    /// Set when the ball dies; drives the animated `DeathBurstView` overlay.
    @State private var deathBurst: DeathBurst?

    /// Gates the game-over panel so it fades in *after* the death burst plays,
    /// rather than instantly dimming over the explosion.
    @State private var showGameOverUI = false

    var body: some View {
        ZStack {
            // Backdrop — deep space gradient, full screen behind everything.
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

            VStack(spacing: 0) {
                // The playfield is its own bounded arena: the Canvas fills (and
                // clips to) this region, so rings can never bleed over the HUD,
                // the banner or the tab bar below.
                GeometryReader { geo in
                    ZStack {
                        playfieldCanvas

                        // Animated death explosion — plays over the playfield at
                        // the ball's final spot, then removes itself.
                        if let burst = deathBurst {
                            DeathBurstView(center: burst.center, radius: burst.radius) {
                                deathBurst = nil
                            }
                            .id(burst.id)
                            .allowsHitTesting(false)
                            .clipped()
                        }

                        // Left/right tap zones drive manual rotation.
                        tapZones

                        // Score / best / combo HUD.
                        VStack {
                            headerHUD
                            Spacer()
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
                    .onChange(of: geo.size) { _, newSize in
                        viewModel.updateWorld(size: newSize)
                    }
                }

                BannerAdView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
        }
        .onDisappear {
            // Pause the loop when switching away — prevents CPU burn and
            // off-screen game-over.
            if viewModel.status == .playing {
                viewModel.pause()
            }
        }
        .onChange(of: viewModel.justDied) { _, died in
            if died {
                let heavy = UIImpactFeedbackGenerator(style: .heavy)
                heavy.prepare()
                heavy.impactOccurred()
                // Spawn the death explosion at the ball's final position.
                deathBurst = DeathBurst(
                    center: CGPoint(x: viewModel.ball.x, y: viewModel.ball.y),
                    radius: viewModel.ball.radius
                )
                viewModel.justDied = false
            }
        }
        .onChange(of: viewModel.lastPassedRingId) { _, _ in
            // Light tick on each successful pass
            impactGenerator.prepare()
            impactGenerator.impactOccurred()
        }
        .onChange(of: viewModel.showGameOver) { _, isOver in
            if isOver {
                // Hold the dimmed panel back until the death burst has played,
                // so the explosion isn't instantly covered by the overlay.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
                    if viewModel.showGameOver {
                        withAnimation(.easeIn(duration: 0.22)) { showGameOverUI = true }
                    }
                }
            } else {
                showGameOverUI = false
            }
        }
        .overlay {
            if showGameOverUI {
                GameOverOverlay(
                    score: viewModel.score,
                    bestCombo: viewModel.bestComboThisGame,
                    newHighScore: viewModel.newHighScore,
                    canWatchAd: viewModel.canRevive && AdService.shared.isRewardedAdReady,
                    onWatchAd: {
                        AdService.shared.showRewardedAd {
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

            // Builds the path tracing a ring's solid arcs. The arc ends sit
            // exactly on the geometric gap boundary; we stroke with `.butt` caps
            // (below) so each end is a clean radial cut. Round caps were the
            // cause of the spiking/flashing at the gap edges — their rounded tip
            // bulges past the endpoint and shimmers under antialiasing as the
            // ring spins. Flat caps remove that artifact completely.
            func solidArcs(for ring: Ring, center: CGPoint) -> Path {
                var path = Path()
                let half = ring.gapSize / 2
                let step = (2 * .pi) / Double(max(1, ring.gapCount))
                for i in 0..<max(1, ring.gapCount) {
                    let gapCenter = ring.rotation + step * Double(i)
                    let solidStart = gapCenter + half
                    let solidEnd = gapCenter + step - half
                    guard solidEnd > solidStart else { continue }
                    path.addArc(
                        center: center,
                        radius: ring.radius,
                        startAngle: .radians(solidStart),
                        endAngle: .radians(solidEnd),
                        clockwise: false
                    )
                }
                return path
            }

            // Rings — each is a thick stroked arc with one or more gaps.
            for ring in viewModel.rings {
                let center = CGPoint(x: viewModel.ball.x, y: ring.y)
                // A passed ring fades from full to clear as the ball sinks from
                // its rim to its centre, so it dissolves cleanly behind the ball
                // instead of dragging its solid trailing arc across it.
                let fade = ring.passed
                    ? max(0, min(1, (ring.y - viewModel.ball.y) / ring.radius))
                    : 1.0
                let half = ring.gapSize / 2
                let step = (2 * .pi) / Double(max(1, ring.gapCount))
                let arcs = solidArcs(for: ring, center: center)
                // Glow behind ring stroke for visual pop.
                context.stroke(
                    arcs,
                    with: .color(ring.color.opacity(0.25 * fade)),
                    style: StrokeStyle(lineWidth: ring.thickness + 8, lineCap: .butt)
                )
                context.stroke(
                    arcs,
                    with: .color(ring.color.opacity(fade)),
                    style: StrokeStyle(lineWidth: ring.thickness, lineCap: .butt)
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
                            with: .color(.white.opacity(0.7 * fade))
                        )
                    }
                }
            }

            // Ball — radial gradient with glow halo (matches BallView preview).
            // On death the ball vanishes and the animated `DeathBurstView`
            // overlay takes over (an expanding shockwave + flying particles), so
            // we stop drawing it here once the round is over.
            guard viewModel.status != .gameOver else { return }
            let r = viewModel.ball.radius
            let ballCenter = CGPoint(x: viewModel.ball.x, y: viewModel.ball.y)
            // Outer glow.
            let glowRect = CGRect(
                x: ballCenter.x - r * 2, y: ballCenter.y - r * 2,
                width: r * 4, height: r * 4
            )
            let glowGradient = GraphicsContext.Shading.radialGradient(
                Gradient(colors: [.white.opacity(0.3), .clear]),
                center: ballCenter,
                startRadius: 0,
                endRadius: r * 2
            )
            context.fill(Path(ellipseIn: glowRect), with: glowGradient)
            // Inner ball with gradient.
            let ballRect = CGRect(
                x: ballCenter.x - r, y: ballCenter.y - r,
                width: r * 2, height: r * 2
            )
            let ballGradient = GraphicsContext.Shading.radialGradient(
                Gradient(colors: [.white, .white.opacity(0.85)]),
                center: CGPoint(x: ballRect.midX, y: ballRect.midY),
                startRadius: 0,
                endRadius: r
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
        .clipped()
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
        .padding(.bottom, 12)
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

// MARK: - Death burst

/// A short, self-driving explosion played where the ball died: the ball flashes
/// outward as a hot core, a shockwave ring expands and fades, and a spray of
/// particles flies out and dims. Runs off a `TimelineView(.animation)` clock so
/// it animates even though the game loop has stopped, then calls `onComplete`
/// to remove itself.
private struct DeathBurstView: View {
    let center: CGPoint
    let radius: Double
    let onComplete: () -> Void

    /// Total length of the effect.
    private let duration: Double = 0.55
    private let particleCount = 12
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            let t = max(0, min(1, elapsed / duration))
            Canvas { context, _ in
                draw(in: context, t: t)
            }
        }
        .onAppear {
            start = Date()
            // Tear down once the animation has run its course.
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                onComplete()
            }
        }
    }

    private func draw(in context: GraphicsContext, t: Double) {
        // Ease-out so everything bursts fast then settles.
        let e = 1 - pow(1 - t, 3)
        let fade = 1 - t

        // Expanding shockwave ring.
        let waveR = radius * (1 + 3.4 * e)
        let waveRect = CGRect(
            x: center.x - waveR, y: center.y - waveR,
            width: waveR * 2, height: waveR * 2
        )
        context.stroke(
            Path(ellipseIn: waveRect),
            with: .color(.white.opacity(0.55 * fade)),
            style: StrokeStyle(lineWidth: max(0.5, 5 * fade))
        )

        // Hot core — the ball blowing apart and vanishing.
        let coreR = radius * (1 + 1.6 * e)
        let coreRect = CGRect(
            x: center.x - coreR, y: center.y - coreR,
            width: coreR * 2, height: coreR * 2
        )
        context.fill(
            Path(ellipseIn: coreRect),
            with: .radialGradient(
                Gradient(colors: [
                    .white.opacity(0.95 * fade),
                    Color(red: 1.0, green: 0.45, blue: 0.2).opacity(0.7 * fade),
                    .clear
                ]),
                center: center,
                startRadius: 0,
                endRadius: coreR
            )
        )

        // Particle spray.
        let dist = radius * (1 + 3.6 * e)
        let pr = max(0.5, radius * 0.3 * fade)
        for k in 0..<particleCount {
            let angle = (Double(k) / Double(particleCount)) * 2 * .pi + 0.25
            let px = center.x + cos(angle) * dist
            let py = center.y + sin(angle) * dist
            context.fill(
                Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)),
                with: .color(.white.opacity(0.9 * fade))
            )
        }
    }
}

#Preview {
    GameView()
        .preferredColorScheme(.dark)
}
