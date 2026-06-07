import Testing
import Foundation
import SwiftUI
import FactoryKit
@testable import Orbit

@MainActor
@Suite("GameViewModel")
struct GameViewModelTests {

    /// Wires the Factory container to a fresh GameStorageManager backed by an
    /// isolated UserDefaults suite, so tests don't leak into each other.
    /// `register` replaces the singleton's cached instance.
    private func makeViewModel() -> GameViewModel {
        let suiteName = "orbit-vm-tests-\(UUID().uuidString)"
        let suite = UserDefaults(suiteName: suiteName)!
        Container.shared.gameStorageManager.register {
            GameStorageManager(userDefaults: suite)
        }
        let vm = GameViewModel()
        vm.updateWorld(size: CGSize(width: 390, height: 800))
        return vm
    }

    @Test func startNewGameSeedsRingsAndState() {
        let vm = makeViewModel()
        vm.startNewGame()
        #expect(vm.status == .playing)
        #expect(vm.score == 0)
        #expect(vm.combo == 0)
        #expect(!vm.rings.isEmpty)
    }

    @Test func tickMovesRingsUpward() {
        let vm = makeViewModel()
        vm.startNewGame()
        let before = vm.rings[0].y
        vm.tick(dt: 0.5)
        let after = vm.rings[0].y
        #expect(after < before)
    }

    @Test func tickAdvancesRotationBySpinRate() {
        let vm = makeViewModel()
        vm.startNewGame()
        let ring0 = vm.rings[0]
        let expectedDelta = ring0.spinRate * 0.1
        vm.tick(dt: 0.1)
        let after = vm.rings[0].rotation
        #expect(abs((after - ring0.rotation) - expectedDelta) < 1e-6)
    }

    @Test func manualRotationOverridesSpin() {
        let vm = makeViewModel()
        vm.startNewGame()
        let ring0 = vm.rings[0]
        vm.beginRotate(.cw)
        vm.tick(dt: 0.1)
        let delta = vm.rings[0].rotation - ring0.rotation
        // CW manual rate is +manualRotateSpeed (6.0). Spin rate is around 0.5
        // for pattern 0, so manual should clearly dominate.
        #expect(delta > 0.4)
        vm.endRotate()
    }

    @Test func aligningGapAndForcingPassIncreasesScore() {
        let vm = makeViewModel()
        vm.startNewGame()
        // Take the first ring, force its gap to face the ball (rotation = contact
        // angle), and place it just above ball.y so the next tick crosses it.
        vm.rings[0].rotation = kRingContactAngle
        vm.rings[0].y = vm.ball.y + 1
        // Use a tiny dt and zero spin to keep the gap aligned during the cross.
        vm.rings[0].spinRate = 0
        vm.rotationInput = .none
        // One full tick should move ring up past ball.y.
        vm.tick(dt: 0.5)
        #expect(vm.score >= 1)
        #expect(vm.status == .playing)
    }

    @Test func misalignedGapEndsGame() {
        let vm = makeViewModel()
        vm.startNewGame()
        // Force the gap pointed away from the ball.
        vm.rings[0].rotation = .pi / 2 // gap pointing down — opposite of contact
        vm.rings[0].y = vm.ball.y + 1
        vm.rings[0].spinRate = 0
        vm.tick(dt: 0.5)
        #expect(vm.status == .gameOver)
        #expect(vm.showGameOver)
    }

    @Test func revivePutsPlayerBackIntoPlay() {
        let vm = makeViewModel()
        vm.startNewGame()
        vm.rings[0].rotation = .pi / 2
        vm.rings[0].y = vm.ball.y + 1
        vm.rings[0].spinRate = 0
        vm.tick(dt: 0.5)
        #expect(vm.status == .gameOver)
        #expect(vm.canRevive)
        vm.revive()
        #expect(vm.status == .playing)
        #expect(!vm.canRevive) // already used the only revive
    }
}
