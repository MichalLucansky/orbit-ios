import Foundation
import SwiftUI
import Observation
import FactoryKit

/// Drives a single round of Orbit: owns the ball, the spawned rings, the
/// fixed-timestep game loop, collision detection, scoring/difficulty scaling
/// and the revive flow.
@Observable
@MainActor
final class GameViewModel {

    // MARK: - Configuration

    /// Cap on how many revives ("watch ad to continue") the player can use per
    /// game. One feels generous without trivialising the high score.
    static let maxRevives = 1

    /// Player-driven rotation rate while a side of the screen is held, in
    /// radians per second. This **overrides** the ring's auto-spin rate
    /// (rather than adding to it) so the player has predictable control.
    /// Scales slightly with difficulty to keep reaction windows humanly passable.
    static func manualRotateSpeed(for score: Int) -> Double {
        let pattern = RingPattern.current(for: score)
        return 6.0 + pattern.spinRate * 0.5
    }

    /// Game loop timestep in seconds (60 Hz).
    static let timeStep: Double = 1.0 / 60.0

    // MARK: - Player input

    enum RotationInput: Equatable {
        case none
        case ccw
        case cw
    }

    // MARK: - State

    var status: GameStatus = .ready
    var score: Int = 0
    var combo: Int = 0
    var bestComboThisGame: Int = 0
    var revivesUsed: Int = 0
    var newHighScore: Bool = false
    var showGameOver: Bool = false

    /// Exposed for the view to trigger haptic feedback on pass.
    var lastPassedRingId: UUID? = nil

    /// Exposed for the view to trigger haptic feedback on death.
    var justDied: Bool = false

    var ball: Ball = Ball(x: 0, y: 0, radius: 14)
    var rings: [Ring] = []

    /// Cached size of the play area (set by the view). Rings and ball position
    /// are scaled off this so the game adapts to any device.
    var worldSize: CGSize = .zero

    /// Which side of the screen is currently being held (drives manual ring
    /// rotation). `none` lets rings spin at their built-in `spinRate`.
    var rotationInput: RotationInput = .none

    // MARK: - Internal book-keeping (not observed)

    @ObservationIgnored private var loopTask: Task<Void, Never>?
    @ObservationIgnored private var ringsSpawned: Int = 0
    @ObservationIgnored private var lastTickAt: Date = .init()
    /// Frames remaining after revive where collision is skipped (grace period).
    @ObservationIgnored private var reviveGraceFrames: Int = 0

    // MARK: - Dependencies

    @ObservationIgnored
    @Injected(\.gameStorageManager) private var storage: GameStorageManager

    // MARK: - Computed

    var highScore: Int { storage.highScore }
    var canRevive: Bool { status == .gameOver && revivesUsed < Self.maxRevives }

    // MARK: - Lifecycle

    deinit {
        loopTask?.cancel()
    }

    // MARK: - World sizing

    /// Called by the view when the geometry of the playfield is known/changes.
    /// Updates ball anchor and reseeds rings if the game has not started.
    func updateWorld(size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let widthChanged = abs(size.width - worldSize.width) > 0.5
        worldSize = size
        ball.x = size.width / 2
        ball.y = size.height * 0.28
        ball.radius = max(10, min(18, size.width * 0.035))
        if status == .ready, rings.isEmpty {
            seedInitialRings()
        } else if widthChanged {
            // Width change (e.g. rotation) — rescale ring radii so they still
            // span the playfield consistently.
            let r = ringRadius()
            for i in rings.indices {
                rings[i].radius = r
                rings[i].thickness = max(10, r * 0.16)
            }
        }
    }

    // MARK: - Actions

    func startNewGame() {
        loopTask?.cancel()
        score = 0
        combo = 0
        bestComboThisGame = 0
        revivesUsed = 0
        reviveGraceFrames = 0
        newHighScore = false
        showGameOver = false
        ringsSpawned = 0
        rings.removeAll()
        rotationInput = .none
        if worldSize.width > 0 {
            seedInitialRings()
        }
        status = .playing
        startLoop()
    }

