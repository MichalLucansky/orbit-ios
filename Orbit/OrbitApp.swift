import SwiftUI
import LucanskyAds

@main
struct OrbitApp: App {
    init() {
        // Start Google Mobile Ads and preload the first rewarded ad so the
        // "continue after death" prompt is ready by the time the player needs it.
        AdService.shared.start(config: AdConfig.test)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}
