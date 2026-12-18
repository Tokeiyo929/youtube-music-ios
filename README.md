# YouTube Music iOS

SwiftUI music player for iOS 17 and later.

The app keeps its library and queue on-device and resolves media from Bilibili. It uses AVFoundation for Song and Video mode, with synced lyrics and an on-device audio cache. Add tracks from Bilibili search or link a Bilibili favorites folder to a playlist.

GitHub Actions runs the core playback tests, builds an unsigned IPA and a simulator app, and captures the player, lyrics, queue, and fullscreen video. The workflow publishes the IPA on `master`.

Open ios/App/App.xcodeproj in Xcode. See [player architecture](docs/player-architecture.md) for the app and test entry points. The [feature ledger](docs/FEATURE_LEDGER.md) records removed features and the interactions that remain.

To sync local play counts, enter the play count sync passcode and enable playback sync on the device to track. The Worker stores the video ID and the device's cumulative count.