    /// Grants a "bonus life" after the player watches a rewarded ad: clears
    /// any rings already in the danger zone above the ball and resumes play
    /// with combo reset. No-op if not eligible.
    func revive() {
        guard canRevive else { return }
        revivesUsed += 1
        // Clear everything still on screen so the player gets breathing room
        // and reseed with fresh rings entering from the bottom.
        rings.removeAll()
        ringsSpawned = 0
        seedInitialRings()
        combo = 0
        showGameOver = false
        status = .playing
        // Brief invulnerability — skip collision for the first 30 frames
        // so the player has time to react after paying with an ad-watch.
        reviveGraceFrames = 30
        startLoop()
    }

    /// Pauses the game loop when the view disappears (e.g. user switches to
    /// Stats tab). Prevents burning CPU and avoids game-over off-screen.
    func pause() {
        guard status == .playing else { return }
        loopTask?.cancel()
        loopTask = nil
        rotationInput = .none
        status = .paused
    }

    /// Resumes the game loop after a pause.
    func resume() {
        guard status == .paused else { return }
        status = .playing
        startLoop() // re-anchors lastTickAt
    }

    func beginRotate(_ direction: RotationInput) {
        guard status == .playing else { return }
        rotationInput = direction
    }

    func endRotate() {
        rotationInput = .none
    }

    // MARK: - Game loop

