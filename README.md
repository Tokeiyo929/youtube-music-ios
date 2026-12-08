# YouTube Music iOS

SwiftUI music player for iOS 17 and later.

The app loads its music catalog from the MyFood Worker and resolves media from Bilibili. It uses AVFoundation for both Song and Video mode, with synced lyrics, a playback queue, and an on-device audio cache.

GitHub Actions runs the core playback tests, builds an unsigned IPA and a simulator app, and captures the player, lyrics, queue, and fullscreen video. The workflow publishes the IPA on `master`.

Open ios/App/App.xcodeproj in Xcode. See [player architecture](docs/player-architecture.md) for the app and test entry points.

The Neon schema migration is in the MyFood worker at `migrations/music_tracks.sql`. Set `DATABASE_URL` for the worker and run its `db:migrate` script before using the catalog endpoint.
