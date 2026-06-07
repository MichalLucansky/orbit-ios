import SwiftUI
import FactoryKit

@main
struct OrbitApp: App {
    @Injected(\.adManager) private var adManager: AdManager

    init() {
        // Start Google Mobile Ads and preload the first rewarded ad so the
        // "continue after death" prompt is ready by the time the player needs it.
        adManager.start()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}
