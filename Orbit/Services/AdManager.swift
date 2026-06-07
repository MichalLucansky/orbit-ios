import Foundation
import UIKit
import GoogleMobileAds
import Observation

/// Owns the Google Mobile Ads lifecycle for Orbit: starts the SDK, exposes the
/// banner ad unit id, and loads/presents the rewarded "continue after death"
/// ad. All identifiers below are Google's public test units — replace before
/// shipping along with `GADApplicationIdentifier` in Info.plist.
@Observable
@MainActor
final class AdManager: NSObject {
    /// Test banner ad unit (iOS).
    static let bannerAdUnitID = "ca-app-pub-3940256099942544/2934735716"
    /// Test rewarded ad unit (iOS).
    static let rewardedAdUnitID = "ca-app-pub-3940256099942544/1712485313"

    /// True once a rewarded ad has loaded and is ready to present.
    private(set) var isRewardedAdReady = false

    @ObservationIgnored private var rewardedAd: RewardedAd?
    @ObservationIgnored private var isStarted = false

    func start() {
        guard !isStarted else { return }
        isStarted = true
        MobileAds.shared.start { [weak self] _ in
            self?.loadRewardedAd()
        }
    }

    func loadRewardedAd() {
        RewardedAd.load(with: Self.rewardedAdUnitID, request: Request()) { [weak self] ad, error in
            guard let self else { return }
            if let error {
                print("AdManager: failed to load rewarded ad — \(error.localizedDescription)")
                self.rewardedAd = nil
                self.isRewardedAdReady = false
                return
            }
            ad?.fullScreenContentDelegate = self
            self.rewardedAd = ad
            self.isRewardedAdReady = ad != nil
        }
    }

    /// Presents the rewarded ad. `onReward` fires only if the user earns the
    /// reward. The next ad is preloaded automatically when the ad dismisses.
    /// If no ad is ready, the call is a no-op and a fresh load is kicked off.
    func showRewardedAd(onReward: @escaping () -> Void) {
        guard let rewardedAd, let root = Self.rootViewController else {
            loadRewardedAd()
            return
        }
        isRewardedAdReady = false
        rewardedAd.present(from: root) {
            onReward()
        }
    }

    /// The key window's root view controller — used to anchor banners and
    /// present full-screen ads.
    static var rootViewController: UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController
    }
}

// MARK: - FullScreenContentDelegate

extension AdManager: FullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        rewardedAd = nil
        loadRewardedAd()
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        print("AdManager: rewarded ad failed to present — \(error.localizedDescription)")
        rewardedAd = nil
        loadRewardedAd()
    }
}
