# YouTube Music iOS

SwiftUI music player for iOS 17 and later.

The app keeps its library and queue on-device and resolves media from Bilibili. It uses AVFoundation for Song and Video mode, with synced lyrics and an on-device audio cache. The app opens in Library. Browse Bilibili favorites or search by song title or video link. Swipe up on the cover for the queue and lyrics.

Each Bilibili video appears once in the library, likes, history, and each playlist. Playback remembers the last part you listened to. Explicit part queues and offline files keep their individual part IDs.

GitHub Actions runs the core playback tests, builds an unsigned IPA and a simulator app, and captures the player, lyrics, queue, and fullscreen video. The workflow publishes the IPA on `master`.

Open ios/App/App.xcodeproj in Xcode. See [player architecture](docs/player-architecture.md) for the app and test entry points. The [feature ledger](docs/FEATURE_LEDGER.md) records removed features and the interactions that remain.

## Account sync

Deploy the updated Worker with its Neon DATABASE_URL before distributing this version. In 播放设置 → 账号, scan the Bilibili QR code once, including when upgrading. Sync is on by default and respects a previous opt-out. The first verified account merges this device's existing library with its cloud data. Signing out saves a separate local profile and opens a guest library.

The Worker verifies SESSDATA over HTTPS and scopes reads and writes to the verified Bilibili UID. Neon stores the library, playlists and covers, likes, favorite markers, history, counts, queue, lyrics, analysis and preferences. Login cookies, device identifiers and downloaded media stay out of the snapshot. The upload limit is 8 MiB. Open the account page to check the result or retry. Legacy global counts have no owner and are never assigned to a new account.
