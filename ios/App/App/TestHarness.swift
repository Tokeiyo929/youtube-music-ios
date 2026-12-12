import Foundation
import UIKit

enum TestHarness {
    static func startIfRequested(playbackRegression: @escaping @MainActor () async -> Bool, presentLyrics: @escaping () -> Void = {}, openQueue: @escaping () -> Void = {}, scrollHistory: @escaping () -> Void = {}, presentFullscreen: @escaping () -> Void = {}, closeFullscreen: @escaping () -> Void = {}, openFilteredQueue: @escaping () -> Void = {}, openSearch: @escaping () -> Void = {}, enqueueSearchHit: @escaping () -> Void = {}, playSearchHit: @escaping () -> Void = {}, reopenSearch: @escaping () -> Void = {}, presentShare: @escaping () -> Void = {}, presentComments: @escaping () -> Void = {}, quickActionProbe: @escaping () -> Void = {}, dismissTop: @escaping (@escaping () -> Void) -> Void = { _ in }, presentShareCard: @escaping () -> Void = {}, presentLibrary: @escaping () -> Void = {}, restartTrack: @escaping () -> Void = {}, suppressVideo: @escaping () -> Void = {}, removeHistory: @escaping () -> Void = {}, radioSeedProbe: @escaping () -> Void = {}, radioStartProbe: @escaping () -> Void = {}, radioUIProbe: @escaping () -> Void = {}, lyricsImmersiveProbe: @escaping () -> Void = {}, recapProbe: @escaping () -> Void = {}, recapShareProbe: @escaping () -> Void = {}, supermixProbe: @escaping () -> Void = {}, historyPageProbe: @escaping () -> Void = {}, searchHistoryProbe: @escaping () -> Void = {}, historySearchProbe: @escaping () -> Void = {}, historyArtistProbe: @escaping () -> Void = {}, colorSchemeProbe: @escaping () -> Void = {}, ipadPaneSeed: @escaping () -> Void = {}, playlistSelectProbe: @escaping () -> Void = {}, queueUndoProbe: @escaping () -> Void = {}, blockedProbe: @escaping () -> Void = {}, danmakuBlockProbe: @escaping () -> Void = {}, densityProbe: @escaping () -> Void = {}, sizeProbe: @escaping () -> Void = {}, persistProbe: @escaping () -> Void = {}, lyricCardProbe: @escaping () -> Void = {}, offsetProbe: @escaping () -> Void = {}, gravityProbe: @escaping () -> Void = {}, backdropProbe: @escaping () -> Void = {}, abLoopProbe: @escaping () -> Void = {}, clearPlayedProbe: @escaping () -> Void = {}, bufferedBarProbe: @escaping () -> Void = {}, drivingProbe: @escaping () -> Void = {}, nerdStatsProbe: @escaping () -> Void = {}, subtitleProbe: @escaping () -> Void = {}, librarySelectProbe: @escaping () -> Void = {}, multiselectDownloadProbe: @escaping () -> Void = {}, shuffleAllProbe: @escaping () -> Void = {}, dedupeProbe: @escaping () -> Void = {}, listenLaterProbe: @escaping () -> Void = {}, favImportProbe: @escaping () -> Void = {}, likedProbe: @escaping () -> Void = {}, aliasProbe: @escaping () -> Void = {}, coverProbe: @escaping () -> Void = {}, mergeProbe: @escaping () -> Void = {}, pinProbe: @escaping () -> Void = {}, incognitoProbe: @escaping () -> Void = {}, queueSelectProbe: @escaping () -> Void = {}, doubleTapProbe: @escaping () -> Void = {}, m3uProbe: @escaping () -> Void = {}, m3uImportProbe: @escaping () -> Void = {}, favSyncProbe: @escaping () -> Void = {}, artistRadioProbe: @escaping () -> Void = {}, libraryBrowseProbe: @escaping () -> Void = {}, multiSaveProbe: @escaping () -> Void = {}, playlistGroupsProbe: @escaping () -> Void = {}, groupPlaybackProbe: @escaping () -> Void = {}, groupRenameProbe: @escaping () -> Void = {}, groupCollapseProbe: @escaping () -> Void = {}, groupReorderProbe: @escaping () -> Void = {}, descriptionProbe: @escaping () -> Void = {}, brightnessProbe: @escaping () -> Void = {}, volumeProbe: @escaping () -> Void = {}, zoomProbe: @escaping () -> Void = {}, lockProbe: @escaping () -> Void = {}, areaProbe: @escaping () -> Void = {}, adjustProbe: @escaping () -> Void = {}, scrubProbe: @escaping () -> Void = {}, widgetProbe: @escaping () -> Void = {}, linkProbe: @escaping () -> Void = {}, frameProbe: @escaping () -> Void = {}, remainProbe: @escaping () -> Void = {}, tsProbe: @escaping () -> Void = {}, dedupPlaylistProbe: @escaping () -> Void = {}, homeFeedProbe: @escaping () -> Void = {}, playerRadioProbe: @escaping () -> Void = {}, commentLikeProbe: @escaping () -> Void = {}, playlistRadioProbe: @escaping () -> Void = {}, commentPostProbe: @escaping () -> Void = {}, danmakuSendProbe: @escaping () -> Void = {}, danmakuStyleProbe: @escaping () -> Void = {}, followUpProbe: @escaping () -> Void = {}, heatProbe: @escaping () -> Void = {}, queueSortProbe: @escaping () -> Void = {}, resumeRowProbe: @escaping () -> Void = {}, historyBucketProbe: @escaping () -> Void = {}, favFolderPickerProbe: @escaping () -> Void = {}, accountProbe: @escaping () -> Void = {}, shortcutSourceProbe: @escaping () -> Void = {}, playlistSuggestionProbe: @escaping () -> Void = {}, shareDeepLinkProbe: @escaping () -> Void = {}, shareOutboundProbe: @escaping () -> Void = {}, searchDurationProbe: @escaping () -> Void = {}, searchHotProbe: @escaping () -> Void = {}, searchRegionProbe: @escaping () -> Void = {}, seasonSaveProbe: @escaping () -> Void = {}, seasonSectionProbe: @escaping () -> Void = {}, seasonShelfProbe: @escaping () -> Void = {}, searchPopularProbe: @escaping () -> Void = {}, introSkipProbe: @escaping () -> Void = {}, coinProbe: @escaping () -> Void = {}, outroSkipProbe: @escaping () -> Void = {}, tagsProbe: @escaping () -> Void = {}, danmakuListProbe: @escaping () -> Void = {}, descProbe: @escaping () -> Void = {}, voiceSearchProbe: @escaping () -> Void = {}, curatedStationProbe: @escaping () -> Void = {}, cacheQuotaProbe: @escaping () -> Void = {}, localImportProbe: @escaping () -> Void = {}, offsiteBVProbe: @escaping () -> Void = {}, speedDialProbe: @escaping () -> Void = {}, shortCodeProbe: @escaping () -> Void = {}, downloadQualityProbe: @escaping () -> Void = {}, skipSilenceProbe: @escaping () -> Void = {}, bestMatchProbe: @escaping () -> Void = {}, albumProbe: @escaping () -> Void = {}, artistProbe: @escaping () -> Void = {}, seasonProbe: @escaping () -> Void = {}, polishProbe: @escaping () -> Void = {}, aboutZoomProbe: @escaping () -> Void = {}, statsProbe: @escaping () -> Void = {}, queueDurationProbe: @escaping () -> Void = {}, queueJumpProbe: @escaping () -> Void = {}, hapticsToggleProbe: @escaping () -> Void = {}, danmakuSenderProbe: @escaping () -> Void = {}, danmakuMergeProbe: @escaping () -> Void = {}) {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-autoTest") {
            Task { @MainActor in
                let passed = await playbackRegression()
                writeResult(mode: "autotest", passed: passed)
                exit(passed ? 0 : 1)
            }
        } else if arguments.contains("-autoSmoke") {
            // SpringBoard on a freshly booted, slow CI runner can leave the
            // launched app behind the home screen; the marker chain firing
            // then captures the home screen instead of the app (the runner's
            // re-launch activation does not always win the race). Hold the
            // chain until the scene is actually active.
            waitForForeground { runSmokeChain(presentLyrics: presentLyrics, openQueue: openQueue, scrollHistory: scrollHistory, presentFullscreen: presentFullscreen, closeFullscreen: closeFullscreen, openFilteredQueue: openFilteredQueue, openSearch: openSearch, enqueueSearchHit: enqueueSearchHit, playSearchHit: playSearchHit, reopenSearch: reopenSearch, presentShare: presentShare, presentComments: presentComments, quickActionProbe: quickActionProbe, dismissTop: dismissTop, presentShareCard: presentShareCard, presentLibrary: presentLibrary, restartTrack: restartTrack, suppressVideo: suppressVideo, removeHistory: removeHistory, radioSeedProbe: radioSeedProbe, radioStartProbe: radioStartProbe, radioUIProbe: radioUIProbe, lyricsImmersiveProbe: lyricsImmersiveProbe, recapProbe: recapProbe, recapShareProbe: recapShareProbe, supermixProbe: supermixProbe, historyPageProbe: historyPageProbe, searchHistoryProbe: searchHistoryProbe, historySearchProbe: historySearchProbe, historyArtistProbe: historyArtistProbe, colorSchemeProbe: colorSchemeProbe, playlistSelectProbe: playlistSelectProbe, queueUndoProbe: queueUndoProbe, blockedProbe: blockedProbe, danmakuBlockProbe: danmakuBlockProbe, densityProbe: densityProbe, sizeProbe: sizeProbe, persistProbe: persistProbe, lyricCardProbe: lyricCardProbe, offsetProbe: offsetProbe, gravityProbe: gravityProbe, backdropProbe: backdropProbe, abLoopProbe: abLoopProbe, clearPlayedProbe: clearPlayedProbe, bufferedBarProbe: bufferedBarProbe, drivingProbe: drivingProbe, nerdStatsProbe: nerdStatsProbe, subtitleProbe: subtitleProbe, librarySelectProbe: librarySelectProbe, multiselectDownloadProbe: multiselectDownloadProbe, shuffleAllProbe: shuffleAllProbe, dedupeProbe: dedupeProbe, listenLaterProbe: listenLaterProbe, favImportProbe: favImportProbe, likedProbe: likedProbe, aliasProbe: aliasProbe, coverProbe: coverProbe, mergeProbe: mergeProbe, pinProbe: pinProbe, incognitoProbe: incognitoProbe, queueSelectProbe: queueSelectProbe, doubleTapProbe: doubleTapProbe, m3uProbe: m3uProbe, m3uImportProbe: m3uImportProbe, favSyncProbe: favSyncProbe, artistRadioProbe: artistRadioProbe, libraryBrowseProbe: libraryBrowseProbe, multiSaveProbe: multiSaveProbe, playlistGroupsProbe: playlistGroupsProbe, groupPlaybackProbe: groupPlaybackProbe, groupRenameProbe: groupRenameProbe, groupCollapseProbe: groupCollapseProbe, groupReorderProbe: groupReorderProbe, descriptionProbe: descriptionProbe, brightnessProbe: brightnessProbe, volumeProbe: volumeProbe, zoomProbe: zoomProbe, lockProbe: lockProbe, areaProbe: areaProbe, adjustProbe: adjustProbe, scrubProbe: scrubProbe, widgetProbe: widgetProbe, linkProbe: linkProbe, frameProbe: frameProbe, remainProbe: remainProbe, tsProbe: tsProbe, dedupPlaylistProbe: dedupPlaylistProbe, homeFeedProbe: homeFeedProbe, playerRadioProbe: playerRadioProbe, commentLikeProbe: commentLikeProbe, playlistRadioProbe: playlistRadioProbe, commentPostProbe: commentPostProbe, danmakuSendProbe: danmakuSendProbe, danmakuStyleProbe: danmakuStyleProbe, followUpProbe: followUpProbe, heatProbe: heatProbe, queueSortProbe: queueSortProbe, resumeRowProbe: resumeRowProbe, historyBucketProbe: historyBucketProbe, favFolderPickerProbe: favFolderPickerProbe, accountProbe: accountProbe, shortcutSourceProbe: shortcutSourceProbe, playlistSuggestionProbe: playlistSuggestionProbe, shareDeepLinkProbe: shareDeepLinkProbe, shareOutboundProbe: shareOutboundProbe, searchDurationProbe: searchDurationProbe, searchHotProbe: searchHotProbe, searchRegionProbe: searchRegionProbe, seasonSaveProbe: seasonSaveProbe, seasonSectionProbe: seasonSectionProbe, seasonShelfProbe: seasonShelfProbe, searchPopularProbe: searchPopularProbe, introSkipProbe: introSkipProbe, coinProbe: coinProbe, outroSkipProbe: outroSkipProbe, tagsProbe: tagsProbe, danmakuListProbe: danmakuListProbe, descProbe: descProbe, voiceSearchProbe: voiceSearchProbe, curatedStationProbe: curatedStationProbe, cacheQuotaProbe: cacheQuotaProbe, localImportProbe: localImportProbe, offsiteBVProbe: offsiteBVProbe, speedDialProbe: speedDialProbe, shortCodeProbe: shortCodeProbe, downloadQualityProbe: downloadQualityProbe, skipSilenceProbe: skipSilenceProbe, bestMatchProbe: bestMatchProbe, albumProbe: albumProbe, artistProbe: artistProbe, seasonProbe: seasonProbe, polishProbe: polishProbe, aboutZoomProbe: aboutZoomProbe, statsProbe: statsProbe, queueDurationProbe: queueDurationProbe, queueJumpProbe: queueJumpProbe, hapticsToggleProbe: hapticsToggleProbe, danmakuSenderProbe: danmakuSenderProbe, danmakuMergeProbe: danmakuMergeProbe) }
        } else if arguments.contains("-autoIpadShot") {
            // feat 38: the 31-ipad-split evidence lane. The iPad simulator
            // run gates through this dedicated argument so the 30-step
            // iPhone chain is not re-run; the pane renders purely from the
            // regular size class (no presentation to stage), so the lane is
            // just one marker → capture → ack cycle exactly like every
            // smoke step, then the runner's done/result contract closes.
            waitForForeground {
                // The pane's rows must exist before the marker: the seed is
                // synchronous state mutation on this same main queue, so the
                // SwiftUI re-render is committed by the time the runner
                // polls the marker and captures.
                ipadPaneSeed()
                writeMarker(mode: "ipad31", name: "31-ipad-split")
                let device = UIDevice.current
                print("HARNESS ipad31 idiom=\(device.userInterfaceIdiom == .pad ? "pad" : "phone") width=\(Int(UIScreen.main.bounds.width))"); fflush(stdout)
                waitForAck("31-ipad-split", mode: "ipad31") {
                    writeResult(mode: "ipad31")
                    finish()
                }
            }
        }
        #endif
    }

    private static func waitForForeground(retries: Int = 120, then run: @escaping () -> Void) {
        if UIApplication.shared.applicationState == .active || retries <= 0 {
            run()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            waitForForeground(retries: retries - 1, then: run)
        }
    }

    private static func runSmokeChain(presentLyrics: @escaping () -> Void, openQueue: @escaping () -> Void, scrollHistory: @escaping () -> Void, presentFullscreen: @escaping () -> Void, closeFullscreen: @escaping () -> Void, openFilteredQueue: @escaping () -> Void, openSearch: @escaping () -> Void, enqueueSearchHit: @escaping () -> Void, playSearchHit: @escaping () -> Void, reopenSearch: @escaping () -> Void, presentShare: @escaping () -> Void, presentComments: @escaping () -> Void, quickActionProbe: @escaping () -> Void, dismissTop: @escaping (@escaping () -> Void) -> Void, presentShareCard: @escaping () -> Void, presentLibrary: @escaping () -> Void, restartTrack: @escaping () -> Void, suppressVideo: @escaping () -> Void, removeHistory: @escaping () -> Void, radioSeedProbe: @escaping () -> Void, radioStartProbe: @escaping () -> Void, radioUIProbe: @escaping () -> Void, lyricsImmersiveProbe: @escaping () -> Void, recapProbe: @escaping () -> Void, recapShareProbe: @escaping () -> Void, supermixProbe: @escaping () -> Void, historyPageProbe: @escaping () -> Void, searchHistoryProbe: @escaping () -> Void, historySearchProbe: @escaping () -> Void, historyArtistProbe: @escaping () -> Void, colorSchemeProbe: @escaping () -> Void, playlistSelectProbe: @escaping () -> Void, queueUndoProbe: @escaping () -> Void, blockedProbe: @escaping () -> Void, danmakuBlockProbe: @escaping () -> Void, densityProbe: @escaping () -> Void, sizeProbe: @escaping () -> Void, persistProbe: @escaping () -> Void, lyricCardProbe: @escaping () -> Void, offsetProbe: @escaping () -> Void, gravityProbe: @escaping () -> Void, backdropProbe: @escaping () -> Void, abLoopProbe: @escaping () -> Void, clearPlayedProbe: @escaping () -> Void, bufferedBarProbe: @escaping () -> Void, drivingProbe: @escaping () -> Void, nerdStatsProbe: @escaping () -> Void, subtitleProbe: @escaping () -> Void, librarySelectProbe: @escaping () -> Void, multiselectDownloadProbe: @escaping () -> Void, shuffleAllProbe: @escaping () -> Void, dedupeProbe: @escaping () -> Void, listenLaterProbe: @escaping () -> Void, favImportProbe: @escaping () -> Void, likedProbe: @escaping () -> Void, aliasProbe: @escaping () -> Void, coverProbe: @escaping () -> Void, mergeProbe: @escaping () -> Void, pinProbe: @escaping () -> Void, incognitoProbe: @escaping () -> Void, queueSelectProbe: @escaping () -> Void, doubleTapProbe: @escaping () -> Void, m3uProbe: @escaping () -> Void, m3uImportProbe: @escaping () -> Void, favSyncProbe: @escaping () -> Void, artistRadioProbe: @escaping () -> Void, libraryBrowseProbe: @escaping () -> Void, multiSaveProbe: @escaping () -> Void, playlistGroupsProbe: @escaping () -> Void, groupPlaybackProbe: @escaping () -> Void, groupRenameProbe: @escaping () -> Void, groupCollapseProbe: @escaping () -> Void, groupReorderProbe: @escaping () -> Void, descriptionProbe: @escaping () -> Void, brightnessProbe: @escaping () -> Void, volumeProbe: @escaping () -> Void, zoomProbe: @escaping () -> Void, lockProbe: @escaping () -> Void, areaProbe: @escaping () -> Void, adjustProbe: @escaping () -> Void, scrubProbe: @escaping () -> Void, widgetProbe: @escaping () -> Void, linkProbe: @escaping () -> Void, frameProbe: @escaping () -> Void, remainProbe: @escaping () -> Void, tsProbe: @escaping () -> Void, dedupPlaylistProbe: @escaping () -> Void, homeFeedProbe: @escaping () -> Void, playerRadioProbe: @escaping () -> Void, commentLikeProbe: @escaping () -> Void, playlistRadioProbe: @escaping () -> Void, commentPostProbe: @escaping () -> Void, danmakuSendProbe: @escaping () -> Void, danmakuStyleProbe: @escaping () -> Void, followUpProbe: @escaping () -> Void, heatProbe: @escaping () -> Void, queueSortProbe: @escaping () -> Void, resumeRowProbe: @escaping () -> Void, historyBucketProbe: @escaping () -> Void, favFolderPickerProbe: @escaping () -> Void, accountProbe: @escaping () -> Void, shortcutSourceProbe: @escaping () -> Void, playlistSuggestionProbe: @escaping () -> Void, shareDeepLinkProbe: @escaping () -> Void, shareOutboundProbe: @escaping () -> Void, searchDurationProbe: @escaping () -> Void, searchHotProbe: @escaping () -> Void, searchRegionProbe: @escaping () -> Void, seasonSaveProbe: @escaping () -> Void, seasonSectionProbe: @escaping () -> Void, seasonShelfProbe: @escaping () -> Void, searchPopularProbe: @escaping () -> Void, introSkipProbe: @escaping () -> Void, coinProbe: @escaping () -> Void, outroSkipProbe: @escaping () -> Void, tagsProbe: @escaping () -> Void, danmakuListProbe: @escaping () -> Void, descProbe: @escaping () -> Void, voiceSearchProbe: @escaping () -> Void, curatedStationProbe: @escaping () -> Void, cacheQuotaProbe: @escaping () -> Void, localImportProbe: @escaping () -> Void, offsiteBVProbe: @escaping () -> Void, speedDialProbe: @escaping () -> Void, shortCodeProbe: @escaping () -> Void, downloadQualityProbe: @escaping () -> Void, skipSilenceProbe: @escaping () -> Void, bestMatchProbe: @escaping () -> Void, albumProbe: @escaping () -> Void, artistProbe: @escaping () -> Void, seasonProbe: @escaping () -> Void, polishProbe: @escaping () -> Void, aboutZoomProbe: @escaping () -> Void, statsProbe: @escaping () -> Void, queueDurationProbe: @escaping () -> Void, queueJumpProbe: @escaping () -> Void, hapticsToggleProbe: @escaping () -> Void, danmakuSenderProbe: @escaping () -> Void, danmakuMergeProbe: @escaping () -> Void) {
        // Wait for WindowGroup, the first SwiftUI frame AND the async
        // catalog adoption (playurl + catalog load can take a few
        // seconds) before the runner captures, or the listening shot
        // still shows the sample's placeholder artwork.
        // Handshake on the runner's ack files instead of guessing sleeps:
        // the lyrics sheet must not exist while the runner is still
        // re-activating the app for the 01/02 captures, because run 865df98
        // proved a post-presentation re-activation breaks the sheet's
        // composited surface — the probe still reported it presented while
        // the pixels showed the pre-sheet player.
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) {
            writeMarker(mode: "smoke", name: "01-listening")
            waitForAck("01-listening") {
                writeMarker(mode: "smoke", name: "02-video")
                waitForAck("02-video") {
                    // Drive the real UI: open the lyrics sheet only after both
                    // earlier captures are acknowledged, then let the
                    // presentation animation settle before marker 03 — which
                    // the runner captures immediately, with no re-activation.
                    presentLyrics()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        // Late presentation probe: run 46869700868 proved
                        // the sheet was up at +0.3s yet absent from the
                        // capture with the binding never flipping false,
                        // so re-check UIKit at the capture instant to tell
                        // a torn-down presentation from a stale screenshot.
                        logPresentation(stage: "03-capture")
                        writeMarker(mode: "smoke", name: "03-lyrics")
                        waitForAck("03-lyrics") {
                            // Fourth capture covers the queue rows and their
                            // per-track play counts, which no earlier shot
                            // visits. harnessOpenQueue dismisses the lyrics
                            // sheet first (one presentation context), so the
                            // queue is settled ~1.8s after the call — the
                            // runner captures at the marker with no
                            // re-activation, same contract as 03.
                            // Scroll request goes out BEFORE the sheet
                            // exists: the QueueView reads the flag at
                            // onAppear and opens on the 最近播放 block —
                            // no post-presentation state change, which the
                            // stale-surface incidents (865df98) rule out
                            // for sheets. The queue is settled ~1.8s after
                            // the call, and the marker fires with no
                            // re-activation — the same contract as 03.
                            scrollHistory()
                            openQueue()
                            // The queue's onAppear starts the convergent
                            // bottom crawl (up to ~6 passes × 0.4s before
                            // the lazy List fully materializes), so the
                            // capture marker waits 7s — well past a
                            // converged crawl and its anchor refinement.
                            DispatchQueue.main.asyncAfter(deadline: .now() + 7.0) {
                                logPresentation(stage: "04-capture")
                                writeMarker(mode: "smoke", name: "04-queue")
                                // 05 must not start until 04 is actually on
                                // disk: run 47251429287's runner took ~7s
                                // from marker to screenshot, losing the old
                                // fixed 3s gap and capturing the fullscreen
                                // cover in the 04 slot. Same ack handshake
                                // as 01/02/03 — no re-activation involved.
                                waitForAck("04-queue") {
                                    // Fifth capture: the fullscreen cover,
                                    // the only surface the danmaku overlay
                                    // renders on. The queue dismissal and
                                    // cover settle inside the closure, so
                                    // 05 captures immediately at the marker
                                    // — the same contract as 03/04.
                                    presentFullscreen()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                                        logPresentation(stage: "05-capture")
                                        writeMarker(mode: "smoke", name: "05-fullscreen")
                                        // Sixth capture: the queue search's
                                        // version chips. The fullscreen cover
                                        // closes first (the home view's own
                                        // state), then the queue re-presents
                                        // with the filter flag set before the
                                        // sheet exists — the same contract as
                                        // 04, onAppear seeds the query and the
                                        // selected 版本 chip — and the runner
                                        // captures at the marker with no
                                        // re-activation.
                                        waitForAck("05-fullscreen") {
                                            closeFullscreen()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                                openFilteredQueue()
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 7.0) {
                                                    logPresentation(stage: "06-capture")
                                                    writeMarker(mode: "smoke", name: "06-queue-filter")
                                                    // Seventh capture: the direct Bilibili
                                                    // search sheet. The queue closes first
                                                    // (one presentation context), the sheet
                                                    // presents ~1s later, and onAppear seeds
                                                    // the real query — the marker waits 8s,
                                                    // past the wbi nav fetch plus the search
                                                    // roundtrip on a slow runner.
                                                    waitForAck("06-queue-filter") {
                                                        openSearch()
                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) {
                                                            logPresentation(stage: "07-capture")
                                                            writeMarker(mode: "smoke", name: "07-search")
                                                            // The eighth capture proves the
                                                            // search→enqueue chain: the first
                                                            // hit rides the production append
                                                            // path (pagelist cid fetch + queue
                                                            // append), so 8s covers both round
                                                            // trips before the marker freezes
                                                            // the checkmark row.
                                                            // 6s (not 4): the signed leg can
                                                            // stall up to its 10s timeout
                                                            // before the unsigned fallback
                                                            // lands, and the probe must not
                                                            // race a slow park.
                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) {
                                                                enqueueSearchHit()
                                                                // The ninth capture proves the
                                                                // row-tap play: the parked hit
                                                                // rides playSearchResult into
                                                                // play(at:), resolving playurl
                                                                // over the pagelist cid. 8s
                                                                // covers the stream handshake
                                                                // before the marker freezes the
                                                                // live player.
                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) {
                                                                    logPresentation(stage: "08-capture")
                                                                    writeMarker(mode: "smoke", name: "08-enqueue")
                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                                                                        playSearchHit()
                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) {
                                                                            logPresentation(stage: "09-capture")
                                                                            writeMarker(mode: "smoke", name: "09-rowplay")
                                                                            // The tenth capture proves the
                                                                            // now-playing mark: the sheet
                                                                            // reopens with a fresh search
                                                                            // while the hit streams, so the
                                                                            // playing row shows the white
                                                                            // equalizer. 9s covers the
                                                                            // challenge→unsigned fallback.
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                                                                                reopenSearch()
                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 9.0) {
                                                                                    logPresentation(stage: "10-capture")
                                                                                    writeMarker(mode: "smoke", name: "10-nowplaying")
                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                                                                                        // The eleventh capture proves the
                                                                                        // share affordance: the share chip
                                                                                        // is a SwiftUI Menu holding
                                                                                        // ShareLink, and a Menu cannot be
                                                                                        // opened programmatically — so the
                                                                                        // tour presents the same system
                                                                                        // share sheet ShareLink opens, with
                                                                                        // the same bilibili URL, over the
                                                                                        // topmost view controller. 1.5s
                                                                                        // covers the sheet's slide-in; the
                                                                                        // runner captures immediately at the
                                                                                        // marker (no re-activation, same
                                                                                        // contract as 03+ — presenting UI
                                                                                        // under a re-launch tears its
                                                                                        // surface, 865df98).
                                                                                        logPresentation(stage: "11-capture")
                                                                                        presentShare()
                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                                                                            writeMarker(mode: "smoke", name: "11-share")
                                                                                            // The runner owns this timing now: ack-11-share
                                                                                            // appears only after 11-share.png is written, so
                                                                                            // the dismissal cannot outpace a slow capture the
                                                                                            // way the fixed 1.0s sleep did (run 47484157154).
                                                                                            waitForAck("11-share") {
                                                                                                // The twelfth capture proves
                                                                                                // the comment entry: the chip
                                                                                                // is a Button, so the sheet
                                                                                                // opens programmatically —
                                                                                                // no UIKit shim needed. The
                                                                                                // whole presentation stack
                                                                                                // must drain first: the
                                                                                                // comment sheet's binding
                                                                                                // lives on the player
                                                                                                // content, which cannot
                                                                                                // present while the search
                                                                                                // sheet still holds the
                                                                                                // window (run 47486005576:
                                                                                                // dismissing the share top
                                                                                                // left the search sheet up
                                                                                                // and the present was
                                                                                                // silently refused), then
                                                                                                // the SwiftUI comment sheet
                                                                                                // slides in and its first
                                                                                                // reply/main page fetches
                                                                                                // over the network. 3s covers
                                                                                                // the slide-in plus the first
                                                                                                // rows: whatever the fetch
                                                                                                // shows (rows, spinner, or
                                                                                                // the retry row) the capture
                                                                                                // proves the sheet and the
                                                                                                // chip wired it; the console
                                                                                                // COMMENTS lines are the
                                                                                                // fetch verdict, same contract
                                                                                                // as the detail card. No
                                                                                                // re-activation, same
                                                                                                // 03+ contract as 11.
                                                                                                dismissTop {
                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                        logPresentation(stage: "12-capture")
                                                                                                        presentComments()
                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                                                                                                            writeMarker(mode: "smoke", name: "12-comments")
                                                                                                            // Same contract: hold the result gate
                                                                                                            // until 12-comments.png is captured.
                                                                                                            waitForAck("12-comments") {
                                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                                                                                                    // 13 joins them: the quick-action
                                                                                                                    // probe (deliver→notification→route→
                                                                                                                    // sheet) runs in-process over the
                                                                                                                    // same chain a device long-press
                                                                                                                    // triggers. Comments sheet must be
                                                                                                                    // dismissed first — sheet-on-sheet
                                                                                                                    // presentation is invalid.
                                                                                                                    dismissTop {
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                                            logPresentation(stage: "13-pre-probe")
                                                                                                                            quickActionProbe()
                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                                                                                                                                writeMarker(mode: "smoke", name: "13-quickaction")
                                                                                                                                waitForAck("13-quickaction") {
                                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                                                        // 14 joins them: the share-card sheet
                                                                                                                                        // (menu entry's same chain:
                                                                                                                                        // isShareCardPresented → sheet →
                                                                                                                                        // ImageRenderer render → preview +
                                                                                                                                        // ShareLink) slides in over the player.
                                                                                                                                        // The quick-action's search sheet must
                                                                                                                                        // be dismissed first — single presented
                                                                                                                                        // layer, same contract as 12. 1.5s
                                                                                                                                        // covers the slide-in plus the render;
                                                                                                                                        // the artwork was loaded when the track
                                                                                                                                        // started streaming (01's contract), so
                                                                                                                                        // the card shows the real cover. No
                                                                                                                                        // re-activation, same 03+ contract.
                                                                                                                                        dismissTop {
                                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                                                                logPresentation(stage: "14-pre-present")
                                                                                                                                                presentShareCard()
                                                                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                                                                                                                                    writeMarker(mode: "smoke", name: "14-sharecard")
                                                                                                                                                    waitForAck("14-sharecard") {
                                                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                                                                            // 15 joins them: the Songs library sheet
                                                                                                                                                            // (topBar's books.vertical button →
                                                                                                                                                            // isLibraryPresented) slides in over the
                                                                                                                                                            // player. The share-card sheet must be
                                                                                                                                                            // dismissed first — single presented
                                                                                                                                                            // layer, same contract as 12/14. 1.5s
                                                                                                                                                            // covers the slide-in; rows list the full
                                                                                                                                                            // queue under title sort by default.
                                                                                                                                                            dismissTop {
                                                                                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                                                                                    logPresentation(stage: "15-pre-present")
                                                                                                                                                                    presentLibrary()
                                                                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                                                                                                                                                        writeMarker(mode: "smoke", name: "15-library")
                                                                                                                                                                        waitForAck("15-library") {
                                                                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                                                                                                // 16-restart: the playhead is
                                                                                                                                                                                // first pushed to the middle
                                                                                                                                                                                // by the app-side closure, so
                                                                                                                                                                                // the player screenshot shows
                                                                                                                                                                                // the bar visibly back at zero.
                                                                                                                                                                                restartTrack()
                                                                                                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                                                                                                                                                                    writeMarker(mode: "smoke", name: "16-restart")
                                                                                                                                                                                    waitForAck("16-restart") {
                                                                                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                                                                                                            // 17-videotoggle: the
                                                                                                                                                                                            // closure flips the
                                                                                                                                                                                            // video toggle off,
                                                                                                                                                                                            // the didSet applies
                                                                                                                                                                                            // the mount gate in
                                                                                                                                                                                            // place, and the probe
                                                                                                                                                                                            // prints mode/qualityLabel.
                                                                                                                                                                                            // 6s covers the two
                                                                                                                                                                                            // forced re-resolves
                                                                                                                                                                                            // (on then off) before
                                                                                                                                                                                            // the capture freezes
                                                                                                                                                                                            // the audio-only player.
                                                                                                                                                                                            suppressVideo()
                                                                                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                                                                                                                                                                                                writeMarker(mode: "smoke", name: "17-videotoggle")
                                                                                                                                                                                                waitForAck("17-videotoggle") {
                                                                                                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                        // 18-history-remove: the closure
                                                                        // removes the newest history
                                                                        // entry, probes the count and
                                                                        // membership, then restores it
                                                                        // at its original timestamp —
                                                                        // 1s covers the probe's Task
                                                                        // body before the capture
                                                                        // freezes the plain player.
                                                                        removeHistory()
                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                                                                            writeMarker(mode: "smoke", name: "18-history-remove")
                                                                            waitForAck("18-history-remove") {
                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                    // 19-radio-seeds: the
                                                                                    // closure toggles a probe
                                                                                    // seed on (the 曲库电台
                                                                                    // section gains one row),
                                                                                    // then removes it — the
                                                                                    // store lands back on its
                                                                                    // pre-probe shape, so the
                                                                                    // next round starts
                                                                                    // identically. 1s covers
                                                                                    // the probe's Task body
                                                                                    // before the capture
                                                                                    // freezes the plain player.
                                                                                    radioSeedProbe()
                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                                                                                        writeMarker(mode: "smoke", name: "19-radio-seeds")
                                                                                        waitForAck("19-radio-seeds") {
                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                // 20-radio-start: the
                                                                                                // closure seeds the
                                                                                                // probe bvid, runs
                                                                                                // startSearchResultRadio
                                                                                                // (firstCID + related
                                                                                                // fetch + queue takeover
                                                                                                // + radio on), probes
                                                                                                // the queue/radio state,
                                                                                                // then restores net-zero
                                                                                                // (seed out, history at
                                                                                                // its original
                                                                                                // timestamp, radio off).
                                                                                                // 12s covers both network
                                                                                                // legs before the capture
                                                                                                // freezes the plain player.
                                                                                                radioStartProbe()
                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 12) {
                                                                                                    writeMarker(mode: "smoke", name: "20-radio-start")
                                                                                                    waitForAck("20-radio-start") {
                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                            // 21-radio-ui: probe
                                                                                                            // self-driven — the
                                                                                                            // closure turns the
                                                                                                            // radio on (seed +
                                                                                                            // takeover + related),
                                                                                                            // writes the
                                                                                                            // now-21-radio-ui
                                                                                                            // marker itself so the
                                                                                                            // capture freezes the
                                                                                                            // radio-on player with
                                                                                                            // the badge, polls the
                                                                                                            // ack, then restores
                                                                                                            // net-zero inside the
                                                                                                            // probe. 15s is only the
                                                                                                            // outer deadline before
                                                                                                            // the result write.
                                                                                                            radioUIProbe()
                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
                                                                                                                // 22-lyrics-immersive: probe self-driven —
                                                                                                                // plants the drill key, plays the head
                                                                                                                // sample track back (the radio drill left
                                                                                                                // a lyrics-less radio candidate current),
                                                                                                                // presents the lyrics sheet (onAppear
                                                                                                                // consumes it into the immersive mode),
                                                                                                                // writes the now- marker itself so the
                                                                                                                // capture freezes the immersive surface,
                                                                                                                // polls the ack, then clears the key
                                                                                                                // inside the probe. The head-track play
                                                                                                                // carries a stream leg, so 20s is the
                                                                                                                // outer deadline before the result write.
                                                                                                            lyricsImmersiveProbe()
                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                // 23-recap: probe self-driven —
                                                                                                                // seeds the play tally and
                                                                                                                // history from the live queue,
                                                                                                                // presents the recap sheet,
                                                                                                                // writes the now- marker itself
                                                                                                                // so the capture freezes the
                                                                                                                // seeded sheet, polls the ack,
                                                                                                                // then restores both stores
                                                                                                                // inside the probe. No network
                                                                                                                // legs run in the probe, so 20s
                                                                                                                // is the outer deadline before
                                                                                                                // the result write.
                                                                                                                recapProbe()
                                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                    // 24-recap-share: probe self-driven —
                                                                                                                    // re-seeds the recap data, presents
                                                                                                                    // the recap sheet, then its own
                                                                                                                    // share-card entry over it, writes
                                                                                                                    // the now- marker itself so the
                                                                                                                    // capture freezes the rendered
                                                                                                                    // share card, polls the ack, then
                                                                                                                    // dismisses both sheets and
                                                                                                                    // restores net-zero inside the
                                                                                                                    // probe. No network legs run here,
                                                                                                                    // so 20s is the outer deadline
                                                                                                                    // before the result write.
                                                                                                                    recapShareProbe()
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                        // 25-supermix: probe self-driven —
                                                                                                                        // seeds a like + a play tally from
                                                                                                                        // the live queue, opens the search
                                                                                                                        // sheet whose empty-query head shows
                                                                                                                        // the SupermixRow, writes the now-
                                                                                                                        // marker itself so the capture
                                                                                                                        // freezes the seeded row, polls the
                                                                                                                        // ack, then restores the like + tally
                                                                                                                        // net-zero inside the probe. No
                                                                                                                        // network legs run here, so 20s is
                                                                                                                        // the outer deadline before the
                                                                                                                        // result write.
                                                                                                                        supermixProbe()
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                            // 26-history-page: probe self-driven —
                                                                                                                            // seeds the play-history store with
                                                                                                                            // forged bucket timestamps from the
                                                                                                                            // live queue, presents the library
                                                                                                                            // sheet then the History page over
                                                                                                                            // it, writes the now- marker itself
                                                                                                                            // so the capture freezes the seeded
                                                                                                                            // page, polls the ack, then
                                                                                                                            // dismisses in presentation order
                                                                                                                            // and restores the store net-zero
                                                                                                                            // inside the probe. No network legs
                                                                                                                            // run here, so 20s is the outer
                                                                                                                            // deadline before the result write.
                                                                                                                            historyPageProbe()
                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                                // 27-search-history: probe self-driven —
                                                                                                                                // saves two recent-search terms into
                                                                                                                                // the store the search sheets read at
                                                                                                                                // init, presents the search sheet whose
                                                                                                                                // empty-query head freezes the 最近搜索
                                                                                                                                // rows with their per-row ✕ (feature
                                                                                                                                // 31), polls the ack, then closes the
                                                                                                                                // sheet and restores the store net-zero
                                                                                                                                // from the saved pre-state. No network
                                                                                                                                // legs run here, so 20s is the outer
                                                                                                                                // deadline before the result write.
                                                                                                                            searchHistoryProbe()
                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                                // 28-history-search: probe self-driven —
                                                                                                                                // arms the query the History page's
                                                                                                                                // onAppear reads (the 06-queue-filter
                                                                                                                                // pattern), presents the page seeded
                                                                                                                                // like 26, and the capture freezes
                                                                                                                                // YTM's flat 结果 list instead of the
                                                                                                                                // bucketed mode. No network legs run
                                                                                                                                // here, so 20s is the outer deadline
                                                                                                                                // before the result write.
                                                                                                                                historySearchProbe()
                                                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                                    // 29-history-artist: probe self-driven —
                                                                                                                                    // arms the History page's onAppear query
                                                                                                                                    // with a queue row's artist (the same
                                                                                                                                    // 06-queue-filter pattern), so the capture
                                                                                                                                    // freezes the artist-only 结果 row (feature
                                                                                                                                    // 33). No network legs run here, so 20s is
                                                                                                                                    // the outer deadline before the result
                                                                                                                                    // write.
                                                                                                                                    historyArtistProbe()
                                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                                        // 30-scheme: probe self-driven — saves the
                                                                                                                                        // pre-state tag, flips the store to 浅色 so
                                                                                                                                        // every mounted root re-tints through
                                                                                                                                        // @AppStorage (feature 34), and the capture
                                                                                                                                        // freezes the light-mode player. No network
                                                                                                                                        // legs run here, so 20s is the outer deadline
                                                                                                                                        // before the result write.
                                                                                                                                        colorSchemeProbe()
                                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
                                                                                                                                            // 31-playlist-select: probe self-driven —
                                                                                                                                            // seeds a playlist from the live queue, the
                                                                                                                                            // harness sheet presents PlaylistDetailView,
                                                                                                                                            // and the drill key lands it straight in 多选
                                                                                                                                            // with two rows checked (feature 40), so the
                                                                                                                                            // capture freezes the checkmarks + batch pills.
                                                                                                                                            // No network legs run here, so 20s is the outer
                                                                                                                                            // deadline before the result write.
                                                                                                                                            // 33-block-artist (feature 42) rides a fourth
                                                                                                                                            // tail window 3s after 32's probe starts: the
                                                                                                                                            // queue sheet stays presented with two rows
                                                                                                                                            // wearing the person.slash badge.
                                                                                                                                            playlistSelectProbe()
                                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                                                queueUndoProbe()
                                                                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                                                    blockedProbe()
                                                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                                                            // 34-danmaku-block rides the next tail window, 3s after
                                                                                                                                                            // 33's probe starts: the fullscreen video keeps the danmaku
                                                                                                                                                            // overlay up with the seeded DM01/DM02 comments filtered out
                                                                                                                                                            // of the six t=0 lanes. No network legs run here, so the
                                                                                                                                                            // window must cover all three serialized probes end-to-end
                                                                                                                                                            // (~35s) plus the result write.
                                                                                                                                                            danmakuBlockProbe()
                                                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                                                                // 35-danmaku-density rides the sixth tail window, 3s after 34's
                                                                                                                                                                // probe starts: the drawer's density channel is armed to 3 before
                                                                                                                                                                // the fullscreen video presents, so the six-lane t=0 seed freezes
                                                                                                                                                                // with only its earliest three comments rendered. No network legs
                                                                                                                                                                // run here, and the probe waits for 34's ack before arming, so the
                                                                                                                                                                // window only needs its own ~35s plus the result write.
                                                                                                densityProbe()
                                                                                                                                                            }
                                                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                                                                // 36-danmaku-size rides the seventh tail window, 3s after 35's
                                                                                                                                                                // probe starts: the 字号 channel is armed to 1.4 before the
                                                                                                                                                                // fullscreen video presents, so the t=0 seed freezes with its
                                                                                                                                                                // comment glyphs rendered at 大 (21pt). No network legs run
                                                                                                                                                                // here, and the probe waits for 35's ack before arming, so the
                                                                                                                                                                // window only needs its own ~35s plus the result write.
                                                                                                sizeProbe()
                                                                                                                                                            }
                                                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                                                                    // 37-danmaku-persist rides the eighth tail window, 3s after 36's
                                                                                                                                                                    // probe starts: the model's persisted setters arm opacity 0.5 (淡)
                                                                                                                                                                    // and speed 0.75 (慢速) before the fullscreen video presents, and
                                                                                                                                                                    // the drawer-open drill key makes its onAppear present the
                                                                                                                                                                    // settings drawer, so the capture freezes the highlighted chips.
                                                                                                                                                                    // No network legs run here, and the probe waits for 36's ack
                                                                                                                                                                    // before arming, so the window only needs its own ~35s plus the
                                                                                                                                                                    // result write.
                                                                                                    persistProbe()
                                                                                                                                                            }
                                                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                                                                // 38-lyric-card rides the ninth tail window, 3s after 37's
                                                                                                                                                                // probe starts: the sample head re-syncs (its built-in LRC
                                                                                                                                                                // keeps the lyrics sheet meaningful), the lyrics sheet
                                                                                                                                                                // presents, and the card sheet renders the ImageRenderer
                                                                                                                                                                // share card over it — the capture freezes the rendered
                                                                                                                                                                // card. No network legs run here, and the probe waits for
                                                                                                                                                                // 37's ack before arming, so the window only needs its own
                                                                                                                                                                // ~40s plus the result write.
                                                                                                lyricCardProbe()
                                                                                            }
                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                // 48-danmaku-offset rides the tenth tail window, 3s after 38's
                                                                                                // probe starts: the model's persisted 校时 setter arms a +3s
                                                                                                // timeline offset before the fullscreen video presents, so the
                                                                                                // t=0 seed's lanes sit empty at the buffered clock while the
                                                                                                // drawer-open drill key freezes the highlighted +3s chip over
                                                                                                // them. No network legs run here, and the probe waits for 38's
                                                                                                // ack before arming, so the window only needs its own ~35s plus
                                                                                                // the result write.
                                                                                                offsetProbe()
                                                                                            }
                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                                                                                                // 49-video-gravity rides the eleventh tail window, 3s after 48's
                                                                                                // probe starts: the model's persisted 画面比例 setter arms the
                                                                                                // fill mode before the fullscreen video presents, so the capture
                                                                                                // freezes the highlighted 裁切填充 chip over the full-bleed
                                                                                                // picture (the default fit letterboxes black bars instead).
                                                                                                // No network legs run here, and the probe waits for 48's ack
                                                                                                // before arming, so the window only needs its own ~35s plus
                                                                                                // the result write.
                                                                                                gravityProbe()
                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                    // 50-backdrop rides the twelfth tail window, 3s after 49's
                                                                                                    // probe starts: the model's persisted dominant-backdrop
                                                                                                    // setter arms the saturated #ff6633 tint so the player
                                                                                                    // column's gradient freezes fully tinted (the brand-maroon
                                                                                                    // default is the pixel contrast). No presentation layer
                                                                                                    // changes and no network legs run here, and the probe
                                                                                                    // waits for 49's ack before arming, so the window only
                                                                                                    // needs its own ~35s plus the result write.
                                                                                                    backdropProbe()
                                                                                                }
                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                    // 51-abloop rides the thirteenth tail window, 3s after
                                                                                                    // 50's probe starts: the model's A-B setter walks the
                                                                                                    // chip's real two-step arming path (A at 0.25, then B
                                                                                                    // at 0.75) and the fullscreen cover freezes the armed
                                                                                                    // chip — filled white reading A-B 25-75% next to the
                                                                                                    // 画面 chip — while the tick gate underneath is
                                                                                                    // core-pinned. The restore clears the session-only
                                                                                                    // window and closes the cover, and the probe waits for
                                                                                                    // 50's ack before arming, so the window only needs its
                                                                                                    // own ~35s plus the result write.
                                                                                                    abLoopProbe()
                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                        // 52-clear-played rides the fourteenth tail
                                                                                                        // window, 3s after 51's probe starts: the
                                                                                                        // probe snapshots the queue, seeds five
                                                                                                        // rows with the cursor parked on row 2,
                                                                                                        // runs the model's clearPlayed() and the
                                                                                                        // queue sheet freezes the post-trim list —
                                                                                                        // three rows with the cursor on the former
                                                                                                        // row 2 and the toolbar's new 清除已播
                                                                                                        // button — while the trim math underneath
                                                                                                        // is core-pinned. The restore writes the
                                                                                                        // captured Any? pre-state back untouched,
                                                                                                        // and the probe waits for 51's ack before
                                                                                                        // touching the queue, so the window only
                                                                                                        // needs its own ~35s plus the result write.
                                                                                                        clearPlayedProbe()
                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                            // 53-buffered-bar rides the fifteenth
                                                                                                            // tail window, 3s after 52's probe
                                                                                                            // starts: the probe plants the sample
                                                                                                            // bvid as a search hit and plays it
                                                                                                            // through the production
                                                                                                            // playSearchResult chain, polling
                                                                                                            // loadedTimeRanges until
                                                                                                            // bufferedProgress is nonzero (~20s
                                                                                                            // cap), then freezes the full-screen
                                                                                                            // cover with the ScrubSlider's new
                                                                                                            // buffered bar. It waits for 52's ack
                                                                                                            // before touching state, and the result
                                                                                                            // write follows the probe's own restore
                                                                                                            // (the network leg is the same chain
                                                                                                            // smoke 09 rides) instead of a timer.
                                                                                                            bufferedBarProbe()
                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                // 55-driving rides the sixteenth
                                                                                                                // tail window, 3s after 53's
                                                                                                                // probe starts: the probe waits
                                                                                                                // for 53's ack, presents the
                                                                                                                // always-dark driving layer (the
                                                                                                                // menu item's fullScreenCover —
                                                                                                                // no network leg), freezes its
                                                                                                                // huge-control surface at the
                                                                                                                // marker and restores the base
                                                                                                                // player after the ack. The
                                                                                                                // single finalizer rides this
                                                                                                                // probe's own completion, so
                                                                                                                // done.txt lands only after the
                                                                                                                // last marker is captured.
                                                                                                                drivingProbe()
                                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                    // 56-nerdstats rides the seventeenth tail window, 3s
                                                                                                                    // after 55's probe starts: the probe waits for 55's
                                                                                                                    // ack, presents the stats-for-nerds sheet (the menu
                                                                                                                    // item's own sheet — no network leg), freezes the
                                                                                                                    // diagnostic rows at the marker and closes the sheet
                                                                                                                    // after the ack.
                                                                                                                    nerdStatsProbe()
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 57-captions rides the eighteenth tail window, 3s
                                                                                                                        // after 56's probe starts: the probe waits for 56's
                                                                                                                        // ack, arms the persisted subtitle switch + seeds
                                                                                                                        // ASCII cues every 2.5s (the sample archive's real
                                                                                                                        // CC list is empty — no network leg), freezes the
                                                                                                                        // bottom scrim caption at the marker and clears the
                                                                                                                        // seed after the ack. The single finalizer moved to
                                                                                                                        // this probe's own completion (dfef762 contract),
                                                                                                                        // so done.txt lands only after the last marker is
                                                                                                                        // captured.
                                                                                                                        subtitleProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 60-library-multiselect rides the nineteenth tail
                                                                                                                        // window, 3s after 57's probe starts: the probe waits
                                                                                                                        // for 57's ack, snapshots the queue, seeds a 5-row
                                                                                                                        // stream-free queue, opens the library sheet, drills
                                                                                                                        // into multiselect (freezing the selection circles +
                                                                                                                        // batch pills at the marker — no network leg) and
                                                                                                                        // removes {0,1} after the ack before restoring. The
                                                                                                                        // single finalizer moved here from 57 (dfef762
                                                                                                                        // contract), so done.txt lands only after the last
                                                                                                                        // marker is captured.
                                                                                                                        librarySelectProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 61-multiselect-download rides the twentieth tail
                                                                                                                        // window, 3s after 60's probe starts: the probe waits
                                                                                                                        // for 60's ack, re-seeds the 5-row stream-free queue,
                                                                                                                        // re-drills into multiselect, freezes the pills at the
                                                                                                                        // marker, then runs downloadSelected over the checked
                                                                                                                        // rows — the cid=0 rows short-circuit before the pending
                                                                                                                        // table, so the batch reports pending 0->0 (zero network
                                                                                                                        // legs) before restoring. The single finalizer moved here
                                                                                                                        // from 60 (dfef762 contract), so done.txt lands only
                                                                                                                        // after the last marker is captured.
                                                                                                                        multiselectDownloadProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 62-shuffle-all rides the twenty-first tail
                                                                                                                        // window, 3s after 61's probe starts: the probe
                                                                                                                        // waits for 61's restored marker (two-gate
                                                                                                                        // contract), seeds a 6-row queue with the real
                                                                                                                        // cid, opens the library sheet and freezes the
                                                                                                                        // 全部随机播放 button at the marker, then plays
                                                                                                                        // the shuffled pool after the ack — the real
                                                                                                                        // cid mounts the real stream (03-lyrics proves
                                                                                                                        // the route), so the takeover lands queueIndex 0
                                                                                                                        // with the row multiset conserved — and its
                                                                                                                        // 62-shuffle-played follow-up capture freezes the
                                                                                                                        // diagnostics note chain carrying the assertions.
                                                                                                                        // The single finalizer moved here from 61
                                                                                                                        // (dfef762 contract), so done.txt lands only
                                                                                                                        // after the last marker is captured.
                                                                                                                        shuffleAllProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 63-dedupe rides the twenty-second tail window, 3s after
                                                                                                                        // 62's probe starts: the probe waits for 62's restored
                                                                                                                        // marker (two-gate contract), seeds a 6-row stream-free
                                                                                                                        // queue whose row 2 repeats row 0's bvid, opens the queue
                                                                                                                        // sheet and freezes the 去重 button at the marker, then
                                                                                                                        // collapses the repeat after the ack — the removal rides
                                                                                                                        // the 60 removeQueueIndices funnel (zero network legs),
                                                                                                                        // asserting count-1 with the cursor parked and the bvid
                                                                                                                        // set deduplicated before restoring. The single finalizer
                                                                                                                        // moved here from 62 (dfef762 contract), so done.txt
                                                                                                                        // lands only after the last marker is captured.
                                                                                                                        dedupeProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 64-listen-later rides the twenty-third tail
                                                                                                                        // window, 3s after 63's probe starts: the probe
                                                                                                                        // waits for 63's restored marker (two-gate
                                                                                                                        // contract), toggles three stream-free rows into
                                                                                                                        // the 稍后听 collection (LocalListenLater upsert,
                                                                                                                        // zero network legs), asserts the ordered mirror,
                                                                                                                        // opens the library sheet and freezes the 稍后听
                                                                                                                        // entry with its count at the marker, then after
                                                                                                                        // the ack runs the toggle round-trip + removal +
                                                                                                                        // re-add probes (upsert-top order asserted)
                                                                                                                        // before clearing and restoring. The single
                                                                                                                        // finalizer moved here from 63 (dfef762
                                                                                                                        // contract), so done.txt lands only after the
                                                                                                                        // last marker is captured.
                                                                                                                        listenLaterProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 65-fav-import rides the twenty-fourth tail
                                                                                                                        // window, 3s after 64's probe starts: the probe
                                                                                                                        // waits for 64's restored marker (two-gate
                                                                                                                        // contract), seeds a 3-row stream-free queue
                                                                                                                        // whose bvids the import items share, opens the
                                                                                                                        // library sheet and freezes the 收藏夹导入 sheet
                                                                                                                        // at the marker (no network leg for the capture),
                                                                                                                        // then after the ack runs applyFavImport over the
                                                                                                                        // pre-queued rows — every row hits the already-
                                                                                                                        // queued skip (zero mount legs) while a fourth
                                                                                                                        // unknown-bvid row exercises the cid-hop skip —
                                                                                                                        // asserting the playlist's exact bvid list, the
                                                                                                                        // merge re-apply (append dedupes, joined 0) and
                                                                                                                        // the untouched queue, then deletes the playlist
                                                                                                                        // and restores the pre-state before finishSmoke.
                                                                                                                        // The single finalizer moved from 64 through here
                                                                                                                        // to 66 (dfef762 contract), so done.txt lands only
                                                                                                                        // after the last marker is captured.
                                                                                                                        favImportProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 66-liked-page rides the twenty-fifth tail
                                                                                                                        // window, 3s after 65's probe starts: the probe
                                                                                                                        // waits for 65's restored marker (two-gate
                                                                                                                        // contract), clears stale likes, seeds a 3-row
                                                                                                                        // real-cid stream-free queue and toggles the rows
                                                                                                                        // into the 喜欢的歌曲 collection (newest-first
                                                                                                                        // order + title snapshots, zero network legs),
                                                                                                                        // opens the library sheet and freezes the
                                                                                                                        // LikedSongsPage at the marker, then after the
                                                                                                                        // ack runs playLikedSongs over the real-cid rows
                                                                                                                        // (03-lyrics' mount route, like-ordered takeover
                                                                                                                        // with queueIndex 0) plus the unlike/re-like
                                                                                                                        // round-trip, then clears the likes and restores
                                                                                                                        // the pre-state. The single finalizer moved here
                                                                                                                        // from 65 (dfef762 contract), so done.txt lands
                                                                                                                        // only after the last marker is captured.
                                                                                                                        likedProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 67-alias rides the twenty-sixth tail window, 3s after 66's
                                                                                                                        // probe starts: the probe waits for 66's restored marker
                                                                                                                        // (two-gate contract), clears stale aliases, seeds a 3-row
                                                                                                                        // real-cid stream-free queue and sets row aliases through the
                                                                                                                        // same store path the row menu drives (mirror refresh, zero
                                                                                                                        // network legs), opens the queue sheet and freezes the aliased
                                                                                                                        // rows at the marker, then after the ack runs the remove /
                                                                                                                        // same-as-original net-zero / re-alias round-trip and clears
                                                                                                                        // the aliases before restoring the pre-state. The single
                                                                                                                        // finalizer moved here from 66 (dfef762 contract), so done.txt
                                                                                                                        // lands only after the last marker is captured.
                                                                                                                        aliasProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 68-cover rides a twenty-seventh tail window: the probe
                                                                                                                        // waits for 67's restored marker (two-gate contract),
                                                                                                                        // clears stale covers, creates a probe playlist and sets
                                                                                                                        // its cover URL through the same store path the row menu
                                                                                                                        // drives (mirror refresh, zero network legs), opens the
                                                                                                                        // playlist detail harness sheet and freezes the hero's
                                                                                                                        // 92pt cover at the marker, then after the ack exercises the
                                                                                                                        // net-zero blank clear and removes the probe playlist
                                                                                                                        // before restoring the pre-state. The single finalizer
                                                                                                                        // moved here from 67 (dfef762 contract), so done.txt
                                                                                                                        // lands only after the last marker is captured.
                                                                                                                        coverProbe()
                                                                                                                    }
                                                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                        // 69-merge rides a twenty-eighth tail window: the probe
                                                                                                                        // waits for 68's restored marker (two-gate contract),
                                                                                                                        // clears stale probe playlists, seeds a 3-row real-cid
                                                                                                                        // stream-free queue and creates two probe playlists
                                                                                                                        // through LocalPlaylistStore (mirror refresh, zero
                                                                                                                        // network legs), merges the source into the target
                                                                                                                        // through the same model wrapper the sheet drives and
                                                                                                                        // opens the detail harness sheet to freeze the merged
                                                                                                                        // rows at the marker, then after the ack removes both
                                                                                                                        // probe playlists before restoring the pre-state. The
                                                                                                                        // single finalizer moved on to 70 (dfef762
                                                                                                                        // contract), so done.txt lands only after the last
                                                                                                                        // marker is captured.
                                                                                                                        mergeProbe()
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 70-pin rides a twenty-ninth tail window: the probe waits
                                                                                                                            // for 69's restored marker (two-gate contract), clears stale
                                                                                                                            // probe playlists and their pins, seeds a 3-row real-cid
                                                                                                                            // stream-free queue, creates two probe playlists (probe 置顶
                                                                                                                            // + probe 电台, mirror refresh, zero network legs), pins one
                                                                                                                            // through the same model wrapper the row menu drives, opens
                                                                                                                            // the queue sheet and hard-scrolls to the bottom so the
                                                                                                                            // trailing 歌单 section materializes with the pinned row
                                                                                                                            // leading its pin badge, captures at 70-pin, then after
                                                                                                                            // that ack unpins through the same wrapper and captures the
                                                                                                                            // restored order at 70-unpin before removing both probe
                                                                                                                            // playlists and restoring the pre-state. The single
                                                                                                                            // finalizer moved here from 69 (dfef762 contract), so
                                                                                                                            // done.txt lands only after the last marker is captured.
                                                                                                                            pinProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 71-incognito rides a thirtieth tail window: the probe
                                                                                                                            // waits for 70's restored marker (two-gate contract),
                                                                                                                            // seeds a 3-row real-cid stream-free queue, parks a known
                                                                                                                            // count on the head row (harnessSeedRecap), flips
                                                                                                                            // incognito on and replays the head row twice with a real
                                                                                                                            // mount each (the window's only network legs) — the
                                                                                                                            // queue badge holds at 7 次 for 71-incognito (the gate
                                                                                                                            // stops tally/history/server-report together) and flips
                                                                                                                            // to 8 次 for 71-unincognito (gate open), then the
                                                                                                                            // stores, mirrors and queue restore from Object?/queue
                                                                                                                            // snapshots. The single finalizer moved here from 70
                                                                                                                            // (dfef762 contract), so done.txt lands only after the
                                                                                                                            // last marker is captured.
                                                                                                                            incognitoProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 72-select rides a thirty-first tail window: the probe
                                                                                                                            // waits for 71's restored marker (two-gate contract),
                                                                                                                            // seeds a 3-row real-cid stream-free queue, pre-likes the
                                                                                                                            // first row (row-menu toggleLike, the same path the UI
                                                                                                                            // uses) so the batch plan can only add — the already-liked
                                                                                                                            // row drops out of the pinned plan — then flips
                                                                                                                            // harnessQueueSelectDrill on and presents the queue sheet:
                                                                                                                            // the drill lands the sheet straight in batch mode with
                                                                                                                            // the first two rows checked, freezing 72-select on the
                                                                                                                            // pills plus checkmarks. After the ack the batch like rides
                                                                                                                            // likeQueueBvids — the exact funnel the 收藏 pill calls —
                                                                                                                            // and the note reports liked +1 of 2 (only-add proof).
                                                                                                                            // Teardown unlikes the batch row and the pre-liked row,
                                                                                                                            // drops the sheet and restores the queue. The single
                                                                                                                            // finalizer moves on to 73 (dfef762
                                                                                                                            // contract), so done.txt lands only after 73's last marker
                                                                                                                            // is captured.
                                                                                                                            queueSelectProbe()
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 73-dtap rides a thirty-second tail window, 3s after 72's
                                                                                                                            // probe starts: the probe waits for 72's restored marker (the
                                                                                                                            // two-gate handoff), seeds a stream-free queue and shows the
                                                                                                                            // playing-track base screen with a hollow thumb chip, freezing
                                                                                                                            // 73-dtap. After the ack the double-tap like rides
                                                                                                                            // doubleTapLike — the exact funnel the artwork's double-tap
                                                                                                                            // gesture calls — and the filled yellow chip freezes
                                                                                                                            // 73-dtap-liked as the only-add proof. Teardown unlikes the
                                                                                                                            // tapped row and restores the queue. The single finalizer
                                                                                                                            // moved on to 74 (dfef762 contract), so done.txt lands only
                                                                                                                            // after the last marker is captured.
                                                                                                                            doubleTapProbe()
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 74-m3u rides the tail one more window, 3s after 73's probe
                                                                                                                            // starts: the probe waits for 73's restored marker (the
                                                                                                                            // two-gate handoff), seeds a two-row local playlist through
                                                                                                                            // LocalPlaylistStore, opens the cache sheet whose 歌单备份
                                                                                                                            // section lists the export file, and freezes 74-m3u after
                                                                                                                            // comparing the exported bytes with the pure playlistM3U
                                                                                                                            // rendering (E2E round trip over the core pure function).
                                                                                                                            // Teardown deletes the probe playlist and restores the
                                                                                                                            // queue; the single finalizer moved on to 75 (dfef762
                                                                                                                            // contract), so done.txt lands only after the last marker
                                                                                                                            // is captured.
                                                                                                                            m3uProbe()
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 75-m3u-import rides the tail one more window, 3s after
                                                                                                                            // 74's probe starts: the probe waits for 74's restored
                                                                                                                            // marker (the two-gate handoff), feeds a hand-built m3u
                                                                                                                            // text (two queue rows, one duplicate, one foreign bvid)
                                                                                                                            // through importM3U — the exact funnel the cache sheet's
                                                                                                                            // 导入歌单 m3u row calls — and freezes 75-m3u-import after
                                                                                                                            // asserting the store row and the re-export round trip.
                                                                                                                            // Teardown deletes the imported playlist and restores the
                                                                                                                            // queue; the single finalizer moved on to 76 (dfef762
                                                                                                                            // contract), so done.txt lands only after the last marker
                                                                                                                            // is captured.
                                                                                                                            m3uImportProbe()
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 76-fav-sync rides the tail one more window, 3s after
                                                                                                                            // 75's probe starts: the probe waits for 75's restored
                                                                                                                            // marker (the two-gate handoff), records a subscription
                                                                                                                            // binding and drives favSyncApply twice — the first pass
                                                                                                                            // creates the bound playlist from the queue-shared rows
                                                                                                                            // (the fake bvid's cid hop skips both ends), the second
                                                                                                                            // folds every row out as a zero-addition stamp — then
                                                                                                                            // freezes 76-fav-sync over the library sheet. Teardown
                                                                                                                            // deletes the playlist, drops the binding and restores
                                                                                                                            // the queue; the single finalizer moved here from 75
                                                                                                                            // (dfef762 contract), so done.txt lands only after the
                                                                                                                            // last marker is captured.
                                                                                                                            favSyncProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 77-artist-radio rides the tail one more window, 3s after
                                                                                                                            // 76's probe starts: the probe waits for 76's restored
                                                                                                                            // marker (the two-gate handoff), seeds the liked queue
                                                                                                                            // (the sample's real cid keeps the radio start's mount
                                                                                                                            // leg resolvable) and drives playArtistRadio twice — a
                                                                                                                            // missing artist must refuse the takeover and leave the
                                                                                                                            // seeded queue byte-identical, the real one rolls a seed
                                                                                                                            // row out of the artist's own catalog rows and plays it
                                                                                                                            // as queue[0] — then freezes 77-artist-radio over the
                                                                                                                            // queue sheet. Teardown closes the sheet and restores
                                                                                                                            // the queue; the single finalizer moved here from 76
                                                                                                                            // (dfef762 contract), so done.txt lands only after the
                                                                                                                            // last marker is captured.
                                                                                                                            artistRadioProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 78-library-artists/albums ride the tail two more
                                                                                                                            // windows, 3s after 77's probe starts: the probe waits
                                                                                                                            // for 77's restored marker (the two-gate handoff),
                                                                                                                            // seeds a 4-row browse queue (2 artists × 2 albums, no
                                                                                                                            // mount leg), pins the artistGroups/albumGroups rows
                                                                                                                                            // pre-marker, then presents the library sheet and
                                                                                                                                            // freezes 78-library-artists over it; the albums page
                                                                                                                                            // swaps in after that capture (78-library-albums).
                                                                                                                                            // Teardown closes both sheets and restores the queue;
                                                                                                                                            // the single finalizer moved here from 77 (dfef762
                                                                                                                                            // contract), so done.txt lands only after the last
                                                                                                                                            // marker is captured.
                                                                                                                            libraryBrowseProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 79-multi-save rides the tail one more window, 3s
                                                                                                                            // after 78's probe starts: the probe waits for 78's
                                                                                                                            // restored marker (the two-gate handoff), seeds the
                                                                                                                            // 3-row liked queue (no mount leg, BVlike0-2),
                                                                                                                            // deletes any probe playlist residue, drives the
                                                                                                                            // multiselect 加入歌单 funnel twice (added=3 in
                                                                                                                            // queue order, then the same call idempotent +0)
                                                                                                                                            // and freezes 79-multi-save over the queue sheet's
                                                                                                                                            // batch pills (72's drill contract, the new pill in
                                                                                                                                            // the row). Teardown closes the sheet, deletes the
                                                                                                                                            // probe playlist and restores the queue; the single
                                                                                                                                            // finalizer moved here from 78 (dfef762 contract),
                                                                                                                                            // so done.txt lands only after the last marker is
                                                                                                                                            // captured.
                                                                                                                            multiSaveProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 80-playlist-groups rides the tail one more
                                                                                                                            // window, 3s after 79's probe starts: the probe
                                                                                                                            // waits for 79's restored marker (the two-gate
                                                                                                                            // handoff), seeds the 3-row liked queue (no mount
                                                                                                                            // leg, BVlike0-2), deletes any probe list/binding
                                                                                                                            // residue, builds gA/gB/solo (1 row each), groups
                                                                                                                            // gA+gB into probe 80 rock and freezes
                                                                                                                            // 80-playlist-groups over the queue sheet's
                                                                                                                                            // trailing group block (70's bottom-crawl
                                                                                                                                            // contract); the move leg reassigns gB into probe
                                                                                                                                            // 80 jazz for the 80-groups-move capture.
                                                                                                                                            // Teardown closes the sheet, deletes the probe
                                                                                                                                            // lists and restores the queue; the single
                                                                                                                                            // finalizer moved here from 79 (dfef762
                                                                                                                                            // contract), so done.txt lands only after the
                                                                                                                                            // last marker is captured.
                                                                                                                            playlistGroupsProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 81-group-playback rides the tail one more
                                                                                                                            // window, 3s after 80's probe starts: the probe
                                                                                                                            // waits for 80's restored marker (the two-gate
                                                                                                                            // handoff), seeds the 3-row liked queue (no mount
                                                                                                                            // leg, BVlike0-2), deletes any probe list/binding
                                                                                                                            // residue, builds gA/gB (1 row each) grouped into
                                                                                                                            // probe 81 rock, then plays the group for real —
                                                                                                                            // the takeover flattens the members in page order
                                                                                                                            // and starts at row 0 — and freezes
                                                                                                                            // 81-group-playback over the queue sheet (62's
                                                                                                                            // real-mount precedent); the append leg re-appends
                                                                                                                            // the same group for the 81-group-append capture.
                                                                                                                            // Teardown closes the sheet, deletes the probe
                                                                                                                            // lists and restores the queue; the single
                                                                                                                            // finalizer moved here from 80 (dfef762 contract),
                                                                                                                            // so done.txt lands only after the last marker is
                                                                                                                            // captured.
                                                                                                                            groupPlaybackProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 82-group-rename/82-group-merge ride the
                                                                                                                            // tail one more window, 3s after 81's probe
                                                                                                                            // starts: the probe waits for 81's restored
                                                                                                                            // marker (the two-gate handoff), seeds the
                                                                                                                            // 3-row liked queue (no mount leg, BVlike0-2),
                                                                                                                            // deletes any probe list/binding residue,
                                                                                                                            // builds gA/gB (1 row each) grouped into
                                                                                                                            // probe 82 rock/jazz, then presents the queue
                                                                                                                            // sheet and crawls the 歌单 tail (70's
                                                                                                                            // materialization contract) for the
                                                                                                                            // 82-group-rename capture; the merge leg
                                                                                                                            // renames pop onto jazz for the 82-group-merge
                                                                                                                            // capture. Teardown closes the sheet, deletes
                                                                                                                            // the probe lists and restores the queue; the
                                                                                                                            // single finalizer moved here from 81
                                                                                                                            // (dfef762 contract), so done.txt lands only
                                                                                                                            // after the last marker is captured.
                                                                                                                            groupRenameProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 83-group-collapse/83-group-expand ride the tail one more window, 3s
                                                                                                                            // after 82's probe starts: the probe waits for 82's restored marker
                                                                                                                            // (the two-gate handoff), seeds the 3-row liked queue (no mount leg,
                                                                                                                            // BVlike0-2), deletes any probe list/binding/collapsed-set residue,
                                                                                                                            // builds gA/gB (1 row each) grouped into probe 83 rock/jazz, then
                                                                                                                            // presents the queue sheet and crawls the 歌单 tail (70's
                                                                                                                            // materialization contract) for the 83-group-collapse capture; the
                                                                                                                            // unfold leg restores rock's rows for the 83-group-expand capture.
                                                                                                                            // Teardown closes the sheet, deletes the probe lists and restores
                                                                                                                            // the queue; the single finalizer moved here from 82 (dfef762
                                                                                                                            // contract), so done.txt lands only after the last marker is
                                                                                                                            // captured.
                                                                                                                            groupCollapseProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 84-group-reorder/84-group-reorder-back ride
                                                                                                                            // the tail one more window, 3s after 83's probe
                                                                                                                            // starts: the probe waits for 83's restored
                                                                                                                            // marker (the two-gate handoff), seeds the
                                                                                                                            // 3-row liked queue (no mount leg, BVlike0-2),
                                                                                                                            // deletes any probe list/binding/order-store/
                                                                                                                            // collapsed-set residue, builds gA/gB (1 row
                                                                                                                            // each) grouped into probe 84 rock/jazz, then
                                                                                                                            // presents the queue sheet and crawls the 歌单
                                                                                                                            // tail (70's materialization contract) for the
                                                                                                                            // 84-group-reorder capture; the move-back leg
                                                                                                                            // restores the default arrangement for the
                                                                                                                            // 84-group-reorder-back capture. Teardown
                                                                                                                            // closes the sheet, deletes the probe lists,
                                                                                                                            // wipes the custom order and restores the
                                                                                                                            // queue; the single finalizer moved on to 85
                                                                                                                            // (dfef762 contract), so done.txt lands only
                                                                                                                            // after the last marker is captured.
                                                                                                                            groupReorderProbe()
                                                                                                                        }
                                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                                                                                                            // 85-description/85-description-edit ride the
                                                                                                                            // tail one more window, 3s after 84's probe
                                                                                                                            // starts: the probe waits for 84's restored
                                                                                                                            // marker (the two-gate handoff), seeds the
                                                                                                                            // 3-row liked queue (no mount leg, BVlike0-2),
                                                                                                                            // deletes any probe list residue, builds
                                                                                                                            // probe 85 (1 row) and writes its description
                                                                                                                            // through the model, then presents the detail
                                                                                                                            // sheet for the 85-description capture (hero
                                                                                                                            // text under the name); the re-present leg
                                                                                                                            // arms the description drill so onAppear
                                                                                                                            // raises the 编辑描述 alert pre-filled from
                                                                                                                            // the store for the 85-description-edit
                                                                                                                            // capture. Teardown closes the sheet (the
                                                                                                                            // alert dies with it), deletes the probe list
                                                                                                                            // (the description dies with it) and restores
                                                                                                                            // the queue; the single finalizer moved here
                                                                                                                            // from 84 (dfef762 contract), so done.txt
                                                                                                                            // lands only after the last marker is
                                                                                                                            // captured.
                                                                                                                            descriptionProbe()
                                                                                                                            // 86 tail window: the
                                                                                                                            // brightness-drag double
                                                                                                                            // capture fires 3s after
                                                                                                                            // 85 restores (two-gate
                                                                                                                            // contract); the single
                                                                                                                            // finalizer moved on
                                                                                                                            // to 87 (dfef762
                                                                                                                            // contract), so done.txt
                                                                                                                            // lands only after the
                                                                                                                            // last marker is
                                                                                                                            // captured.
                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { brightnessProbe() }
                                                                                                                            // 87 tail window: the
                                                                                                                            // volume-drag double
                                                                                                                            // capture fires 3s after
                                                                                                                            // 86 restores (two-gate
                                                                                                                            // contract); the single
                                                                                                                            // finalizer moved on
                                                                                                                            // to 87 (dfef762
                                                                                                                            // contract), so done.txt
                                                                                                                            // lands only after the
                                                                                                                            // last marker is
                                                                                                                            // captured.
                                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { volumeProbe() }
// 88 tail window: the
// pinch-zoom double
// capture fires 3s after
// 87 restores (two-gate
// contract); the single
// finalizer moved on
// to 89 (dfef762
// contract), so
// done.txt lands only
// after the last marker
// is captured.
DispatchQueue.main.asyncAfter(deadline: .now() + 3) { zoomProbe() }
// 89 tail window: the
// fullscreen-lock double
// capture fires 3s after
// 88 restores (two-gate
// contract); the single
// finalizer stays here
// (dfef762 contract), so
// done.txt lands only
// after the last marker
// is captured.
DispatchQueue.main.asyncAfter(deadline: .now() + 3) { lockProbe() }
                                    // 90-area rides the forty-ninth tail window, 3s after
                                    // 89's probe starts: the area probe waits for 89's
                                    // restored marker (two-gate contract) before touching
                                    // the ratio channel or the danmaku seeds.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { areaProbe() }
                                    // 91-adjust rides the fiftieth tail window, 3s after
                                    // 90's probe starts: the adjust probe waits for 90's
                                    // restored marker (two-gate contract) before mounting
                                    // the real-cid stream or touching the filter channel.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { adjustProbe() }
                                    // 92-scrub rides the fifty-first tail window, 3s after
                                    // 91's probe starts: the scrub probe waits for 91's
                                    // restored marker (two-gate contract) before mounting
                                    // the real-cid stream or arming the drill key.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { scrubProbe() }
                                    // 93-widget rides the fifty-second tail window, 3s after
                                    // 92's probe starts: the widget probe waits for 92's
                                    // restored marker (two-gate contract) before presenting
                                    // the queue sheet. Free-streaming contract: it touches
                                    // no queue or player state (82 rename precedent).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { widgetProbe() }
                                    // 94-link rides the fifty-third tail window, 3s after
                                    // 93's probe starts: the link probe waits for 93's
                                    // restored marker (two-gate contract) before asserting
                                    // the parse chain and the copy leg. Free-streaming
                                    // contract: no queue or player state (82 rename
                                    // precedent); the pasteboard write is the surface.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { linkProbe() }
                                    // 95-frame rides the fifty-fourth tail window, 3s after
                                    // 94's probe starts: the frame probe waits for 94's
                                    // restored marker (two-gate contract) before the real
                                    // mount leg. Real mount (62 shuffle precedent): seed a
                                    // shuffled queue, present fullscreen, then the video
                                    // output capture is the surface - queue/player state is
                                    // restored through the standard teardown.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { frameProbe() }
                                    // 96-remain rides the fifty-fifth tail window, 3s after
                                    // 95's probe starts: the remain probe waits for 95's
                                    // restored marker (two-gate contract) before the
                                    // remaining-line assertions. Free-streaming contract: the
                                    // seeded 5-row queue only shapes the surface, no stream
                                    // mount (82 rename precedent); the queue sheet is the
                                    // evidence surface.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { remainProbe() }
                                    // 97-ts rides the fifty-sixth tail window, 3s after
                                    // 96's probe starts: the ts probe waits for 96's
                                    // restored marker (two-gate contract) before the
                                    // timestamped-link assertions. Free-streaming
                                    // contract: clipboard assertions over TrackLink.url
                                    // shapes, no stream mount and no queue state (94
                                    // link precedent; clipboard is OS-transient so the
                                    // restore leg is the idempotent queue writeback).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { tsProbe() }
                                    // 98-dedup rides the fifty-seventh tail window, 3s after
                                    // 97's probe starts: the dedup probe waits for 97's
                                    // restored marker (two-gate contract) before seeding the
                                    // probe playlist or touching the playlists mirror.
                                    // Free-streaming contract: store writes over real
                                    // liked-queue bvids only, no stream mount and no
                                    // queue/playback state (82 rename precedent); the
                                    // detail sheet is the evidence surface.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { dedupPlaylistProbe() }
                                    // 99-homefeed rides the fifty-eighth tail window, 3s
                                    // after 98's probe starts: the home-feed probe waits
                                    // for 98's restored marker (two-gate contract) before
                                    // touching the presentation flag. Presentation-only
                                    // contract: it flips isPlayerPresented and hops the
                                    // selected tab, never queue or playback state (82
                                    // rename precedent); the feed surface is the first
                                    // capture, the search-hop round trip back to the
                                    // player column is the second, and finishSmoke rides
                                    // this probe's completion (the single finalizer
                                    // moved on from 98, dfef762 contract).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { homeFeedProbe() }
                                    // 100-player-radio rides the fifty-ninth tail window, 3s
                                    // after 99's probe starts: the player-radio probe waits
                                    // for 99's restored marker (two-gate contract, shallow
                                    // anchor) before seeding the liked queue or touching
                                    // radio state. The player menu's 开始电台 folds the
                                    // queue down to the now-playing row with playback
                                    // keeping its position — no remount, the YTM fidelity
                                    // point versus the row menus' takeover which restarts
                                    // the seed — and the radio toggle's pull is the only
                                    // network leg; finishSmoke rides this probe's
                                    // completion (the single finalizer moved on from 99,
                                    // dfef762 contract).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { playerRadioProbe() }
                                    // 101-comment-like rides the sixtieth tail window, 3s
                                    // after 100's probe starts: the comment-like probe waits
                                    // for 100's restored marker (two-gate contract), flips
                                    // harnessCommentsSeeded so CommentsView.load(.first)
                                    // skips the network and shows the seed rows, then fires
                                    // the visible row's like through TestHarness
                                    // .commentLikeTrigger — CI has no SESSDATA, so the
                                    // not-logged-in guard shows the inline hint and reports
                                    // back synchronously (net-zero, no API leg); finishSmoke
                                    // moved on from 100's probe to this one.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { commentLikeProbe() }
                                    // 102-playlist-radio rides the sixty-first tail window, 3s
                                    // after 101's probe starts: the playlist-radio probe waits
                                    // for 101's restored marker (two-gate contract) before
                                    // drilling the playlist-detail menu's 开始电台 — the
                                    // throwaway radio-drill playlist folds to its seed row and
                                    // the radio toggle's pull is the only network leg (77/100
                                    // precedent); finishSmoke rides this probe's completion
                                    // (the single finalizer moved on from 101).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { playlistRadioProbe() }
                                    // 103-comment-post rides the sixty-second tail window, 3s
                                    // after 102's probe starts: the comment-post probe waits
                                    // for 102's restored marker (two-gate contract) before
                                    // presenting the seeded comments sheet and firing the
                                    // composer's real send path — CI has no SESSDATA, so the
                                    // not-logged-in branch reports back (net-zero, no API
                                    // leg, 101 precedent); finishSmoke rides this probe's
                                    // completion (the single finalizer moved on from 102).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { commentPostProbe() }
                                    // 104-danmaku-send rides the sixty-third tail window, 3s
                                    // after 103's probe starts: the danmaku-send probe waits
                                    // for 103's restored marker (two-gate contract) before
                                    // arming the drawer drill key and presenting fullscreen —
                                    // the drawer opens onAppear, the input row's trigger
                                    // prefills the draft and fires the real send path; CI
                                    // has no SESSDATA, so the not-logged-in branch reports
                                    // back (net-zero, no API leg, 101 precedent);
                                    // finishSmoke rides this probe's completion (the single
                                    // finalizer moved on from 103).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { danmakuSendProbe() }
                                    // 105-danmaku-style rides the sixty-fourth tail window, 3s
                                    // after 104's probe starts: the danmaku-style probe waits
                                    // for 104's restored marker (two-gate contract) before
                                    // re-arming the drawer drill and firing the send path with
                                    // the palette-red/top-mode pair — CI has no SESSDATA, so
                                    // the not-logged-in branch reports back (net-zero); the
                                    // note pins colorName/modeName; finishSmoke rides this
                                    // probe's completion (the single finalizer moved on from
                                    // 104).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { danmakuStyleProbe() }
                                    // 106-follow-up rides the sixty-fifth tail window, 3s
                                    // after 105's probe starts: the follow-up probe waits
                                    // for 105's restored marker (two-gate contract) before
                                    // seeding the mid and presenting the space-videos sheet
                                    // directly (no resolve network leg) — the follow header's
                                    // trigger fires the real follow path; CI has no SESSDATA,
                                    // so the not-logged-in branch reports back (net-zero,
                                    // 104 precedent); finishSmoke rides this probe's
                                    // completion (the single finalizer moved on from 105).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { followUpProbe() }
                                    // 107-danmaku-heat/-off ride the sixty-sixth tail
                                    // window, 3s after 106's probe starts: the heat
                                    // probe waits for 106's restored marker (two-gate
                                    // contract), seeds the danmaku spread (no mount leg)
                                    // and freezes 107-danmaku-heat over the player page
                                    // with the density strip visible; the off leg flips
                                    // the persisted toggle for 107-danmaku-heat-off.
                                    // Teardown restores the toggle and clears the seed
                                    // net-zero; the single finalizer moved here from
                                    // 106 (dfef762 contract).
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { heatProbe() }
                                    // 108-queue-sort rides the sixty-seventh tail
                                    // window, 3s after 107's probe starts: the
                                    // queue-sort probe waits for 107's restored
                                    // marker (two-gate contract), snapshots the
                                    // pre-state, seeds the 5-row free-stream queue
                                    // (32 precedent) and sorts by title — the rows
                                    // re-order codepoint-wise and the playing
                                    // cursor migrates with the rows (the playing
                                    // row lands last). Teardown writes the snapshot
                                    // back and closes the sheet net-zero; the
                                    // single finalizer moved here from 107,
                                    // then on to 109's probe, so done.txt
                                    // lands only after the last marker is
                                    // captured — the chain ends here --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { queueSortProbe() }
                                    // 109-resume-row rides a sixty-eighth
                                    // tail window (3s after 108's probe
                                    // starts, 107's +3 precedent) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { resumeRowProbe() }
                                    // 110-history-bucket rides a
                                    // sixty-ninth tail window (3s after
                                    // 109's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { historyBucketProbe() }
                                    // 111-fav-folder-picker rides a
                                    // seventieth tail window (3s after
                                    // 110's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { favFolderPickerProbe() }
                                    // 112-account rides a seventy-first
                                    // tail window (3s after 111's probe
                                    // starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { accountProbe() }
                                    // 113-shortcut-source rides a
                                    // seventy-second tail window (3s
                                    // after 112's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { shortcutSourceProbe() }
                                    // 130-playlist-suggestion rides a
                                    // seventy-third tail window (3s
                                    // after 113's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { playlistSuggestionProbe() }
                                    // 131-share-deeplink rides a
                                    // seventy-fourth tail window (3s
                                    // after 130's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { shareDeepLinkProbe() }
                                    // 132-share-outbound rides a
                                    // seventy-fifth tail window (3s
                                    // after 131's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { shareOutboundProbe() }
                                    // 133-search-duration rides a
                                    // seventy-sixth tail window (3s
                                    // after 132's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { searchDurationProbe() }
                                    // 134-search-hotlist rides a
                                    // seventy-seventh tail window (3s
                                    // after 133's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { searchHotProbe() }
                                    // 135-search-region rides a
                                    // seventy-eighth tail window (3s
                                    // after 134's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { searchRegionProbe() }
                                    // 136-season-save rides a
                                    // seventy-ninth tail window (3s
                                    // after 135's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { seasonSaveProbe() }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { seasonSectionProbe() }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { seasonShelfProbe() }
                                    // 139-search-popular rides an
                                    // eighty-first tail window (3s
                                    // after 138's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { searchPopularProbe() }
                                    // 140-intro-skip rides an
                                    // eighty-second tail window (3s
                                    // after 139's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { introSkipProbe() }
                                    // 141-coin-sheet rides an
                                    // eighty-third tail window (3s
                                    // after 140's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { coinProbe() }
                                    // 142-outro-skip rides an
                                    // eighty-fourth tail window (3s
                                    // after 141's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { outroSkipProbe() }
                                    // 143-tags rides an
                                    // eighty-fifth tail window (3s
                                    // after 142's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { tagsProbe() }
                                    // 144-danmaku-list rides an
                                    // eighty-sixth tail window (3s
                                    // after 143's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { danmakuListProbe() }
                                    // 145-desc-stamps rides an
                                    // eighty-seventh tail window (3s
                                    // after 144's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { descProbe() }
                                    // 147-voice-search rides an
                                    // eighty-eighth tail window (3s
                                    // after 145's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { voiceSearchProbe() }
                                    // 148-curated-stations rides a
                                    // eighty-ninth tail window (3s
                                    // after 147's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { curatedStationProbe() }
                                    // 149-cache-quota rides a
                                    // ninetieth tail window (3s
                                    // after 148's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { cacheQuotaProbe() }
                                    // 150-local-import rides a ninety-first
                                    // tail window (3s after 149's probe
                                    // starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { localImportProbe() }
                                    // 151-offsite-bv rides a ninety-second
                                    // tail window (3s after 150's probe
                                    // starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { offsiteBVProbe() }
                                    // 152-short-code rides a ninety-third
                                    // tail window (3s after 151's probe
                                    // starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { shortCodeProbe() }
                                    // 153-speed-dial rides a ninety-fourth
                                    // tail window (3s after 152's probe
                                    // starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { speedDialProbe() }
                                    // 154-download-quality rides a
                                    // ninety-fifth tail window (3s after
                                    // 153's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { downloadQualityProbe() }
                                    // 155-skip-silence rides a
                                    // ninety-sixth tail window (3s
                                    // after 154's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { skipSilenceProbe() }
                                    // 156-best-match rides a
                                    // ninety-seventh tail window (3s
                                    // after 155's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { bestMatchProbe() }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { albumProbe() }
                                    // 158-artist-detail rides a ninety-ninth
                                    // tail window (3s after 157's probe
                                    // starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { artistProbe() }
                                    // 159-season-detail rides a
                                    // hundredth tail window (3s after
                                    // 158's probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { seasonProbe() }
                                    // 161-polish rides a hundred-and-
                                    // first tail window (3s after 159's
                                    // probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { polishProbe() }
                                    // 163-about-zoom rides a hundred-and-
                                    // second tail window (3s after 161's
                                    // probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { aboutZoomProbe() }
                                    // 164-library-stats rides a hundred-and-
                                    // third tail window (3s after 163's
                                    // probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { statsProbe() }
                                    // 165-queue-duration rides a hundred-
                                    // and-fourth tail window (3s after 164's
                                    // probe starts) --
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { queueDurationProbe() }
                                    // 166-queue-jump rides 165's restored
                                    // marker; 3s cadence uniform.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { queueJumpProbe() }
                                    // 167-haptics-toggle rides 166's restored
                                    // marker; 3s cadence uniform.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { hapticsToggleProbe() }
                                    // 168-danmaku-sender rides 167's
                                    // restored marker; 3s cadence uniform.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { danmakuSenderProbe() }
                                    // 169-danmaku-merge rides 168's
                                    // restored marker; 3s cadence uniform.
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { danmakuMergeProbe() }
                                                                                                                    }
                                                                                                                        }
                                                                                                                        }
                                                                                                                    }
                                                                                                                }
                                                                                                            }
                                                                                                        }
                                                                                                    }
                                                                                                }
                                                                                            }
                                                                                        }
                                                                                                                                                    }
                                                                                                                                                }
                                                                                                                                            }
                                                                                                                                }
                                                                                                                                }
                                                                                                                            }
                                                                                                                            }
                                                                                                                        }
                                                                                                                    }
                                                                                                                }
                                                                                                            }
                                                                                                            }
                                                                                                        }
                                                                                                    }
                                                                                                }
                                                                                            }
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                                                                                                                                                    }
                                                                                                                                                                                                }
                                                                                                                                                                                            }
                                                                                                                                                                                        }
                                                                                                                                                                                    }
                                                                                                                                                                                }
                                                                                                                                                                            }
                                                                                                                                                                        }
                                                                                                                                                                    }
                                                                                                                                                                }
                                                                                                                                                            }
                                                                                                                                                        }
                                                                                                                                                    }
                                                                                                                                                }
                                                                                                                                            }
                                                                                                                                        }
                                                                                                                                    }
                                                                                                                                }
                                                                                                                            }
                                                                                                                        }
                                                                                                                    }
                                                                                                                }
                                                                                                            }
                                                                                                        }
                                                                                                    }
                                                                                                }
                                                                                            }
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    }
    }

    /// Polls for the runner's capture acknowledgement so the next chain step
    /// starts only after the previous screenshot is actually taken.
    /// Internal (not private): 21-radio-ui's probe drives its own
    /// marker→ack→restore window from inside the probe body, so it needs
    /// these two primitives without threading a second closure through the
    /// whole injection chain.
    static func waitForAck(_ name: String, mode: String = "smoke", retries: Int = 240, then run: @escaping () -> Void) {
        let path = directory(mode: mode).appendingPathComponent("ack-\(name)").path
        if FileManager.default.fileExists(atPath: path) || retries <= 0 {
            if retries <= 0 {
                print("HARNESS ack[\(name)] timed out, proceeding"); fflush(stdout)
            }
            run()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            waitForAck(name, retries: retries - 1, then: run)
        }
    }
    /// Two-gate tail-window handoff (CI 47941000118): the capture ack for a
    /// window is the same file the window's own waitForAck polls, so gating
    /// the NEXT window on it resumed both at one instant — the next window's
    /// seed raced the previous window's restore leg across await points
    /// (Index out of range). Probes therefore write a "<name>-restored"
    /// marker after their restore completes and the next window gates on it
    /// through this helper: the ack orders the screenshot, the restored
    /// marker orders the state. The runner only scans whitelisted marker
    /// names, so "-restored" files are never photographed or acked.
    static func waitForMarker(_ name: String, mode: String = "smoke", retries: Int = 240, then run: @escaping () -> Void) {
        let path = directory(mode: mode).appendingPathComponent("now-\(name)").path
        if FileManager.default.fileExists(atPath: path) || retries <= 0 {
            if retries <= 0 {
                print("HARNESS marker[\(name)] timed out, proceeding"); fflush(stdout)
            }
            run()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            waitForMarker(name, retries: retries - 1, then: run)
        }
    }
    /// Phase-1 of the smoke history scroll: hard-scrolls the first
    /// UIScrollView found in the key window (the queue sheet's List) to its
    /// bottom. SwiftUI's lazy List only registers `.id()` anchor values for
    /// materialized rows, so ScrollViewProxy.scrollTo cannot reach a row
    /// that never rendered; this UIKit nudge forces the region to exist,
    /// and the delayed proxy call then lands on the anchor exactly.
    /// Convergent bottom crawl for the smoke history scroll: a lazy List
    /// reports a growing contentSize as rows materialize (run 47250088842:
    /// 983pt on the first frame; run 47252746187 froze mid-list at 3999pt),
    /// and an anchor below the materialized region stays unregistered, so
    /// ScrollViewProxy.scrollTo cannot reach it in one shot. Each pass
    /// hard-scrolls to the current bottom, which materializes the next
    /// viewport; when the size stops changing the whole List exists and
    /// `onConverged` may land on the anchor exactly.
    static func scrollFirstListToBottom(onConverged: @escaping () -> Void = {}, lastSize: Int = 0, attempt: Int = 0) {
        let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        var candidates: [UIScrollView] = []
        for window in scene?.windows ?? [] where !window.isHidden {
            func collect(_ view: UIView) {
                if let scroll = view as? UIScrollView { candidates.append(scroll) }
                for subview in view.subviews { collect(subview) }
            }
            collect(window)
        }
        // The queue List dwarfs any root scroll view (64 rows plus the
        // history/liked/daily sections), so the largest content wins — the
        // player root could otherwise shadow it in traversal order.
        guard let scroll = candidates.max(by: { $0.contentSize.height < $1.contentSize.height }) else {
            print("HARNESS list bottom-nudge: no scroll view found"); fflush(stdout)
            onConverged()
            return
        }
        let size = Int(scroll.contentSize.height)
        let bottom = max(0, scroll.contentSize.height - scroll.bounds.height)
        scroll.setContentOffset(CGPoint(x: 0, y: bottom), animated: false)
        if attempt > 0, size == lastSize {
            print("HARNESS list bottom-nudge converged contentH=\(size) after \(attempt) passes"); fflush(stdout)
            onConverged()
            return
        }
        if attempt >= 15 {
            print("HARNESS list bottom-nudge gave up contentH=\(size)"); fflush(stdout)
            onConverged()
            return
        }
        print("HARNESS list bottom-nudge pass \(attempt): contentH=\(size) y=\(Int(bottom))"); fflush(stdout)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            scrollFirstListToBottom(onConverged: onConverged, lastSize: size, attempt: attempt + 1)
        }
    }

    static func logPresentation(stage: String) {
        let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        for window in scene?.windows ?? [] {
            let presented = window.rootViewController?.presentedViewController
            print("HARNESS probe[\(stage)] key=\(window.isKeyWindow) hidden=\(window.isHidden) presented=\(presented != nil ? String(describing: type(of: presented!)) : "nil")"); fflush(stdout)
        }
    }
    private static func directory(mode: String) -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("tmp", isDirectory: true)
            .appendingPathComponent(mode, isDirectory: true)
    }
    // feat 101: 评论行点赞的进程内通道——种子开关让 load(.first)
    // 免网络走种子行; trigger 由首条可见行 onAppear 注册、probe 现场
    // 调用; report 是 probe 挂的一次性回报（未登录 hint 同步触发）。
    static var harnessCommentsSeeded = false
    static var commentLikeTrigger: (() -> Void)?
    static var commentLikeReport: ((String) -> Void)?
    // 103-comment-post：输入栏的发送触发器/回报，同 commentLike 形状。
    static var commentPostTrigger: (() -> Void)?
    static var commentPostReport: ((String) -> Void)?
    // 104-danmaku-send：弹幕抽屉输入行的发送触发器/回报，同 103 形状
    // （CI 无 SESSDATA，未登录分支给确定文案并单次回报）。feat 105 后
    // trigger 带色/模式二元组：probe 直接指定色板/模式覆盖发送行默认。
    static var danmakuSendTrigger: ((Int, Int) -> Void)?
    static var danmakuSendReport: ((String) -> Void)?
    // 106-follow-up：UP主投稿页关注行的触发器/回报，同 103 形状
    // （CI 无 SESSDATA，未登录分支给确定文案并单次回报）。
    static var followUpTrigger: (() -> Void)?
    static var followUpReport: ((String) -> Void)?
    // 147-voice-search：搜索页麦克风钮入口触发器，同 106 形状（CI 无
    // 麦克风无语音授权，probe 经此直进生产按钮路径——种子消费走
    // acceptTranscript 与最终识别结果同一条 cleanup→runSearch 路）。
    static var voiceSearchTrigger: (() -> Void)?
    // 138-space-shelf：UP主投稿页合集货架的触发器/回报，同 106 形状
    //（chip onAppear 注册首胜，probe 现场调用走真点开路径）。
    static var seasonShelfTrigger: (() -> Void)?
    static var seasonShelfReport: ((String) -> Void)?
    // 138 侧门种子：投稿页货架行（nil=生产 seasons_list 腿）+ 点开
    // 直注整季（nil=生产 view(bvid:) 腿）。probe 呈现前种、还原清。
    static var harnessSpaceSeasons: [BiliSeasonSummary]?
    // 151 侧门种子: 站外 BV 号 → 注入的 BiliPage 页表 (nil=生产
    // pageList 腿)。probe 呈现前种、还原清。
    static var harnessOffsitePageList: [String: [BiliPage]]?
    // 152 侧门种子: b23.tv 短码 → 注入的重定向终态 URL (nil=生产
    // URLSession 302 腿)。值里直接带 BV,resolve 据此免网络腿。probe
    // 呈现前种、还原清。
    static var harnessShortCodeRedirect: [String: String]?
    static var harnessSpaceSeason: BiliSeason?
    // 161 侧门种子: 相关推荐页行为门 ("fail"=失败脸零网络/nil=生产
    // relatedVideos 腿) + 行注入 (nil 同上)。probe 呈现前种、还原清。
    static var harnessRelatedBehavior: String?
    static var harnessRelatedRows: [BiliRelatedRow]?
    /// Internal for the same 21-radio-ui probe self-drive reason as
    /// waitForAck above.
    static func writeMarker(mode: String, name: String) {
        let folder = directory(mode: mode)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: folder.appendingPathComponent("now-\(name)").path, contents: Data())
    }
    private static func writeResult(mode: String, passed: Bool = true) {
        let folder = directory(mode: mode)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? Data((passed ? "RESULT: ALL PASS" : "RESULT: PLAYBACK FAILURE").utf8)
            .write(to: folder.appendingPathComponent("result.txt"))
        try? Data((passed ? "PASS" : "FAIL").utf8).write(to: folder.appendingPathComponent("done.txt"))
    }
    private static func finish() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { exit(0) } }
    /// 53-buffered-bar's probe completion path calls this: the smoke result
    /// write must follow the probe's marker→ack→restore cycle, not a
    /// concurrent timer anchored to the tail window's block start (the +3
    /// cascade fires long before the ack-serialized markers land, so a
    /// block-start timer starved the probe's ~20s network leg —
    /// 47722516304). waitForAck is bounded (60s cap then proceeds), so the
    /// probe body always terminates and this always fires.
    static func finishSmoke() {
        writeResult(mode: "smoke")
        finish()
    }
}