    private func startLoop() {
        loopTask?.cancel()
        lastTickAt = Date()
        loopTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 16_666_666)
                guard let self else { return }
                guard self.status == .playing else { continue }
                let now = Date()
                let dt = min(now.timeIntervalSince(self.lastTickAt), 0.05)
                self.lastTickAt = now
                self.tick(dt: dt)
            }
        }
    }

    /// Advances physics, applies rotation, spawns/cleans rings, runs the
    /// collision check. Exposed `internal` so tests can drive deterministic
    /// frames.
    func tick(dt: Double) {
        guard status == .playing else { return }
        let pattern = RingPattern.current(for: score)
        // Apply rotation — manual input overrides auto-spin for predictable control.
        let manualRate: Double
        switch rotationInput {
        case .none: manualRate = 0
        case .ccw:  manualRate = -Self.manualRotateSpeed(for: score)
        case .cw:   manualRate = Self.manualRotateSpeed(for: score)
        }

        for i in rings.indices {
            rings[i].y -= pattern.scrollSpeed * dt
            if manualRate != 0 {
                // Manual input overrides auto-spin
                rings[i].rotation += manualRate * dt
            } else {
                // Auto-spin when not holding
                rings[i].rotation += rings[i].spinRate * dt
            }
        }

        // Spawn new rings while the lowest one has crept too close to the
        // visible area — keeps the column infinite without overspawning.
        while let bottomY = rings.map(\.y).max(),
              bottomY < worldSize.height + ringSpacing() {
            spawnRing(after: bottomY, pattern: pattern)
        }

        // Collision: the ball meets each ring at the ring's *leading edge* — the
        // top of the rising circle — which is the point on the band directly
        // above the ring centre (kRingContactAngle). Deciding here (rather than
        // when the ring centre reaches the ball) keeps the verdict exactly where
        // the ball visually touches the band, so the gap alignment reads true.
        // Skip collision during revive grace period.
        var died = false
        if reviveGraceFrames > 0 {
            reviveGraceFrames -= 1
        } else {
            for i in rings.indices {
                let topEdge = rings[i].y - rings[i].radius
                // The ball must clear the gap by its own width, not just get its
                // centre point inside it — so narrow the gap by the angle the
                // ball subtends at the ring's radius.
                let ballHalfAngle = asin(min(1, ball.radius / rings[i].radius))
                let aligned = rings[i].angleInGap(kRingContactAngle, margin: ballHalfAngle)

                if !rings[i].passed {
                    // Leading edge reaches the ball — credit the pass or die.
                    if topEdge <= ball.y {
                        rings[i].passed = true
                        if aligned {
                            handlePass(ringId: rings[i].id)
                        } else {
                            died = true
                            break
                        }
                    }
                } else {
                    // Already credited, but the band's top arc is still sweeping
                    // past the ball. Keep checking every frame it remains in
                    // contact so a fast-rotating solid arc can't tunnel through
                    // after the leading-edge pass.
                    let contactReach = ball.radius + rings[i].thickness / 2
                    if topEdge >= ball.y - contactReach, !aligned {
                        died = true
                        break
                    }
                }
            }
        }

        if died {
            endGame()
            return
        }

        // Cleanup: a passed ring fades out as the ball sinks from its rim toward
        // its centre; remove it once the centre reaches the ball so the solid
        // trailing arc is gone before it could clip the ball. The second pass is
        // a safety net for anything that climbed well above the ball.
        rings.removeAll { $0.passed && $0.y <= ball.y }
        let cullAbove = ball.y - ringRadius() - 80
        rings.removeAll { $0.y < cullAbove }
    }

    // MARK: - Collision handlers

    private func handlePass(ringId: UUID) {
        combo += 1
        if combo > bestComboThisGame {
            bestComboThisGame = combo
        }
        // Combo multiplier: 1x base, ramps to 3x at 11+ combo
        let multiplier = min(3, 1 + (combo - 1) / 5)
        score += multiplier
        storage.incrementRingsPassed()
        if bestComboThisGame > storage.bestCombo {
            storage.updateBestCombo(bestComboThisGame)
        }
        // Signal the view for haptic feedback — pass the actual ring ID.
        lastPassedRingId = ringId
    }

    private func endGame() {
        loopTask?.cancel()
        loopTask = nil
        rotationInput = .none
        status = .gameOver
        storage.incrementGamesPlayed()
        if score > storage.highScore {
            newHighScore = true
        }
        storage.updateHighScore(score)
        storage.updateBestCombo(bestComboThisGame)
        showGameOver = true
        justDied = true
    }

    // MARK: - Spawning

    /// World-frame radius for newly spawned rings. Scales with playfield width
    /// so the ring fills the screen comfortably without cropping.
    func ringRadius() -> Double {
        max(64, min(worldSize.width * 0.32, 130))
    }

    /// Vertical distance between consecutive ring centres. Kept above `2 *
    /// ringRadius` so stacked rings never visually overlap.
    func ringSpacing() -> Double {
        ringRadius() * 2.3
    }

    private func seedInitialRings() {
        guard worldSize.width > 0 else { return }
        let pattern = RingPattern.current(for: score)
        let radius = ringRadius()
        let spacing = ringSpacing()
        // Start the first ring rising from the bottom edge so the player can see
        // it approach and has a couple of seconds to line up the gap.
        var y = worldSize.height + radius
        for i in 0..<5 {
            let direction: Double = (i % 2 == 0) ? 1 : -1
            let color = pattern.palette[i % pattern.palette.count]
            rings.append(Ring(
                y: y,
                radius: radius,
                thickness: max(10, radius * 0.16),
                rotation: Double.random(in: 0..<(2 * .pi)),
                spinRate: pattern.spinRate * direction,
                gapCount: pattern.gapCount,
                gapSize: pattern.gapSize,
                color: color
            ))
            y += spacing
            ringsSpawned += 1
        }
    }

    private func spawnRing(after bottomY: Double, pattern: RingPattern) {
        let radius = ringRadius()
        let spacing = ringSpacing()
        let newY = bottomY + spacing
        // Alternate spin direction consistently for predictable rhythm.
        let direction: Double = (ringsSpawned % 2 == 0) ? 1 : -1
        let color = pattern.palette[ringsSpawned % pattern.palette.count]
        rings.append(Ring(
            y: newY,
            radius: radius,
            thickness: max(10, radius * 0.16),
            rotation: Double.random(in: 0..<(2 * .pi)),
            spinRate: pattern.spinRate * direction,
            gapCount: pattern.gapCount,
            gapSize: pattern.gapSize,
            color: color
        ))
        ringsSpawned += 1
    }
}
