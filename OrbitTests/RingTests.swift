import Testing
import SwiftUI
@testable import Orbit

@Suite("Ring math")
struct RingTests {

    @Test func angularDistanceCardinals() {
        #expect(angularDistance(0, 0) == 0)
        #expect(abs(angularDistance(.pi / 2, -.pi / 2) - .pi) < 1e-9)
        #expect(abs(angularDistance(.pi, -.pi)) < 1e-9)
        // 30° apart in either rotation direction.
        let thirty: Double = .pi / 6
        #expect(abs(angularDistance(thirty, 0) - thirty) < 1e-9)
        #expect(abs(angularDistance(-thirty, 0) - thirty) < 1e-9)
    }

    @Test func angularDistanceWrapsAround() {
        // 359° and 1° are 2° apart, not 358°.
        let a = -.pi + 0.01
        let b = .pi - 0.01
        let d = angularDistance(a, b)
        #expect(d < 0.05)
    }

    @Test func singleGapAlignedTop() {
        // Gap centered at top (-π/2) covers the contact angle.
        let ring = Ring(y: 0, radius: 100, rotation: -.pi / 2,
                        gapCount: 1, gapSize: .pi * 0.4, color: .cyan)
        #expect(ring.angleInGap(kRingContactAngle))
    }

    @Test func singleGapMissed() {
        // Gap pointing right (rotation 0) — contact angle is straight up, outside.
        let ring = Ring(y: 0, radius: 100, rotation: 0,
                        gapCount: 1, gapSize: .pi * 0.4, color: .cyan)
        #expect(!ring.angleInGap(kRingContactAngle))
    }

    @Test func multiGapAnyGapCounts() {
        // 2 gaps at angles 0 and π relative to rotation. With rotation=π/2, gaps
        // are at π/2 (down) and -π/2 (up). Contact angle -π/2 should pass.
        let ring = Ring(y: 0, radius: 100, rotation: .pi / 2,
                        gapCount: 2, gapSize: .pi * 0.3, color: .cyan)
        #expect(ring.angleInGap(kRingContactAngle))
    }
}

@Suite("Difficulty pattern selection")
struct RingPatternTests {

    @Test func returnsEasiestAtZero() {
        let p = RingPattern.current(for: 0)
        #expect(p.scoreThreshold == 0)
    }

    @Test func climbsAcrossThresholds() {
        // Just below and just at each threshold should pick the lower/higher
        // pattern respectively.
        let mid = RingPattern.current(for: 11)
        let stepUp = RingPattern.current(for: 12)
        #expect(mid.scoreThreshold < stepUp.scoreThreshold)
    }

    @Test func multiGapAppearsLater() {
        let early = RingPattern.current(for: 0)
        let later = RingPattern.current(for: 100)
        #expect(early.gapCount == 1)
        #expect(later.gapCount >= 2)
        #expect(later.scrollSpeed > early.scrollSpeed)
    }
}
