import Foundation
import SwiftUI

// MARK: - Constants

/// Angle (in screen coordinates, y-down) where the ball touches each ring as
/// it passes. Ring is scrolling upward past a stationary ball, so the ball
/// contacts the ring at the ring's "top" — straight up from the ring center.
let kRingContactAngle: Double = -.pi / 2

// MARK: - Game status

enum GameStatus: String, Codable, Sendable {
    case ready
    case playing
    case paused
    case gameOver
}

// MARK: - Ball

struct Ball: Equatable {
    var x: Double
    var y: Double
    var radius: Double
}

// MARK: - Ring

struct Ring: Identifiable, Equatable {
    let id: UUID
    var y: Double
    var radius: Double
    var thickness: Double
    /// Current rotation in radians. Gap centers are derived from this.
    var rotation: Double
    /// Auto-rotation rate, radians per second. Sign chooses direction.
    var spinRate: Double
    /// Number of equally spaced gaps around the ring.
    var gapCount: Int
    /// Angular width of each gap (radians).
    var gapSize: Double
    var color: Color
    /// Set once the ball has been credited for passing this ring so the
    /// collision check does not fire twice.
    var passed: Bool

    init(id: UUID = UUID(),
         y: Double,
         radius: Double,
         thickness: Double = 14,
         rotation: Double = 0,
         spinRate: Double = 0,
         gapCount: Int = 1,
         gapSize: Double = .pi * 0.55,
         color: Color = .cyan,
         passed: Bool = false) {
        self.id = id
        self.y = y
        self.radius = radius
        self.thickness = thickness
        self.rotation = rotation
        self.spinRate = spinRate
        self.gapCount = gapCount
        self.gapSize = gapSize
        self.color = color
        self.passed = passed
    }

    /// Returns true if `angle` falls within any of the ring's gaps in world
    /// coordinates, accounting for the current rotation.
    ///
    /// `margin` narrows every gap by that many radians on each side. Collision
    /// passes the ball's angular half-width here so the ball must *fully* fit
    /// through the gap — otherwise a ball whose centre sits just inside the gap
    /// edge would slip past while its side clearly overlaps the solid arc.
    func angleInGap(_ angle: Double, margin: Double = 0) -> Bool {
        let half = gapSize / 2 - margin
        guard half > 0 else { return false }
        let step = (2 * .pi) / Double(gapCount)
        for i in 0..<gapCount {
            let center = rotation + step * Double(i)
            if angularDistance(angle, center) <= half {
                return true
            }
        }
        return false
    }
}

/// Smallest absolute angular distance between two angles, in [0, π].
func angularDistance(_ a: Double, _ b: Double) -> Double {
    let twoPi = 2 * Double.pi
    var d = (a - b).truncatingRemainder(dividingBy: twoPi)
    if d > .pi { d -= twoPi }
    if d < -.pi { d += twoPi }
    return abs(d)
}

// MARK: - Difficulty patterns

/// A snapshot of difficulty: scroll speed, gap geometry, spin rate. The game
/// picks the highest-threshold pattern whose threshold is ≤ current score.
struct RingPattern: Equatable {
    let scoreThreshold: Int
    let scrollSpeed: Double
    let gapSize: Double
    let gapCount: Int
    let spinRate: Double
    let palette: [Color]

    static let levels: [RingPattern] = [
        RingPattern(scoreThreshold: 0,
                    scrollSpeed: 150,
                    gapSize: .pi * 0.6,
                    gapCount: 1,
                    spinRate: 0.5,
                    palette: [.cyan, .mint, .teal]),
        RingPattern(scoreThreshold: 5,
                    scrollSpeed: 180,
                    gapSize: .pi * 0.5,
                    gapCount: 1,
                    spinRate: 0.9,
                    palette: [.blue, .indigo, .cyan]),
        RingPattern(scoreThreshold: 12,
                    scrollSpeed: 210,
                    gapSize: .pi * 0.42,
                    gapCount: 1,
                    spinRate: 1.2,
                    palette: [.purple, .pink, .indigo]),
        RingPattern(scoreThreshold: 22,
                    scrollSpeed: 245,
                    gapSize: .pi * 0.38,
                    gapCount: 2,
                    spinRate: 1.5,
                    palette: [.orange, .red, .pink]),
        RingPattern(scoreThreshold: 38,
                    scrollSpeed: 280,
                    gapSize: .pi * 0.32,
                    gapCount: 2,
                    spinRate: 1.8,
                    palette: [.red, .orange, .yellow]),
        RingPattern(scoreThreshold: 60,
                    scrollSpeed: 320,
                    gapSize: .pi * 0.28,
                    gapCount: 3,
                    spinRate: 2.2,
                    palette: [.yellow, .orange, .red, .purple])
    ]

    /// Smooth scroll speed and spin rate between tiers so the player never hits
    /// a sudden wall. Gap count and gap size still jump at thresholds (discrete
    /// changes). Clamps to the max tier — never extrapolates.
    static func current(for score: Int) -> RingPattern {
        let lower = levels.first!
        // Find the tier whose threshold is <= score
        var picked = lower
        for level in levels where level.scoreThreshold <= score {
            picked = level
        }
        // If we're at the max tier, return it directly (no extrapolation)
        guard let maxTier = levels.last, picked.scoreThreshold < maxTier.scoreThreshold else {
            return picked
        }
        // Find the next tier for interpolation
        var upper = picked
        for level in levels where level.scoreThreshold > picked.scoreThreshold {
            upper = level
            break
        }
        guard upper.scoreThreshold > picked.scoreThreshold else { return picked }
        let range = Double(upper.scoreThreshold - picked.scoreThreshold)
        let t = Double(score - picked.scoreThreshold) / range
        let lerp: (Double, Double) -> Double = { a, b in a + (b - a) * t }
        return RingPattern(
            scoreThreshold: picked.scoreThreshold,
            scrollSpeed: lerp(picked.scrollSpeed, upper.scrollSpeed),
            gapSize: picked.gapSize,
            gapCount: picked.gapCount,
            spinRate: lerp(picked.spinRate, upper.spinRate),
            palette: picked.palette
        )
    }
}

// MARK: - Game state snapshot

struct GameState: Equatable {
    var status: GameStatus
    var score: Int
    var combo: Int
    var bestComboThisGame: Int
    var revivesUsed: Int

    init(status: GameStatus = .ready,
         score: Int = 0,
         combo: Int = 0,
         bestComboThisGame: Int = 0,
         revivesUsed: Int = 0) {
        self.status = status
        self.score = score
        self.combo = combo
        self.bestComboThisGame = bestComboThisGame
        self.revivesUsed = revivesUsed
    }
}
