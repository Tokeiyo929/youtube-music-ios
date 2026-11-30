# YouTube Music iOS

SwiftUI prototype for the listening surface requested in this project.

The first screen follows the supplied player reference with a Song/Video switch, remote artwork, playback controls, synced lyrics, a queue sheet, and a compact next-up section. The app loads its music catalog from the MyFood Worker Neon endpoint. Media stays outside the IPA. The current seed record points to Bilibili BV1d6Et6WE8E and opens the Bilibili page in the Video mode.

GitHub Actions builds an unsigned device IPA, builds a simulator app, runs smoke screenshots for the listening, video, and lyrics states, and publishes the IPA from master.

Open ios/App/App.xcodeproj in Xcode. The deployment target is iOS 17.

The Neon schema migration is in the MyFood worker at migrations/music_tracks.sql. Set DATABASE_URL for the worker and run the existing db:migrate script before using the catalog endpoint.
