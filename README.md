# YouTube Music iOS

SwiftUI music player for iOS 17 and later.

The app keeps its library and queue on-device and resolves media from Bilibili. It uses AVFoundation for Song and Video mode, with synced lyrics and an on-device audio cache. The app opens in Library. Browse Bilibili favorites or search by song title or video link. Swipe up on the cover for the queue and lyrics.

Each Bilibili video appears once in the library, likes, history, and each playlist. Playback remembers the last part you listened to. Statistics show only the play count and accumulated playback time for each BV ID. Automatic continuation through parts counts as one play. A dash means no measured time is available for an older count. Explicit part queues and offline files keep their individual part IDs.

GitHub Actions runs the core playback tests, builds an unsigned IPA and a simulator app, and captures the player, lyrics, queue, and fullscreen video. The workflow publishes the IPA on `master`.

Open ios/App/App.xcodeproj in Xcode. See [player architecture](docs/player-architecture.md) for the app and test entry points. The [feature ledger](docs/FEATURE_LEDGER.md) records removed features and the interactions that remain.

## Automatic Neon sync

Opening the app and changing saved data trigger synchronization. Bilibili login and logout do not switch the library. The app creates a random key in the iOS Keychain. Devices with the same signing identity, bundle ID and synchronized iCloud Keychain can share that key. A different key creates a separate library. Keep the signing identity and keychain when updating. No database credentials or common access key are embedded in the IPA.

The music API stores only a digest of the key. Neon holds the library, playlists and covers, likes, favorite markers, playback and search history, counts and playback seconds, queue, lyrics, analysis and preferences. Login cookies, device identifiers and downloaded media stay out of the snapshot. The upload limit is 8 MiB. 播放设置 → 账号 shows the last sync result. Network failures retry automatically and conflicts trigger a fresh read and merge.

The Worker initializes the music_libraries table and the songs and playlists views. Run [database/music.sql](database/music.sql) in a transaction after the Worker upgrade to retire empty legacy account tables and add the activity, queue and fields views in pgAdmin. The legacy global count table remains separate for older clients.
