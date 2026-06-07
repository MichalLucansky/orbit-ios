import Testing
import Foundation
@testable import Orbit

@MainActor
@Suite("GameStorageManager")
struct GameStorageManagerTests {

    /// Each test gets its own isolated UserDefaults so tests don't leak into
    /// each other or into the device's real defaults.
    private func makeIsolatedDefaults() -> UserDefaults {
        let suite = UserDefaults(suiteName: "orbit-tests-\(UUID().uuidString)")!
        return suite
    }

    @Test func startsAtZero() {
        let storage = GameStorageManager(userDefaults: makeIsolatedDefaults())
        #expect(storage.highScore == 0)
        #expect(storage.gamesPlayed == 0)
        #expect(storage.totalRingsPassed == 0)
        #expect(storage.bestCombo == 0)
    }

    @Test func highScoreOnlyMovesUp() {
        let storage = GameStorageManager(userDefaults: makeIsolatedDefaults())
        storage.updateHighScore(10)
        #expect(storage.highScore == 10)
        storage.updateHighScore(5)
        #expect(storage.highScore == 10)
        storage.updateHighScore(25)
        #expect(storage.highScore == 25)
    }

    @Test func persistsAcrossInstances() {
        let defaults = makeIsolatedDefaults()
        let s1 = GameStorageManager(userDefaults: defaults)
        s1.updateHighScore(42)
        s1.incrementGamesPlayed()
        s1.incrementRingsPassed(7)
        s1.updateBestCombo(15)

        let s2 = GameStorageManager(userDefaults: defaults)
        #expect(s2.highScore == 42)
        #expect(s2.gamesPlayed == 1)
        #expect(s2.totalRingsPassed == 7)
        #expect(s2.bestCombo == 15)
    }

    @Test func resetClearsAll() {
        let storage = GameStorageManager(userDefaults: makeIsolatedDefaults())
        storage.updateHighScore(99)
        storage.incrementGamesPlayed()
        storage.incrementRingsPassed(20)
        storage.updateBestCombo(40)

        storage.resetStats()

        #expect(storage.highScore == 0)
        #expect(storage.gamesPlayed == 0)
        #expect(storage.totalRingsPassed == 0)
        #expect(storage.bestCombo == 0)
    }
}
