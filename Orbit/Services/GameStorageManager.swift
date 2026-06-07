import Foundation
import Observation

enum UserDefaultsKey: String {
    case highScore = "orbit.highscore"
    case gamesPlayed = "orbit.gamesplayed"
    case totalRingsPassed = "orbit.totalringspassed"
    case bestCombo = "orbit.bestcombo"
}

/// Owns the persistent UserDefaults bag for the game (high score, totals,
/// combo). All UserDefaults reads/writes in the app go through here.
@Observable
@MainActor
final class GameStorageManager {
    private(set) var highScore: Int = 0
    private(set) var gamesPlayed: Int = 0
    private(set) var totalRingsPassed: Int = 0
    private(set) var bestCombo: Int = 0

    @ObservationIgnored private let userDefaults: UserDefaults

    convenience init() {
        self.init(userDefaults: .standard)
    }

    init(userDefaults: UserDefaults) {
        self.userDefaults = userDefaults
        load()
    }

    func updateHighScore(_ score: Int) {
        guard score > highScore else { return }
        highScore = score
        userDefaults.set(highScore, forKey: UserDefaultsKey.highScore.rawValue)
    }

    func incrementGamesPlayed() {
        gamesPlayed += 1
        userDefaults.set(gamesPlayed, forKey: UserDefaultsKey.gamesPlayed.rawValue)
    }

    func incrementRingsPassed(_ count: Int = 1) {
        totalRingsPassed += count
        userDefaults.set(totalRingsPassed, forKey: UserDefaultsKey.totalRingsPassed.rawValue)
    }

    func updateBestCombo(_ combo: Int) {
        guard combo > bestCombo else { return }
        bestCombo = combo
        userDefaults.set(bestCombo, forKey: UserDefaultsKey.bestCombo.rawValue)
    }

    func resetStats() {
        highScore = 0
        gamesPlayed = 0
        totalRingsPassed = 0
        bestCombo = 0
        userDefaults.set(0, forKey: UserDefaultsKey.highScore.rawValue)
        userDefaults.set(0, forKey: UserDefaultsKey.gamesPlayed.rawValue)
        userDefaults.set(0, forKey: UserDefaultsKey.totalRingsPassed.rawValue)
        userDefaults.set(0, forKey: UserDefaultsKey.bestCombo.rawValue)
    }

    private func load() {
        highScore = userDefaults.integer(forKey: UserDefaultsKey.highScore.rawValue)
        gamesPlayed = userDefaults.integer(forKey: UserDefaultsKey.gamesPlayed.rawValue)
        totalRingsPassed = userDefaults.integer(forKey: UserDefaultsKey.totalRingsPassed.rawValue)
        bestCombo = userDefaults.integer(forKey: UserDefaultsKey.bestCombo.rawValue)
    }
}
