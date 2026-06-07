# CLAUDE.md

This file provides guidance to Claude Code when working with this repository.

## Project

**Orbit** — a hyper-casual one-finger iOS game (SwiftUI, iOS 18+).

**Core mechanic:** A ball falls straight down through a series of rotating rings. Each ring has a colored gap. The player taps left/right side of the screen to rotate the ring so the gap aligns with the ball. If the ball hits a solid part of the ring, game over. Survive as long as possible — rings get faster and more complex over time.

**Why it's addictive:**
- One-tap controls (left = rotate CCW, right = rotate CW)
- Satisfying "just fit through" moments
- Progressive difficulty with speed ramps and multi-gap rings
- Instant restart (no menus between deaths)
- High score persistence with combo multipliers

## Build / Test

The Xcode project is **not** checked in — it is generated from `project.yml` by [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```bash
xcodegen generate
```

```bash
# Build
xcodebuild -scheme Orbit -destination 'platform=iOS Simulator,name=iPhone 16 Pro' build | xcbeautify

# Test
xcodebuild -scheme Orbit -destination 'platform=iOS Simulator,name=iPhone 16 Pro' test | xcbeautify
```

## Architecture

MVVM with [Factory](https://github.com/hmlongco/Factory) (FactoryKit) for DI, `@Observable` for state, Swift Testing for tests.

**Key layers:**
- `Models/GameModels.swift` — `Ring`, `Ball`, `GameState`, `RingPattern`
- `Services/GameStorageManager` — high score, games played, best combo (UserDefaults)
- `ViewModels/GameViewModel` — game loop, collision detection, scoring, difficulty scaling
- `ViewModels/StatsViewModel` — read layer over storage
- `Views/ContentView` — TabView: Play / Stats
- `Views/Scenes/GameView` — main gameplay view with Canvas rendering
- `Views/Scenes/StatsView` — high scores & stats
- `Views/Components/RingView` — rotating ring with gap
- `Views/Components/BallView` — falling ball
- `Services/AdManager` — AdMob integration (banner + rewarded for "continue after death")
- `Views/Components/BannerAdView` — SwiftUI wrapper for AdMob banner

## AdMob Integration

Copy the pattern from Block Blast (`/home/usamma/shared/apps/block-blast-ios/`):
- `AdManager.swift` — SDK init, banner/rewarded ad unit IDs (Google test units)
- `BannerAdView.swift` — UIViewRepresentable wrapper
- `project.yml` — GoogleMobileAds SPM package (v12.0.0+)
- `Info.plist` — `GADApplicationIdentifier` + `SKAdNetworkItems`
- Rewarded ad = "continue after death" (1 per game)
- Banner ad = bottom of game screen

## Conventions

- New source files go under `Orbit/` or `OrbitTests/` — then `xcodegen generate`
- Register DI in `DI/DIContainer.swift` — `@MainActor` + `.singleton` for storage, `.shared` for ViewModels
- Never read/write UserDefaults outside `GameStorageManager`
- Use Canvas for game rendering (not SpriteKit) — keeps it SwiftUI-native
- Game loop via `Task` + `asyncAfter` on a fixed timestep (1/60s)
