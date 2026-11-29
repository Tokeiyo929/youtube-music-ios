# YouTube Music iOS

SwiftUI prototype for the listening surface requested in this project.

The first screen includes audio playback, a video mode using VideoPlayer, a synced lyric view with automatic scrolling, a queue sheet, and a compact next-up section. Demo media URLs are public sample assets and can be replaced by a catalog service later.

GitHub Actions builds an unsigned device IPA, builds a simulator app, runs smoke screenshots for the listening, video, and lyrics states, and publishes the IPA from master.

Open ios/App/App.xcodeproj in Xcode. The deployment target is iOS 17.
