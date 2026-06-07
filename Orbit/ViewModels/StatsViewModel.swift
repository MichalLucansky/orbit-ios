import Foundation
import Observation
import FactoryKit

/// Read-side mirror of `GameStorageManager` for the Stats tab. Computed
/// helpers turn raw totals into per-game averages.
@Observable
@MainActor
final class StatsViewModel {

    @ObservationIgnored
    @Injected(\.gameStorageManager) private var storage: GameStorageManager

    var highScore: Int { storage.highScore }
    var gamesPlayed: Int { storage.gamesPlayed }
    var totalRingsPassed: Int { storage.totalRingsPassed }
    var bestCombo: Int { storage.bestCombo }

    var avgRingsPerGame: Int {
        guard gamesPlayed > 0 else { return 0 }
        return totalRingsPassed / gamesPlayed
    }

    func resetStats() {
        storage.resetStats()
    }
}
