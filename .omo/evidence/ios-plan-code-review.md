# iOS plan code review

## Scope

Read-only review of the current `youtube-music-ios` prototype and the `MyFood/myfood-ios` build/test reference. No implementation changes were made. The `remove-ai-slops` and `programming` skills were not available in this environment, so that perspective check could not be loaded. The available `swiftui-pro` guidance was consulted for data flow, performance, and accessibility.

## CRITICAL

- None found in the existing source review.

## HIGH

- `ios/App/App/YouTubeMusicApp.swift:47-48` uses `$player.isLyricsPresented` and `$player.isQueuePresented` directly on an `@Environment` observable model. The normal SwiftUI observation pattern requires an in-body `@Bindable var player = player` before projected bindings are used. This is a likely compile blocker and must be verified on macOS/Xcode.
- `ios/App/App/YouTubeMusicApp.swift:53` constructs `AVPlayer(url:)` inside the view body. SwiftUI can reevaluate the body on every timer tick, creating a new player and restarting the video. Keep one AVPlayer in the model or state and drive it through a stable view.
- `ios/App/App/YouTubeMusicApp.swift:21-30` advances a timer and a scalar progress value but does not play an audio asset. The requested audio playback is therefore not implemented. A real AVAudioPlayer or persistent AVPlayer with an audio URL is required.
- `ios/App/App/TestHarness.swift` defines `startIfRequested()` but no current app entry point calls it. The `-autoTest` and `-autoSmoke` simulator runner cannot complete until the entry point invokes the harness.

## MEDIUM

- `ios/App/App/YouTubeMusicApp.swift:26,30` derives lyric selection from `progress * lyrics.count` instead of line timestamps. Lyric highlighting and automatic scroll will drift from media playback.
- `ios/App/App/YouTubeMusicApp.swift:14,53-56` toggles audio/video mode without preserving or synchronizing playback time across a persistent player. Switching mode should seek the selected media to the shared current time.
- `.github/workflows` currently has no workflow file. The repository cannot yet build an unsigned IPA or publish simulator smoke artifacts like the MyFood reference workflow.
- `tests/run_simulator_tests.sh` ignores the launched process exit status with `wait "$pid" || true`, so an app crash after writing PASS can be hidden.

## LOW

- `ios/App/App/Info.plist` uses a placeholder bundle identifier and has no audio background mode. Background playback is outside the current screen-only scope, but the identifier must match the simulator runner and release packaging.
- `YouTubeMusicApp.swift` places multiple model and view types in one file. Splitting by feature would improve maintainability, but it is not required for the first prototype.

## Status

`codeQualityStatus`: WATCH

`recommendation`: REQUEST_CHANGES

`blockers`: Implement real audio playback, persist the video player, fix observable bindings, invoke the test harness, and add a GitHub Actions build/smoke workflow before claiming the requested IPA/testing outcome.
