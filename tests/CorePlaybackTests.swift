import Foundation
import Network

@main
struct CorePlaybackTests {
    static func main() async throws {
        playStateChecks()
        streamResolverChecks()
        await playbackStreamChecks()
        try await proxyChecks()
        lyricParserChecks()
        repeatDecisionChecks()
        manualSkipDecisionChecks()
        failureTextChecks()
        qualityStoreChecks()
        downloadQualityChecks()
        cellularQualityChecks()
        trackVideoModeChecks()
        playlistSortChecks()
        playlistSearchChecks()
        playlistPickerSearchChecks()
        videoLibraryChecks()
        libraryRowsChecks()
        artistSongRowsChecks()
        libraryVisibleIndicesChecks()
        libraryDownloadedChecks()
        libraryIndexChecks()
        favSyncChecks()
        queueDeduplicationChecks()
        biliFavChecks()
        favFolderPickerChecks()
        try await favoriteRequestChecks()
        favFolderToastChecks()
        favOutcomeChecks()
        gaiaChallengeChecks()
        commentLikeChecks()
        commentPostChecks()
        relationChecks()
        dataSaverChecks()
        queueReorderChecks()
        sleepTimerChecks()
        sleepFadeChecks()
        stopAfterQueueFiresChecks()
        cacheUsageMeterChecks()
        cacheWipePromptChecks()
        historyClearPromptChecks()
        playlistDeletePromptChecks()
        groupDeletePromptChecks()
        searchHistoryClearPromptChecks()
        downloadQueueClearPromptChecks()
        mergeDeletePromptChecks()
        cacheQuotaChangePromptChecks()
        unlikePlanChecks()
        cacheRemovePlanChecks()
        cacheDeletePromptChecks()
        likedBatchUnlikePromptChecks()
        cacheListPlanChecks()
        cachePlaybackPlanChecks()
        cacheRecentSortChecks()
        cacheListStoreChecks()
        searchFaceStoreChecks()
        crossfadeChecks()
        playNextChecks()
        insertNextChecks()
        removeQueueChecks()
        clearQueueChecks()
        removalToastChecks()
        queueRemovalPlanChecks()
        playlistUndoEligibleChecks()
        playlistDedupeUndoChecks()
        queuePlayNextPlanChecks()
        queueBatchMovePlanChecks()
        queueBatchMoveTopPlanChecks()
        batchDownloadPlanChecks()
        threadPagePlanChecks()
        reportReasonChecks()
        pinnedCommentChecks()
        commentSpaceMidChecks()
        descTimestampsChecks()
        creditsChecks()
        commentSegmentsChecks()
        emoteChecks()
        mentionChecks()
        pictureChecks()
        credentialVerdictChecks()
        queueSortChecks()
        videoGravityChecks()
        backdropChecks()
        abLoopChecks()
        bufferedChecks()
        clearPlayedChecks()
        nerdStatsChecks()
        subtitleChecks()
        subtitlePickChecks()
        subtitleTranslationChecks()
        subtitleOriginalLanChecks()
        subtitleLyricLinesChecks()
        streamCacheChecks()
        cachedAudioCidsChecks()
        trackVersionChecks()
        localPlayCounterChecks()
        statsResetChecks()
        signOutPromptChecks()
        try accountStateChecks()
        localLikeStoreChecks()
        likeUpsertingChecks()
        likeOrderChecks()
        localBiliFavStoreChecks()
        playlistCoverStoreChecks()
        playlistSortStoreChecks()
        playHistoryChecks()
        playHistoryRemoveChecks()
        historyUndoChecks()
        playlistDeleteUndoChecks()
        searchClearUndoChecks()
        searchRowDeleteUndoChecks()
        likedBatchUnlikeRestoreTitlesChecks()
        playlistCoverUndoChecks()
        playlistCoverReplaceUndoChecks()
        orphanCoverFileNameChecks()
        groupDeleteUndoChecks()
        groupUnassignUndoChecks()
        shazamClearUndoChecks()
        shazamRowDeleteUndoChecks()
        downloadQueueClearUndoChecks()
        downloadQueueCancelUndoChecks()
        cacheRowDeleteUndoChecks()
        downloadFailureUndoChecks()
        cacheBatchDeleteUndoChecks()
        cacheWipeUndoChecks()
        cacheQuotaChangeUndoChecks()
        favUnsubscribeUndoChecks()
        playHistoryGroupChecks()
        playHistoryTitleChecks()
        playHistoryPicChecks()
        failureAdvanceChecks()
        searchHistoryChecks()
        playSearchHistoryRemoveChecks()
        playHistorySearchChecks()
        playHistoryArtistChecks()
        biliDirectChecks()
        tagChecks()
        relatedDecodeChecks()
        rankingDecodeChecks()
        catalogRefreshChecks()
        await relatedRadioChecks()
        playbackModeChecks()
        volumeChecks()
        lyricScaleChecks()
        lyricsTranslationChecks()
        bilibiliLinkChecks()
        listenStatsChecks()
        listeningReportChecks()
        playlistOrderChecks()
        queueDurationSummaryChecks()
        remainingClockChecks()
        batchQueueIndicesChecks()
        localPlaylistStoreChecks()
        playlistMergeChecks()
        storeDeduplicateChecks()
        localLikeRemoteMergeChecks()
        seedIfEmptyChecks()
        signOutChecks()
        likeAddChecks()
        playlistPinChecks()
        batchLikeChecks()
        likedMergeChecks()
        likedReconcileChecks()
        likedPageChecks()
        songMatchHistoryChecks()
        historyRewriteChecks()
        brightnessDragChecks()
        volumeDragChecks()
        videoZoomChecks()
        seekScrubChecks()
        playlistBackupChecks()
        cloudBackupChecks()
        biliNavDecodeChecks()
        biliQRLoginChecks()
        searchScopeChecks()
        versionFilterChecks()
        queueStoreChecks()
        dailyMixChecks()
        supermixChecks()
        m3uChecks()
        m3uImportChecks()
        favSubStoreChecks()
        favSyncPlanChecks()
        hotChartChecks()
        appendedToastChecks()
        playlistGroupChecks()
        appendOverlapChecks()
        radioSourceCaptionChecks()
        queueOriginCaptionChecks()
        volumeMuteToggleChecks()
        volumeGlyphChecks()
        queueOrderChecks()
        queueLibraryAddCandidatesChecks()
        queueCatalogAddAdmissionsChecks()
        historyPlaybackTracksChecks()
        playlistPageReorderChecks()
        playlistGridColumnsChecks()
        smartDownloadPlanChecks()
        downloadQueueResumeChecks()
        downloadRetryPlanChecks()
        downloadAutoRetryPlanChecks()
        downloadAutoRetryDelayChecks()
        downloadNotifyBodyChecks()
        orphanCacheBvidsChecks()
        lyricsSearchChecks()
        lyricsPayloadChecks()
        statsCSVChecks()
        historyCSVChecks()
        hourHistogramChecks()
        dayTrendChecks()
        weekdayHistogramChecks()
        monthTrendChecks()
        recordsChecks()
        overviewChecks()
        firstListenChecks()
        countBucketsChecks()
        lastListenChecks()
        longestGapChecks()
        longestStreakChecks()
        playlistGroupStoreChecks()
        playlistDescriptionStoreChecks()
        colorSchemeChecks()
        loudnessMathChecks()
        loudnessStoreChecks()
        silenceMathChecks()
        silenceStoreChecks()
        widgetCommandChecks()
        trackLinkChecks()
        queueRemainderChecks()
        playlistDurationChecks()
        trackTimestampChecks()
        voiceQueryCleanupChecks()
        deepLinkBrowseParseChecks()
        roundTripDeepLinkChecks()
        playlistDeduplicationChecks()
        shortcutRouteChecks()
        keyboardRouteChecks()
        splitSidebarChecks()
        spotlightRouteChecks()
        spotlightCatalogChecks()
        activityCommandChecks()
        playlistSuggestionAdmissionsChecks()
        uniquePlaylistNameChecks()
        playbackInfoSnapshotChecks()
        favSyncScheduleChecks()
        songMatchPlanChecks()
        seasonShelfPlanChecks()
        routeResumeChecks()
        networkResumeChecks()
        karaokeSweepChecks()
        netEaseLyricsChecks()
        print("CORE PLAYBACK PASS")
    }

    /// feat 182 调度门：stale 按 syncedAt 年龄挑陈账(恰 6h 整算陈账,
    /// 锁 >= 算子;取值避开其他恰等位),保序;shouldRun 三门(开关、
    /// 陈账非空、零绑定)各自独立钉。
    static func favSyncScheduleChecks() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func binding(_ fid: String, age: TimeInterval) -> LocalFavSubStore.Binding {
            LocalFavSubStore.Binding(fid: fid, playlistName: "歌单-\(fid)", syncedAt: Date(timeIntervalSince1970: now.timeIntervalSince1970 - age))
        }
        let fresh = binding("f1", age: FavSyncSchedule.minInterval - 1)
        let staleOne = binding("f2", age: FavSyncSchedule.minInterval)
        let staleTwo = binding("f3", age: FavSyncSchedule.minInterval + 1)
        precondition(FavSyncSchedule.stale([fresh], now: now).isEmpty, "新鲜绑定不得判陈账")
        precondition(FavSyncSchedule.stale([staleOne], now: now).map(\.fid) == ["f2"], "恰 6h 整算陈账(>= 语义)")
        precondition(FavSyncSchedule.stale([fresh, staleOne, staleTwo], now: now).map(\.fid) == ["f2", "f3"], "陈账挑出保序")
        precondition(!FavSyncSchedule.shouldRun([fresh], now: now, autoOn: true), "全新鲜不得跑")
        precondition(!FavSyncSchedule.shouldRun([staleOne], now: now, autoOn: false), "关闸不得跑")
        precondition(!FavSyncSchedule.shouldRun([], now: now, autoOn: true), "零绑定不得跑")
        precondition(FavSyncSchedule.shouldRun([fresh, staleTwo], now: now, autoOn: true), "开关开+有陈账才跑")
    }

    /// feat 183 识曲裁定面：种子三支("t|a" 拆对 / "err|" 归失败 /
    /// "__nomatch__" 空手)；搜索词「标题 艺人」+ trim 承重 + 标题空
    /// 没得搜；判词三支走"可搜=成功"单一定义(成功但字段全空的形状
    /// 自动归未识别，不出现空白结果卡)。
    static func routeResumeChecks() {
        var playback = PlaybackState(duration: 60, lyricTimes: [])
        playback.pause(resumeOn: .device)
        precondition(!playback.consumeResume(.device), "already paused")
        playback.play()
        playback.pause(resumeOn: .device)
        precondition(!playback.consumeResume(.network), "unrelated event")
        precondition(playback.consumeResume(.device), "device reconnected")
        precondition(!playback.consumeResume(.device), "repeated connection")
        playback.play()
        playback.pause(resumeOn: .device)
        playback.pause()
        precondition(!playback.consumeResume(.device), "explicit pause overrides device loss")

        let suite = "coretest.routeresume.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalRouteResumePrefStore.isOn(defaults: defaults) == false,
                     "route resume must default off")
        LocalRouteResumePrefStore.save(true, defaults: defaults)
        precondition(LocalRouteResumePrefStore.isOn(defaults: defaults) == true,
                     "on choice must roundtrip")
        LocalRouteResumePrefStore.save(false, defaults: defaults)
        precondition(LocalRouteResumePrefStore.isOn(defaults: defaults) == false,
                     "off choice must roundtrip")
    }

    static func networkResumeChecks() {
        var playback = PlaybackState(duration: 60, lyricTimes: [])
        playback.play()
        playback.pause(resumeOn: .network)
        precondition(!playback.consumeResume(.device))
        precondition(playback.consumeResume(.network))
        precondition(!playback.consumeResume(.network))
        playback.play()
        playback.pause(resumeOn: .network)
        playback.play()
        precondition(!playback.consumeResume(.network), "manual play clears recovery")
        playback.pause(resumeOn: .interruption)
        playback.pause()
        precondition(!playback.consumeResume(.interruption), "timer cancels interruption resume")

        precondition(NetworkChangeSemantic.project(
            wasAvailable: true, isNowAvailable: false) == .wentOffline,
                     "available→unavailable projects wentOffline")
        precondition(NetworkChangeSemantic.project(
            wasAvailable: false, isNowAvailable: true) == .recovered,
                     "unavailable→available projects recovered")
        precondition(NetworkChangeSemantic.project(
            wasAvailable: true, isNowAvailable: true) == .unrelated,
                     "same-side posture change projects unrelated")
        precondition(NetworkChangeSemantic.project(
            wasAvailable: false, isNowAvailable: false) == .unrelated,
                     "double-offline projects unrelated")

        let suite = "coretest.networkresume.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalNetworkResumePrefStore.isOn(defaults: defaults) == false,
                     "network resume must default off")
        LocalNetworkResumePrefStore.save(true, defaults: defaults)
        precondition(LocalNetworkResumePrefStore.isOn(defaults: defaults) == true,
                     "on choice must roundtrip")
        LocalNetworkResumePrefStore.save(false, defaults: defaults)
        precondition(LocalNetworkResumePrefStore.isOn(defaults: defaults) == false,
                     "off choice must roundtrip")
    }

    static func songMatchPlanChecks() {
        let seeded = SongMatchPlan.parseSeed("晴天|周杰伦")
        precondition(seeded.title == "晴天" && seeded.artist == "周杰伦", "种子 t|a 拆对")
        let bare = SongMatchPlan.parseSeed("晴天")
        precondition(bare.title == "晴天" && bare.artist == nil, "无分隔符整串归标题")
        let failure = SongMatchPlan.parseSeed("err|网络中断")
        precondition(failure.title == nil && failure.errorMessage == "网络中断", "err| 前缀归失败")
        let noMatch = SongMatchPlan.parseSeed("__nomatch__")
        precondition(noMatch.title == nil && noMatch.errorMessage == nil, "__nomatch__ 空手归未识别")
        precondition(SongMatchPlan.searchText(seeded) == "晴天 周杰伦", "双参齐组「标题 艺人」")
        precondition(SongMatchPlan.searchText(SongMatchPlan.parseSeed("晴天| ")) == "晴天", "艺人纯空白当无艺人")
        precondition(SongMatchPlan.searchText(SongMatchPlan.parseSeed(" 晴天 ")) == "晴天", "标题 trim 承重")
        precondition(SongMatchPlan.searchText(SongMatchPlan.parseSeed("|周杰伦")) == nil, "标题空=没得搜")
        precondition(SongMatchPlan.searchText(noMatch) == nil, "未识别无搜索词")
        precondition(SongMatchPlan.verdictText(seeded) == nil, "可搜=成功面无文案")
        precondition(SongMatchPlan.verdictText(failure) == "识别失败：网络中断", "失败带说明")
        precondition(SongMatchPlan.verdictText(noMatch) == "没听出这是什么歌", "无 match 落未识别")
        precondition(SongMatchPlan.verdictText(SongMatchPlan.parseSeed("err|  ")) == "识别失败：服务不可用", "err 空说明落兜底文案")
    }

    /// feat 280 合集货架翻页纯计划：keep-first seasonId 去重盖重叠页
    /// 与同页内重复两支（计数按原始页算续页判定，去重不减输入）；
    /// hasMore >= 语义三边钉——短页(pageSize-1)假、恰等满页真、超满
    /// 页真（满页=API 末页信号只看下一页行数，与去重无关）；空页货
    /// 架原样判无更多；pageSize 参数穿透钉（种子侧门覆写小页容量）。
    static func seasonShelfPlanChecks() {
        func row(_ id: Int64, _ title: String) -> BiliSeasonSummary {
            BiliSeasonSummary(seasonId: id, title: title, total: 1, bvid: "BV\(id)")
        }
        let base = [row(1, "A"), row(2, "B")]
        let fullPage = Array(0..<BiliDirectClient.SeasonShelfPlan.pageSize).map { row(Int64($0), "s\($0)") }
        precondition(BiliDirectClient.SeasonShelfPlan.append(current: [], next: fullPage).hasMore,
                     "恰等满页判续页（>= 语义）")
        precondition(BiliDirectClient.SeasonShelfPlan.append(current: [], next: Array(fullPage.dropLast())).hasMore == false,
                     "短页即末页信号")
        precondition(BiliDirectClient.SeasonShelfPlan.append(current: [], next: fullPage + [row(99, "x")]).hasMore,
                     "超满页判续页")
        let overlap = BiliDirectClient.SeasonShelfPlan.append(
            current: base, next: [row(2, "B"), row(3, "C"), row(4, "D")])
        precondition(overlap.merged.map(\.seasonId) == [1, 2, 3, 4], "重叠页 keep-first 去重保序")
        precondition(!overlap.hasMore, "短页并入不判续页")
        let dupInside = BiliDirectClient.SeasonShelfPlan.append(
            current: [], next: [row(7, "X"), row(7, "Y")], pageSize: 5)
        precondition(dupInside.merged.map(\.seasonId) == [7], "同页重复留首")
        precondition(!dupInside.hasMore, "续页判定按原始页行数（去重不减输入）")
        let empty = BiliDirectClient.SeasonShelfPlan.append(current: base, next: [])
        precondition(empty.merged.map(\.seasonId) == [1, 2], "空页货架原样")
        precondition(!empty.hasMore, "空页判无更多")
        precondition(BiliDirectClient.SeasonShelfPlan.append(current: [], next: fullPage, pageSize: 2).hasMore,
                     "小页容量覆写生效")
    }

    /// feat 184 逐字歌词卡拉OK扫光：行窗=下一行起点(LRC 语义)，尾行
    /// 与乱序下一行(不前进)都落 +10s 兜底窗；点亮数=码点前缀插值，
    /// 端点语义钉死(now 恰等 start 全暗、恰等/越过 end 全亮)；插值
    /// 取样取二进制精确比例(0.25/0.75)避开不可精确表示的浮点；
    /// CJK 按 String.count 码点计=逐字扫光对中文逐字。
    static func karaokeSweepChecks() {
        let ordered = [
            LyricLine(time: "00:10.00", text: "first"),
            LyricLine(time: "00:20.00", text: "second"),
            LyricLine(time: "00:30.00", text: "third"),
        ]
        precondition(KaraokeSweep.lineEnd(in: ordered, at: 0) == 20, "行窗=下一行起点")
        precondition(KaraokeSweep.lineEnd(in: ordered, at: 2) == 40, "尾行落 +10s 兜底窗")
        let disordered = [
            LyricLine(time: "00:10.00", text: "later"),
            LyricLine(time: "00:05.00", text: "earlier"),
        ]
        precondition(KaraokeSweep.lineEnd(in: disordered, at: 0) == 20, "乱序下一行不前进也落兜底窗")
        precondition(KaraokeSweep.lineEnd(in: ordered, at: 9) == 0, "越界行窗归零不参与")
        let text = "ABCDE"
        precondition(KaraokeSweep.highlightedCount(length: text.count, start: 10, end: 20, now: 5) == 0, "now<start 全暗")
        precondition(KaraokeSweep.highlightedCount(length: text.count, start: 10, end: 20, now: 10) == 0, "恰等 start 全暗")
        precondition(KaraokeSweep.highlightedCount(length: text.count, start: 10, end: 20, now: 20) == 5, "恰等 end 全亮")
        precondition(KaraokeSweep.highlightedCount(length: text.count, start: 10, end: 20, now: 25) == 5, "越过 end 全亮")
        precondition(KaraokeSweep.highlightedCount(length: text.count, start: 10, end: 20, now: 12.5) == 1, "1/4 处亮 1")
        precondition(KaraokeSweep.highlightedCount(length: text.count, start: 10, end: 20, now: 17.5) == 3, "3/4 处亮 3")
        precondition(KaraokeSweep.highlightedCount(length: "晴天的歌".count, start: 0, end: 4, now: 1) == 1, "CJK 码点前缀插值")
        precondition(KaraokeSweep.highlightedCount(length: "".count, start: 10, end: 20, now: 15) == 0, "空行无字可亮")
        precondition(KaraokeSweep.highlightedCount(length: text.count, start: 10, end: 10, now: 10) == 5, "零宽窗开局即全亮")
    }

    /// feat 181 快照查询面：三支文案按门语义钉（空白标题→没有；
    /// 新鲜正播→正在播放；暂停→已暂停且不吃陈旧窗；陈旧正播→
    /// 可能还在），阈值取值避开恰等边界（严格阈值语义）；store
    /// 往返经隔离 suite 覆盖覆盖写与 nil 读。
    static func playbackInfoSnapshotChecks() {
        let suite = "coretest.playbackinfo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalNowPlayingInfo.infoText(now: 1000, defaults: defaults) == "没有正在播放的曲目",
                     "missing snapshot collapses to the no-playback sentence")
        LocalNowPlayingInfo.save(title: "晴天", artist: "周杰伦", isPlaying: true, at: 1000, defaults: defaults)
        precondition(LocalNowPlayingInfo.infoText(now: 1500, defaults: defaults) == "正在播放《晴天》· 周杰伦",
                     "fresh playing snapshot states playback directly")
        precondition(LocalNowPlayingInfo.infoText(now: 1899, defaults: defaults) == "正在播放《晴天》· 周杰伦",
                     "age 899 sits inside the freshness window and stays fresh")
        LocalNowPlayingInfo.save(title: "稻香", artist: "周杰伦", isPlaying: true, at: 1000, defaults: defaults)
        precondition(LocalNowPlayingInfo.infoText(now: 2000, defaults: defaults) == "可能还在播放《稻香》· 周杰伦",
                     "age past the window hedges instead of claiming playback")
        LocalNowPlayingInfo.save(title: "晴天", artist: "周杰伦", isPlaying: false, at: 1000, defaults: defaults)
        precondition(LocalNowPlayingInfo.infoText(now: 99000, defaults: defaults) == "已暂停《晴天》· 周杰伦",
                     "paused snapshots never age into hedged wording")
        LocalNowPlayingInfo.save(title: "   ", artist: "周杰伦", isPlaying: true, at: 1000, defaults: defaults)
        precondition(LocalNowPlayingInfo.infoText(now: 1100, defaults: defaults) == "没有正在播放的曲目",
                     "blank title collapses to no-playback through the save path")
        let snapshot = LocalNowPlayingInfo.snapshot(defaults: defaults)
        precondition(snapshot?.title == "   ", "roundtrip preserves the raw stored title")
        precondition(snapshot?.isPlaying == true)
        precondition(snapshot?.at == 1000)
        precondition(snapshot?.artist == "周杰伦")
    }

    /// Local play tally: increments are per-track, isolated to the injected
    /// defaults suite, and the count is readable back through count(for:).
    static func localPlayCounterChecks() {
        let suite = "coretest.playcount.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlayCounter.count(for: "BV1d6Et6WE8E", defaults: defaults) == 0, "fresh track starts at zero")
        precondition(LocalPlayCounter.increment(bvid: "BV1d6Et6WE8E", defaults: defaults) == 1)
        precondition(LocalPlayCounter.increment(bvid: "BV1d6Et6WE8E", defaults: defaults) == 2, "second play must bump to two")
        LocalPlayCounter.increment(bvid: "BV11113zgENH", defaults: defaults)
        precondition(LocalPlayCounter.count(for: "BV1d6Et6WE8E", defaults: defaults) == 2, "counts are per-track")
        precondition(LocalPlayCounter.counts(defaults: defaults)["BV11113zgENH"] == 1, "other track's count stays independent")
    }

    /// feat 334 重置收听统计: 清零返回快照且摘净, 合并撤销逐键取大
    /// (两侧只增不衰), 文案单源钉死。混合键组期望按规则逐组枚举。
    static func statsResetChecks() {
        let suite = "coretest.statsreset.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        // clearAll round-trip: snapshot echoes the pre-wipe tally, store is empty after.
        LocalPlayCounter.increment(bvid: "BV1d6Et6WE8E", defaults: defaults)
        LocalPlayCounter.increment(bvid: "BV1d6Et6WE8E", defaults: defaults)
        LocalPlayCounter.increment(bvid: "BV11113zgENH", defaults: defaults)
        let snapshot = LocalPlayCounter.clearAll(defaults: defaults)
        precondition(snapshot == ["BV1d6Et6WE8E": 2, "BV11113zgENH": 1], "the wipe echoes the full pre-reset tally")
        precondition(LocalPlayCounter.counts(defaults: defaults).isEmpty, "the tally is empty right after the wipe")
        precondition(LocalPlayCounter.count(for: "BV1d6Et6WE8E", defaults: defaults) == 0, "a wiped track starts back at zero")

        // Merge rules, each enumerated on its own key group:
        // a = snapshot-only row comes back verbatim (counts() mirror is empty).
        // b = both sides, snapshot heavier -> snapshot wins.
        // c = both sides, fresh post-wipe plays heavier -> fresh wins.
        // d = fresh-only row survives untouched.
        let merged = ListenStats.undoStatsMerge(
            snapshot: ["BVa1": 3, "BVb2": 4, "BVc3": 1],
            current: ["BVb2": 2, "BVc3": 5, "BVd4": 7])
        precondition(merged == ["BVa1": 3, "BVb2": 4, "BVc3": 5, "BVd4": 7],
                     "max over the two monotone sides is their lossless union")
        precondition(ListenStats.undoStatsMerge(snapshot: [:], current: merged) == merged,
                     "an empty snapshot degenerates to the fresh tally")
        precondition(ListenStats.undoStatsMerge(snapshot: snapshot, current: [:]) == snapshot,
                     "an empty post-wipe tally hands back the snapshot whole")

        // Prompt + undo message wordings are single-source pinned.
        precondition(PlaybackState.StatsResetPrompt.confirmTitle() == "重置收听统计？", "the title is a fixed question")
        precondition(PlaybackState.StatsResetPrompt.confirmMessage(count: 3) == "将清零 3 首歌曲的累计播放次数，不可恢复（时段与趋势记录保留）。",
                     "the message names the song count and what survives the wipe")
        precondition(PlaybackState.StatsResetPrompt.actionLabel() == "重置收听统计", "the confirm key matches the menu wording")
        precondition(PlaybackState.statsResetUndoMessage(count: 12) == "已重置 12 首歌曲的收听统计", "the undo pill names the song count")
    }

    /// feat 347 退出登录确认迁 284 pending 闸三件套 (334 StatsResetPrompt
    /// 同族第二成员)。闸与确认腿是 model/UI 域, core 可钉面 = 文案三件
    /// 单源——确认键与账号页凭据行菜单按钮同词。perform 行为面 (清两键+
    /// 落旗+回执 hadAny) 已被 252 的钉组覆盖, 不重钉。
    static func signOutPromptChecks() {
        precondition(PlaybackState.SignOutPrompt.confirmTitle() == "退出登录？", "the title is a fixed question")
        precondition(PlaybackState.SignOutPrompt.confirmMessage() == "将清除本机保存的 SESSDATA 与 bili_jct。登录后解锁的功能（CC 字幕、评论点赞、收藏）回到未登录形状。",
                     "the message names the keys wiped and what reverts to the logged-out shape")
        precondition(PlaybackState.SignOutPrompt.actionLabel() == "退出登录", "the confirm key matches the menu wording")
    }

    static func accountStateChecks() throws {
        let suite = "coretest.account.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let song = DemoTrack.bilibiliSample
        let video = song.bvid
        defaults.set("private", forKey: BiliSessdataKey.storageKey)
        defaults.set("private", forKey: BiliJctKey.storageKey)
        defaults.set("private", forKey: "playlist_cloud_backup_token")
        defaults.set([video: 3], forKey: LocalPlayCounter.storageKey)
        defaults.set(["A": [video]], forKey: LocalPlaylistStore.storageKey)
        LocalPlayHistory.record(bvid: video, cid: song.cid, defaults: defaults)
        LocalSearchHistory.save(["query"], defaults: defaults)
        LocalTrackVideoStore.save([[video, "Video"]], defaults: defaults)
        _ = LocalQueueStore.save(tracks: [song.asVideo], index: 0, shuffledOrder: [0], defaults: defaults)
        let snapshot = try MusicCloudState.capture(tracks: [song], defaults: defaults)
        let bytes = try MusicCloudState.data(snapshot)
        precondition(!String(decoding: bytes, as: UTF8.self).contains("private"))
        let remote = try JSONSerialization.jsonObject(with: bytes) as! MusicCloudState.Object
        let restored = try MusicCloudState.tracks(in: remote)
        precondition(restored.first?.mediaID == song.mediaID)
        try MusicCloudState.restore([:], defaults: defaults)
        precondition(LocalQueueStore.load(defaults: defaults) == nil)
        precondition(defaults.string(forKey: BiliSessdataKey.storageKey) == "private")
        try MusicCloudState.restore(remote, defaults: defaults)
        precondition(LocalQueueStore.load(defaults: defaults)?.tracks.first?.continuesVideo == true)
        precondition(LocalTrackVideoStore.pairs(defaults: defaults) == [[video, "Video"]])
        precondition(LocalSearchHistory.all(defaults: defaults) == ["query"])
        precondition(LocalPlayHistory.partSnapshots(defaults: defaults)[video] == song.cid)
        var server = remote
        server[LocalPlayCounter.storageKey] = [video: 12]
        server[LocalPlaylistStore.storageKey] = ["A": [video], "B": ["BV11113zgENH"]]
        var local = remote
        local[LocalPlaylistStore.storageKey] = ["A": [video, "BV1FT30Orph0"]]
        let merged = try MusicCloudState.merged(local: local, remote: server, base: remote)
        try MusicCloudState.restore(merged, defaults: defaults)
        precondition(LocalPlayCounter.count(for: video, defaults: defaults) == 12)
        precondition(LocalPlaylistStore.contains(bvid: "BV1FT30Orph0", name: "A", defaults: defaults))
        precondition(LocalPlaylistStore.contains(bvid: "BV11113zgENH", name: "B", defaults: defaults))
        // Concurrent edits preserve both additions, and a removed video stays removed even
        // if the other device kept an older reference to a specific part of that video.
        var other = remote
        other[LocalPlaylistStore.storageKey] = ["A": [video + "#cid=42", "BV11113zgENH"]]
        local[LocalPlaylistStore.storageKey] = ["A": ["BV1FT30Orph0"]]
        let concurrent = try MusicCloudState.merged(local: local, remote: other, base: remote)
        let lists = concurrent[LocalPlaylistStore.storageKey] as? [String: [String]]
        precondition(lists?["A"] == ["BV1FT30Orph0", "BV11113zgENH"])
        let first = try MusicCloudState.merged(local: local, remote: other, base: [:])
        let firstLists = first[LocalPlaylistStore.storageKey] as? [String: [String]]
        precondition(firstLists?["A"] == ["BV1FT30Orph0", video + "#cid=42", "BV11113zgENH"])
        let deleted = try MusicCloudState.merged(local: server, remote: remote, base: server)
        precondition(MusicCloudState.equal(deleted, remote))
        do {
            try MusicCloudState.restore([BiliSessdataKey.storageKey: "bad"], defaults: defaults)
            preconditionFailure("credentials cannot be restored from a cloud snapshot")
        } catch MusicCloudState.Failure.invalid {}
    }

    /// Local like set: toggling flips the state and persists it, per-track,
    /// isolated to the injected defaults suite.
    static func localLikeStoreChecks() {
        let suite = "coretest.likes.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(!LocalLikeStore.isLiked("BV1d6Et6WE8E", defaults: defaults), "fresh track starts unliked")
        precondition(LocalLikeStore.toggle("BV1d6Et6WE8E", defaults: defaults), "the first toggle likes the track")
        precondition(LocalLikeStore.isLiked("BV1d6Et6WE8E", defaults: defaults), "the like persists in the store")
        precondition(!LocalLikeStore.toggle("BV1d6Et6WE8E", defaults: defaults), "a second toggle unlikes")
        precondition(!LocalLikeStore.isLiked("BV1d6Et6WE8E", defaults: defaults))
        LocalLikeStore.toggle("BV11113zgENH", defaults: defaults)
        precondition(LocalLikeStore.isLiked("BV11113zgENH", defaults: defaults), "likes are per-track")
        precondition(!LocalLikeStore.isLiked("BV1d6Et6WE8E", defaults: defaults), "other track's like stays independent")
    }

    /// Like-ingest pure function (upserting): blank keys pass through,
    /// a new key tops the list, and a re-like lifts the existing row to
    /// the top instead of duplicating it.
    static func likeUpsertingChecks() {
        precondition(LocalLikeStore.upserting("", into: ["A", "B"]) == ["A", "B"], "a blank key is inert")
        precondition(LocalLikeStore.upserting("C", into: []) == ["C"], "an empty store grows from the new key")
        precondition(LocalLikeStore.upserting("A", into: ["B", "C"]) == ["A", "B", "C"], "a new key tops the order")
        precondition(LocalLikeStore.upserting("B", into: ["A", "B", "C"]) == ["B", "A", "C"], "a re-like lifts the row to the top")
    }

    /// Local like order + title snapshot: liking keeps a newest-first
    /// order for the liked-songs page, re-liking moves the row to the
    /// top, the title snapshot rides along on like and strips on unlike,
    /// orphan rows fall back to the raw bvid, and clearAll empties both
    /// tables.
    static func likeOrderChecks() {
        let suite = "coretest.likeorder.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        LocalLikeStore.toggle("BVlikeA", title: "晴天", defaults: defaults)
        LocalLikeStore.toggle("BVlikeB", title: "稻香", defaults: defaults)
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["BVlikeB", "BVlikeA"], "newest like sits first")
        precondition(LocalLikeStore.title(for: "BVlikeA", defaults: defaults) == "晴天", "like captures the title snapshot")
        LocalLikeStore.toggle("BVlikeA", defaults: defaults)
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["BVlikeB"], "unlike removes the row")
        precondition(LocalLikeStore.title(for: "BVlikeA", defaults: defaults) == "BVlikeA", "unlike strips the snapshot, raw bvid fallback")
        LocalLikeStore.toggle("BVlikeA", defaults: defaults)
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["BVlikeA", "BVlikeB"], "re-like moves the row to the top")
        precondition(LocalLikeStore.title(for: "BVlikeA", defaults: defaults) == "BVlikeA", "re-like without a title keeps the raw bvid")
        defaults.set(["", "BVlegacy", "BVlikeA"], forKey: LocalLikeStore.storageKey)
        LocalLikeStore.clearAll(defaults: defaults)
        precondition(LocalLikeStore.ordered(defaults: defaults).isEmpty, "clearAll empties the entries")
        precondition(LocalLikeStore.liked(defaults: defaults).isEmpty, "clearAll empties the set view")
    }

    /// Bilibili-fav echo set (feat 179): inserting a bvid persists and
    /// reads back through the store, a duplicate insert is idempotent (the
    /// B站 side treats repeat add=1 as success, so the mirror follows),
    /// an empty key is refused net-zero, clearAll empties the table, and
    /// the mutating insert composes with the pure inserting — mirroring
    /// LocalLikeStore's read-modify-write idiom.
    static func localBiliFavStoreChecks() {
        let suite = "coretest.bilifav.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(!LocalBiliFavStore.isFavoured("BV1d6Et6WE8E", defaults: defaults), "fresh track starts unfavoured")
        LocalBiliFavStore.insert("BV1d6Et6WE8E", defaults: defaults)
        precondition(LocalBiliFavStore.isFavoured("BV1d6Et6WE8E", defaults: defaults), "the insert persists in the store")
        LocalBiliFavStore.insert("BV1d6Et6WE8E", defaults: defaults)
        precondition(LocalBiliFavStore.favoured(defaults: defaults) == ["BV1d6Et6WE8E"], "a duplicate insert stays a single row")
        LocalBiliFavStore.insert("", defaults: defaults)
        precondition(LocalBiliFavStore.favoured(defaults: defaults) == ["BV1d6Et6WE8E"], "an empty key is refused net-zero")
        var set = LocalBiliFavStore.favoured(defaults: defaults)
        set = LocalBiliFavStore.inserting("BV11113zgENH", into: set)
        LocalBiliFavStore.save(set, defaults: defaults)
        precondition(LocalBiliFavStore.favoured(defaults: defaults) == ["BV1d6Et6WE8E", "BV11113zgENH"],
                     "the pure composing path lands the same store")
        precondition(LocalBiliFavStore.inserting("BV1d6Et6WE8E", into: set) == set, "inserting on a present key is a no-op")
        LocalBiliFavStore.clearAll(defaults: defaults)
        precondition(LocalBiliFavStore.favoured(defaults: defaults).isEmpty, "clearAll empties the echo set")
    }

    /// Playlist custom covers (LocalPlaylistCoverStore): a fresh playlist
    /// has no cover, the set URL round-trips, resetting overwrites, a
    /// blank URL removes the entry (净零), remove on a missing key is a
    /// no-op, corrupted empty entries read as nil, per-playlist keys stay
    /// independent, rename migrates the cover key (a coverless playlist is
    /// a no-op), and clearAll empties the table.
    static func playlistCoverStoreChecks() {
        let suite = "coretest.covers.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        let art = "https://i0.hdslb.com/bfs/music/cover1.jpg"
        let other = "https://i0.hdslb.com/bfs/music/cover2.jpg"
        precondition(LocalPlaylistCoverStore.cover(for: "夜间歌单", defaults: defaults) == nil, "a fresh playlist has no cover")
        let first = LocalPlaylistCoverStore.set(art, for: "夜间歌单", defaults: defaults)
        precondition(first == art, "set returns the effective URL string")
        precondition(LocalPlaylistCoverStore.cover(for: "夜间歌单", defaults: defaults) == URL(string: art), "the cover persists and decodes to a URL")
        LocalPlaylistCoverStore.set(other, for: "夜间歌单", defaults: defaults)
        precondition(LocalPlaylistCoverStore.cover(for: "夜间歌单", defaults: defaults) == URL(string: other), "resetting overwrites the old cover")
        LocalPlaylistCoverStore.set("   ", for: "夜间歌单", defaults: defaults)
        precondition(LocalPlaylistCoverStore.cover(for: "夜间歌单", defaults: defaults) == nil, "a blank URL removes the entry")
        LocalPlaylistCoverStore.remove(for: "夜间歌单", defaults: defaults)
        precondition(LocalPlaylistCoverStore.all(defaults: defaults).isEmpty, "remove replays as a no-op")
        defaults.set(["幽灵歌单": ""], forKey: LocalPlaylistCoverStore.storageKey)
        precondition(LocalPlaylistCoverStore.cover(for: "幽灵歌单", defaults: defaults) == nil, "a corrupted empty entry reads as no cover")
        precondition(LocalPlaylistCoverStore.all(defaults: defaults).isEmpty, "the defensive read drops the corrupted entry")
        LocalPlaylistCoverStore.set(art, for: "甲歌单", defaults: defaults)
        LocalPlaylistCoverStore.set(other, for: "乙歌单", defaults: defaults)
        precondition(LocalPlaylistCoverStore.cover(for: "甲歌单", defaults: defaults) == URL(string: art) && LocalPlaylistCoverStore.cover(for: "乙歌单", defaults: defaults) == URL(string: other), "covers are per-playlist")
        LocalPlaylistCoverStore.renameCover(from: "甲歌单", to: "丙歌单", defaults: defaults)
        precondition(LocalPlaylistCoverStore.cover(for: "甲歌单", defaults: defaults) == nil && LocalPlaylistCoverStore.cover(for: "丙歌单", defaults: defaults) == URL(string: art), "renaming migrates the cover key")
        LocalPlaylistCoverStore.renameCover(from: "缺席歌单", to: "丁歌单", defaults: defaults)
        precondition(LocalPlaylistCoverStore.all(defaults: defaults).count == 2, "renaming a coverless playlist is a no-op")
        LocalPlaylistCoverStore.clearAll(defaults: defaults)
        precondition(LocalPlaylistCoverStore.all(defaults: defaults).isEmpty, "clearAll empties the table")
        let caches = URL(fileURLWithPath: "/tmp/cache-sandbox", isDirectory: true)
        let coverURL = LocalPlaylistCoverStore.photoCoverFileURL(in: caches, uuid: "abc-123")
        precondition(coverURL == caches.appendingPathComponent("playlist-covers", isDirectory: true).appendingPathComponent("abc-123.png"), "photo cover lands under playlist-covers/<uuid>.png")
        precondition(coverURL.lastPathComponent == "abc-123.png" && coverURL.deletingLastPathComponent().lastPathComponent == "playlist-covers", "the folder is playlist-covers and the file keeps the uuid")
        precondition(LocalPlaylistCoverStore.photoCoverFileURL(in: caches, uuid: "def-456") != coverURL, "a second uuid gets its own path")
    }

    /// feat 257 LocalPlaylistSortStore: the per-playlist sort menu's memory
    /// — fresh playlists read nil, the pick persists, custom is a legal
    /// persisted value, unknown/empty raw values read as absent (defensive
    /// all), rename migrates the key (absent/same-name are no-ops), and
    /// clearAll empties the table.
    static func playlistSortStoreChecks() {
        let suite = "coretest.sorts.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistSortStore.sortKey(for: "夜间歌单", defaults: defaults) == nil, "a fresh playlist has no sort memory")
        precondition(LocalPlaylistSortStore.set(.title, for: "夜间歌单", defaults: defaults) == "title", "set returns the raw spelling")
        precondition(LocalPlaylistSortStore.sortKey(for: "夜间歌单", defaults: defaults) == .title, "the sort choice persists")
        LocalPlaylistSortStore.set(.artist, for: "夜间歌单", defaults: defaults)
        precondition(LocalPlaylistSortStore.sortKey(for: "夜间歌单", defaults: defaults) == .artist, "a new choice overwrites")
        LocalPlaylistSortStore.set(.custom, for: "夜间歌单", defaults: defaults)
        precondition(LocalPlaylistSortStore.sortKey(for: "夜间歌单", defaults: defaults) == .custom, "custom is a legal persisted value")
        defaults.set(["幽灵歌单": "bogus", "空值歌单": "", "夜间歌单": "custom"], forKey: LocalPlaylistSortStore.storageKey)
        precondition(LocalPlaylistSortStore.sortKey(for: "幽灵歌单", defaults: defaults) == nil, "an unknown raw value reads as absent")
        precondition(LocalPlaylistSortStore.sortKey(for: "空值歌单", defaults: defaults) == nil, "an empty raw value reads as absent")
        precondition(LocalPlaylistSortStore.sortKey(for: "夜间歌单", defaults: defaults) == .custom, "the defensive read keeps valid rows")
        LocalPlaylistSortStore.set(.duration, for: "甲歌单", defaults: defaults)
        LocalPlaylistSortStore.renameSort(from: "甲歌单", to: "丙歌单", defaults: defaults)
        precondition(LocalPlaylistSortStore.sortKey(for: "甲歌单", defaults: defaults) == nil && LocalPlaylistSortStore.sortKey(for: "丙歌单", defaults: defaults) == .duration, "renaming migrates the sort key")
        LocalPlaylistSortStore.renameSort(from: "缺席歌单", to: "丁歌单", defaults: defaults)
        precondition(LocalPlaylistSortStore.all(defaults: defaults).count == 2, "renaming a keyless playlist is a no-op")
        LocalPlaylistSortStore.renameSort(from: "丙歌单", to: "丙歌单", defaults: defaults)
        precondition(LocalPlaylistSortStore.all(defaults: defaults).count == 2, "a same-name rename is a no-op")
        LocalPlaylistSortStore.clearAll(defaults: defaults)
        precondition(LocalPlaylistSortStore.all(defaults: defaults).isEmpty, "clearAll empties the table")
    }

    /// LocalQualityStore: nil until chosen, the pick persists, and clearing
    /// returns to the no-preference default.
    static func qualityStoreChecks() {
        let suite = "coretest.quality.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        // LocalQualityStore mirrors the play-counter store: nil until chosen,
        // the pick persists, and clearing returns to the no-preference default.
        precondition(LocalQualityStore.quality(defaults: defaults) == nil, "a fresh install has no quality preference")
        LocalQualityStore.save(116, defaults: defaults)
        precondition(LocalQualityStore.quality(defaults: defaults) == 116, "the chosen tier persists")
        LocalQualityStore.save(80, defaults: defaults)
        precondition(LocalQualityStore.quality(defaults: defaults) == 80, "a new tier overwrites")
        LocalQualityStore.clear(defaults: defaults)
        precondition(LocalQualityStore.quality(defaults: defaults) == nil, "clearing returns to the default choice")

        // LocalAudioQualityStore mirrors the video tier store with its own
        // key: the DASH audio id persists and clears the same way.
        precondition(LocalAudioQualityStore.quality(defaults: defaults) == nil, "a fresh install has no audio quality preference")
        LocalAudioQualityStore.save(30280, defaults: defaults)
        precondition(LocalAudioQualityStore.quality(defaults: defaults) == 30280, "the audio id persists")
        LocalAudioQualityStore.save(30216, defaults: defaults)
        precondition(LocalAudioQualityStore.quality(defaults: defaults) == 30216, "a new audio id overwrites")
        LocalAudioQualityStore.clear(defaults: defaults)
        precondition(LocalAudioQualityStore.quality(defaults: defaults) == nil, "clearing returns to the default audio choice")
    }

    /// Download quality (feat 154): the store persists an explicit tier
    /// under its own key and culls anything off the DASH audio ladder;
    /// the plan's fallback chain is pinned rule by rule — an explicit
    /// download tier wins, nil follows the streaming quality, and when
    /// neither names a tier the resolver's default applies.
    static func downloadQualityChecks() {
        let suite = "coretest.downloadquality.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalDownloadQualityStore.quality(defaults: defaults) == nil, "a fresh install follows the streaming quality")
        LocalDownloadQualityStore.save(30280, defaults: defaults)
        precondition(LocalDownloadQualityStore.quality(defaults: defaults) == 30280, "the download tier persists")
        LocalDownloadQualityStore.save(30216, defaults: defaults)
        precondition(LocalDownloadQualityStore.quality(defaults: defaults) == 30216, "a new download tier overwrites")
        LocalDownloadQualityStore.save(999, defaults: defaults)
        precondition(LocalDownloadQualityStore.quality(defaults: defaults) == nil, "an unknown tier folds back to following")
        LocalDownloadQualityStore.clear(defaults: defaults)
        precondition(LocalDownloadQualityStore.quality(defaults: defaults) == nil, "clearing returns to following")

        // Plan chain, one rule per group: explicit tier beats streaming,
        // nil follows streaming, both nil rides the resolver default,
        // and an off-ladder download tier is treated as follow.
        precondition(DownloadQualityPlan.audioID(downloadTier: 30232, streamTier: 30280) == 30232, "an explicit download tier wins over the streaming quality")
        precondition(DownloadQualityPlan.audioID(downloadTier: nil, streamTier: 30280) == 30280, "following resolves to the streaming tier")
        precondition(DownloadQualityPlan.audioID(downloadTier: nil, streamTier: nil) == nil, "both unset rides the resolver default")
        precondition(DownloadQualityPlan.audioID(downloadTier: 999, streamTier: 30216) == 30216, "an off-ladder download tier falls through to streaming")
    }

    /// 171 蜂窝独立音质档: the cellular store mirrors the Wi-Fi store's
    /// raw tolerance (fresh install follows, persists, overwrites, zeroed
    /// folds back), and the resolution chain lets an explicit cellular
    /// tier win only on an expensive link while the data saver keeps the
    /// final say. One rule per group.
    static func cellularQualityChecks() {
        let suite = "coretest.cellularquality.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalCellularQualityStore.quality(defaults: defaults) == nil, "a fresh install follows the Wi-Fi tier")
        LocalCellularQualityStore.save(30216, defaults: defaults)
        precondition(LocalCellularQualityStore.quality(defaults: defaults) == 30216, "the cellular tier persists")
        LocalCellularQualityStore.save(30280, defaults: defaults)
        precondition(LocalCellularQualityStore.quality(defaults: defaults) == 30280, "a new cellular tier overwrites")
        LocalCellularQualityStore.save(0, defaults: defaults)
        precondition(LocalCellularQualityStore.quality(defaults: defaults) == nil, "a zeroed store folds back to following")
        LocalCellularQualityStore.clear(defaults: defaults)
        precondition(LocalCellularQualityStore.quality(defaults: defaults) == nil, "clearing returns to following")

        // Resolution chain, one rule per group: the cellular tier wins
        // only while the link is expensive; unset keeps following; the
        // cellular pick can supply a tier the Wi-Fi side never named.
        precondition(PlaybackState.resolvedStreamAudioID(requested: 30280, cellular: 30216, isExpensive: true) == 30216, "an explicit cellular tier wins on an expensive link")
        precondition(PlaybackState.resolvedStreamAudioID(requested: 30280, cellular: 30216, isExpensive: false) == 30280, "Wi-Fi keeps the Wi-Fi tier even with a cellular pick saved")
        precondition(PlaybackState.resolvedStreamAudioID(requested: 30280, cellular: nil, isExpensive: true) == 30280, "an unset cellular pick follows the Wi-Fi tier on cellular")
        precondition(PlaybackState.resolvedStreamAudioID(requested: nil, cellular: 30216, isExpensive: true) == 30216, "a cellular pick supplies a tier when the Wi-Fi side has none")
        precondition(PlaybackState.resolvedStreamAudioID(requested: nil, cellular: nil, isExpensive: true) == nil, "both unset rides the resolver default")
        // Feeding order: the resolved tier enters dataSaverAudioID as its
        // requested tier, so the saver still forces the low tier while an
        // idle saver lets the cellular pick stand.
        let saved = PlaybackState.resolvedStreamAudioID(requested: 30280, cellular: 30216, isExpensive: true)
        precondition(PlaybackState.dataSaverAudioID(dataSaverOn: true, isExpensive: true, requested: saved, lowID: 30216) == 30216, "the data saver still forces the low tier after the cellular pick resolves")
        precondition(PlaybackState.dataSaverAudioID(dataSaverOn: false, isExpensive: true, requested: saved, lowID: 30216) == 30216, "an idle saver lets the cellular pick stand on an expensive link")
    }

    /// feat 348 每曲形态记忆: the pair store keys by "bvid#cid", the last
    /// entry for a key wins, an unparsable mode reads as never-recorded,
    /// re-recording moves the key to the tail, and the cap trims the front
    /// so the store stays bounded. Store checks run in an isolated suite.
    static func trackVideoModeChecks() {
        let suite = "coretest.trackvideo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        // Key shape: one rule per group.
        precondition(PlaybackState.trackVideoKey(cid: 3, bvid: "BV1x") == "BV1x#3", "the key is bvid#cid")
        precondition(PlaybackState.trackVideoKey(cid: 0, bvid: "BVx") == "BVx#0", "a zero cid still forms a well-defined key")

        // Remembered lookup, one rule per group.
        precondition(PlaybackState.rememberedTrackVideoMode(pairs: [], key: "k") == nil, "an empty store remembers nothing")
        precondition(PlaybackState.rememberedTrackVideoMode(pairs: [["other", "Song"]], key: "k") == nil, "an unrecorded key remembers nothing")
        precondition(PlaybackState.rememberedTrackVideoMode(pairs: [["k", "Video"]], key: "k") == "Video", "a single pair is the memory")
        precondition(PlaybackState.rememberedTrackVideoMode(pairs: [["k", "Song"], ["k", "Video"]], key: "k") == "Video", "the last entry for a key wins")
        precondition(PlaybackState.rememberedTrackVideoMode(pairs: [["k", "Song"], ["k", "Video"], ["j", "Song"]], key: "k") == "Video", "later unrelated keys do not overwrite")
        precondition(PlaybackState.rememberedTrackVideoMode(pairs: [["k", "1080p"]], key: "k") == nil, "an unparsable mode reads as never-recorded")
        precondition(PlaybackState.rememberedTrackVideoMode(pairs: [["k"]], key: "k") == nil, "a malformed pair is skipped")

        // Apply rules, one rule per group.
        let first = PlaybackState.applyTrackVideoMode(pairs: [], key: "k", mode: "Song", cap: 300)
        precondition(first == [["k", "Song"]], "a first record appends")
        let re = PlaybackState.applyTrackVideoMode(pairs: [["k", "Song"], ["j", "Video"]], key: "k", mode: "Video", cap: 300)
        precondition(re == [["j", "Video"], ["k", "Video"]], "re-recording moves the key to the tail without duplicating")
        let unknown = PlaybackState.applyTrackVideoMode(pairs: [["k", "Song"]], key: "k", mode: "1080p", cap: 300)
        precondition(unknown == [["k", "Song"]], "an unparsable mode leaves the store untouched")
        let trimmed = PlaybackState.applyTrackVideoMode(pairs: [["a", "Song"], ["b", "Video"], ["c", "Song"]], key: "d", mode: "Video", cap: 3)
        precondition(trimmed == [["b", "Video"], ["c", "Song"], ["d", "Video"]], "the cap trims the oldest entries from the front")
        let clamped = PlaybackState.applyTrackVideoMode(pairs: [["a", "Song"], ["b", "Video"]], key: "c", mode: "Song", cap: 0)
        precondition(clamped == [["c", "Song"]], "a cap under 1 clamps to keeping only the newest entry")

        // Store roundtrip in an isolated suite.
        precondition(LocalTrackVideoStore.pairs(defaults: defaults) == [], "a fresh install has no track memories")
        LocalTrackVideoStore.save([["BVx#3", "Song"]], defaults: defaults)
        precondition(LocalTrackVideoStore.pairs(defaults: defaults) == [["BVx#3", "Song"]], "the pair array persists")
        LocalTrackVideoStore.clear(defaults: defaults)
        precondition(LocalTrackVideoStore.pairs(defaults: defaults) == [], "clearing returns to no memories")
    }

    /// Playlist "Sort by" (PlaybackState.playlistSorted): custom passes the
    /// stored order through untouched, title and artist sort case-
    /// insensitively ascending, duration sorts shortest-first, and ties
    /// keep the stored order (Swift's sort is stable).
    static func playlistSortChecks() {
        let rows: [(index: Int, title: String, artist: String, duration: Double)] = [
            (index: 0, title: "Night", artist: "zhou", duration: 226),
            (index: 1, title: "apple", artist: "charlie", duration: 181),
            (index: 2, title: "Anaconda", artist: "nicki", duration: 260),
            (index: 3, title: "berry", artist: "Chen", duration: 226)
        ]
        precondition(PlaybackState.playlistSorted(rows, key: .custom) == [0, 1, 2, 3], "custom order passes through untouched")
        precondition(PlaybackState.playlistSorted(rows, key: .title) == [2, 1, 3, 0], "title sorts case-insensitively ascending")
        precondition(PlaybackState.playlistSorted(rows, key: .artist) == [1, 3, 2, 0], "artist sorts case-insensitively ascending")
        precondition(PlaybackState.playlistSorted(rows, key: .duration) == [1, 0, 3, 2], "duration sorts shortest-first")
        // Ties fall back to the stored order: 226 appears twice and the
        // earlier row keeps its slot (stable sort).
        let tied = PlaybackState.playlistSorted(rows, key: .duration)
        precondition(tied.firstIndex(of: 0)! < tied.firstIndex(of: 3)!, "duration ties keep the stored order")
        precondition(PlaybackState.playlistSorted([], key: .title) == [], "an empty playlist sorts to nothing")
        // 278's stats keys ride the bvid stats the library sheet uses: the
        // parallel bvids array resolves each row's bvid by catalog index,
        // recent ranks by history order with never-played rows trailing in
        // title order, and plays ranks count-descending with title ties.
        // Both degrade to title-ascending when their stats are absent.
        let bvids = ["bva", "bvb", "bvc", "bvd"]
        precondition(PlaybackState.playlistSorted(rows, key: .recent, bvids: bvids, recentBvids: ["bvc", "bva"]) == [2, 0, 1, 3], "recent ranks by history order and trails never-played rows in title order")
        precondition(PlaybackState.playlistSorted(rows, key: .recent, bvids: bvids, recentBvids: ["bvd"]) == [3, 2, 1, 0], "a single recent entry lifts its row and trails the rest by title")
        precondition(PlaybackState.playlistSorted(rows, key: .plays, bvids: bvids, counts: ["bva": 5, "bvb": 9, "bvc": 5, "bvd": 0]) == [1, 2, 0, 3], "plays ranks count-descending with title ties")
        precondition(PlaybackState.playlistSorted(rows, key: .recent, bvids: bvids) == [2, 1, 3, 0], "recent with no history degrades to title-ascending")
        precondition(PlaybackState.playlistSorted(rows, key: .plays, bvids: bvids) == [2, 1, 3, 0], "plays with no counts degrades to title-ascending")
    }

    /// Playlist multi-select (PlaybackState.batchQueueIndices): an empty
    /// selection acts on nothing, the projection returns the checked rows in
    /// the playlist's stored sequence regardless of check order, a selection
    /// index that no longer matches a stored row drops silently, and the
    /// full selection reproduces the stored order itself.
    static func batchQueueIndicesChecks() {
        let rows: [(index: Int, title: String, artist: String, duration: Double)] = [
            (index: 5, title: "Night", artist: "zhou", duration: 226),
            (index: 2, title: "apple", artist: "charlie", duration: 181),
            (index: 9, title: "Anaconda", artist: "nicki", duration: 260),
            (index: 7, title: "berry", artist: "Chen", duration: 226)
        ]
        precondition(PlaybackState.batchQueueIndices(rows: rows, selected: []) == [], "an empty selection acts on nothing")
        precondition(PlaybackState.batchQueueIndices(rows: rows, selected: [9, 5]) == [5, 9], "checked rows resolve in the stored order, not check order")
        precondition(PlaybackState.batchQueueIndices(rows: rows, selected: [5, 9, 12]) == [5, 9], "a stale selection index drops silently")
        precondition(PlaybackState.batchQueueIndices(rows: rows, selected: [5, 2, 9, 7]) == [5, 2, 9, 7], "the full selection reproduces the stored order")
        precondition(PlaybackState.batchQueueIndices(rows: [], selected: [5]) == [], "a selection over an empty playlist acts on nothing")
    }

    /// Playlist-page search (在此播放列表中搜索): title or artist must match
    /// case-insensitively, the stored order carries through, whitespace
    /// around the query is trimmed, and an empty query passes everything.
    /// Field-by-field assertions — labeled-tuple arrays can't use ==.
    static func playlistSearchChecks() {
        let rows: [(index: Int, title: String, artist: String, duration: Double)] = [
            (index: 0, title: "晴天", artist: "周杰倫", duration: 269),
            (index: 1, title: "七里香", artist: "周杰倫", duration: 300),
            (index: 2, title: "Bridge Over Troubled Water", artist: "Simon & Garfunkel", duration: 296)
        ]
        precondition(PlaybackState.playlistFiltered(rows, query: "").count == 3, "an empty query passes every row through")
        let title = PlaybackState.playlistFiltered(rows, query: "晴天")
        precondition(title.count == 1 && title[0].index == 0, "a title match keeps the row")
        let artist = PlaybackState.playlistFiltered(rows, query: "garfunkel")
        precondition(artist.count == 1 && artist[0].index == 2, "artist matching is case-insensitive")
        let shared = PlaybackState.playlistFiltered(rows, query: "周杰倫")
        precondition(shared.count == 2 && shared[0].index == 0 && shared[1].index == 1, "an artist match keeps both rows in order")
        precondition(PlaybackState.playlistFiltered(rows, query: "  晴天  ").count == 1, "whitespace around the query is trimmed")
        precondition(PlaybackState.playlistFiltered(rows, query: "不存在的歌").count == 0, "no match yields no rows")
    }

    /// Library rows use the video ID, while cache and queue entries retain the exact part.
    static func videoLibraryChecks() {
        func part(_ video: String, _ page: Int) -> DemoTrack {
            let base = DemoTrack.bilibiliSample
            var row = DemoTrack(title: "P\(page)", artist: base.artist, artworkURL: base.artworkURL,
                                lyrics: [], bilibiliURL: TrackLink.url(for: video, page: page),
                                bvid: video, cid: UInt64(page), duration: 30, version: "", lyricsTranslation: [])
            row.videoTitle = "Video \(video)"
            return row
        }
        let a1 = part("BV1", 1), a2 = part("BV1", 2), a3 = part("BV1", 3), b = part("BV2", 1)
        var library = MusicLibrary()
        library.remember([a1, b, a2, a1, a3], recent: ["BV1": 2])
        precondition(library.songs.map(\.bvid) == ["BV1", "BV2"])
        precondition(library.songs[0].title == "Video BV1" && library.songs[0].cid == 2)
        precondition(library.track("BV1", cid: 1)?.title == "P1" && library.parts.count == 4)
        precondition(library.track("BV1", cid: 99) == nil)
        precondition(library.nextPart(after: library.songs[0])?.cid == 3)
        precondition(library.nextPart(after: a3) == nil)
        precondition(library.downloadedSong("BV1", cached: [1, 2])?.cid == 2)
        precondition(library.downloadedSong("BV1", cached: [3])?.cid == 3)
        precondition(library.downloadedSong("BV1", cached: [99]) == nil)
        precondition(!library.remember([a1, a2], recent: ["BV1": 2]))
        var queue = PlaybackQueue(library.songs, at: 0, shuffle: true, order: [1, 0])
        let ids = queue.ids
        precondition(!queue.continueVideo(with: b))
        precondition(queue.continueVideo(with: a3))
        precondition(queue.ids == ids && queue.order.indices == [1, 0] && queue.order.current == 0)
        precondition(queue.tracks[0].cid == 3 && library.songs[0].cid == 2)
        let data = try! JSONEncoder().encode(queue.tracks)
        let restored = try! JSONDecoder().decode([DemoTrack].self, from: data)
        precondition(restored[0].continuesVideo == true && restored[0].cid == 3)
        let suggestion = part("BV3", 1)
        precondition(queue.relatedSeed(mode: .off, sleep: .off)?.bvid == "BV1", "seed follows shuffle order")
        precondition(!queue.appendRelated(suggestion, from: "BV2", mode: .off, sleep: .off), "ignore stale results")
        precondition(!queue.appendRelated(a1, from: "BV1", mode: .off, sleep: .off), "deduplicate by video")
        for loop in [RepeatMode.one, .all] {
            precondition(!queue.appendRelated(suggestion, from: "BV1", mode: loop, sleep: .off))
        }
        for timer in [SleepTimer.afterQueue, .afterTrack] {
            precondition(!queue.appendRelated(suggestion, from: "BV1", mode: .off, sleep: timer))
        }
        precondition(queue.ids == ids)
        precondition(queue.appendRelated(suggestion, from: "BV1", mode: .off, sleep: .off))
        precondition(queue.order.current == 0 && queue.order.automaticNext(.off) == 2)
        precondition(queue.order.indices == [1, 0, 2] && queue.tracks[2].bvid == "BV3")
        precondition(!queue.appendRelated(part("BV4", 1), from: "BV3", mode: .off, sleep: .off),
                     "never displace upcoming queue entries")
        var explicit = PlaybackQueue([a2, a1], at: 0)
        precondition(!explicit.continueVideo(with: a3) && explicit.tracks[0].cid == 2)
        library.prefer(3, for: "BV1")
        precondition(library.track("BV1")?.cid == 3)
        library.prefer(nil, for: "BV1")
        precondition(library.track("BV1")?.cid == 1)
        library.prefer(999, for: "BV1")
        precondition(library.track("BV1")?.cid == 1)
    }

    /// The Songs library sheet (Library → Songs): the same query filter as
    /// the playlist page plus a liked-only toggle, under three sort orders
    /// — title, most-recent play (never-played trails in title order), and
    /// play count (title ties). Field-by-field assertions.
    static func libraryRowsChecks() {
        let rows: [(index: Int, title: String, artist: String, duration: Double)] = [
            (index: 0, title: "晴天", artist: "周杰倫", duration: 269),
            (index: 1, title: "七里香", artist: "周杰倫", duration: 300),
            (index: 2, title: "Anaconda", artist: "nicki", duration: 260),
            (index: 3, title: "Bridge Over Troubled Water", artist: "Simon & Garfunkel", duration: 296)
        ]
        let bvids = ["a", "b", "c", "d"]
        let counts = ["a": 1, "c": 3]
        let recent = ["d", "a"]
        let liked: Set<String> = ["c"]

        // Title sort: ASCII titles lead (Anaconda < Bridge), CJK titles
        // trail (七里香 < 晴天) — both locale and code-point order agree.
        precondition(PlaybackState.libraryRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, likedBvids: liked, query: "", likedOnly: false, sort: .title) == [2, 3, 1, 0], "title sort is case-insensitive with CJK trailing")

        // Recent sort: played rows lead in most-recent order, never-played
        // rows trail in title order.
        precondition(PlaybackState.libraryRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, likedBvids: liked, query: "", likedOnly: false, sort: .recent) == [3, 0, 2, 1], "recent sort leads with the newest play and trails unplayed rows by title")

        // Plays sort: count-descending, zero-count rows tie in title order.
        precondition(PlaybackState.libraryRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, likedBvids: liked, query: "", likedOnly: false, sort: .plays) == [2, 0, 3, 1], "plays sort is count-descending with title ties")

        // Liked-only keeps only the starred row.
        precondition(PlaybackState.libraryRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, likedBvids: liked, query: "", likedOnly: true, sort: .title) == [2], "liked-only narrows to starred rows")

        // The query filter composes: only the 周杰倫 rows survive, still
        // in the chosen sort's order.
        let filtered = PlaybackState.libraryRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, likedBvids: liked, query: "周杰倫", likedOnly: false, sort: .title)
        precondition(filtered == [1, 0], "the query filter composes with the sort")

        // Empty tallies make every sort fall back to title order.
        let bare = PlaybackState.libraryRows(rows: rows, bvids: bvids, counts: [:], recentBvids: [], likedBvids: [], query: "", likedOnly: false, sort: .plays)
        precondition(bare == [2, 3, 1, 0], "empty tallies fall back to title order")
    }

    /// 247 艺人页歌曲排序 (PlaybackState.artistSongRows): libraryRows 的
    /// 同族排序视图, 但 sort 可选——nil 短路成目录原序, 三维与曲库同真源。
    /// 与 libraryRowsChecks 同一套 rows, 期望逐规则枚举可互证。
    static func artistSongRowsChecks() {
        let rows: [(index: Int, title: String, artist: String, duration: Double)] = [
            (index: 0, title: "晴天", artist: "周杰倫", duration: 269),
            (index: 1, title: "七里香", artist: "周杰倫", duration: 300),
            (index: 2, title: "Anaconda", artist: "nicki", duration: 260),
            (index: 3, title: "Bridge Over Troubled Water", artist: "Simon & Garfunkel", duration: 296)
        ]
        let bvids = ["a", "b", "c", "d"]
        let counts = ["a": 1, "c": 3]
        let recent = ["d", "a"]

        // nil sort is the artist-page default: pure catalog order.
        precondition(PlaybackState.artistSongRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, sort: nil) == [0, 1, 2, 3], "nil sort is catalog order")

        // Title sort matches the library pass exactly.
        precondition(PlaybackState.artistSongRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, sort: .title) == [2, 3, 1, 0], "title sort matches the library pass")

        // Plays sort is count-descending, zero-count rows tie in title order.
        precondition(PlaybackState.artistSongRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, sort: .plays) == [2, 0, 3, 1], "plays sort is count-descending with title ties")

        // Recent sort leads with the newest play, never-played rows trail.
        precondition(PlaybackState.artistSongRows(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, sort: .recent) == [3, 0, 2, 1], "recent sort leads with the newest play")

        // nil sort never consults tallies — garbage counts stay untouched.
        precondition(PlaybackState.artistSongRows(rows: rows, bvids: bvids, counts: ["a": 9], recentBvids: [], sort: nil) == [0, 1, 2, 3], "nil sort ignores tallies entirely")
    }

    /// 62's 全部随机播放 pool (PlaybackState.libraryVisibleIndices): the
    /// libraryRows pass composed with the followed-artists second pass, so
    /// the shuffle button acts on exactly the rows the sheet shows.
    static func libraryVisibleIndicesChecks() {
        let rows: [(index: Int, title: String, artist: String, duration: Double)] = [
            (index: 0, title: "晴天", artist: "周杰倫", duration: 269),
            (index: 1, title: "七里香", artist: "周杰倫", duration: 300),
            (index: 2, title: "Anaconda", artist: "nicki", duration: 260),
            (index: 3, title: "Bridge Over Troubled Water", artist: "Simon & Garfunkel", duration: 296)
        ]
        let bvids = ["a", "b", "c", "d"]
        let counts = ["a": 1, "c": 3]
        let recent = ["d", "a"]
        let liked: Set<String> = ["c"]

        // Title sort with no extra filters: ASCII titles lead, CJK trail —
        // identical to the libraryRows pass.
        precondition(PlaybackState.libraryVisibleIndices(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, likedBvids: liked, query: "", likedOnly: false, sort: .title) == [2, 3, 1, 0], "no second pass keeps the full sorted list")

        // The liked filter composes the same way.
        precondition(PlaybackState.libraryVisibleIndices(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, likedBvids: liked, query: "", likedOnly: true, sort: .title) == [2], "liked-only composes with the projection")

        // A query that matches nothing empties the pool — the shuffle
        // button is inert there.
        precondition(PlaybackState.libraryVisibleIndices(rows: rows, bvids: bvids, counts: counts, recentBvids: recent, likedBvids: liked, query: "无匹配", likedOnly: false, sort: .title) == [], "a no-match query empties the shuffle pool")

        // The shuffle order's iron pin: the exact SplitMix64 Fisher-Yates
        // fold pinned against a computed reference — same seed replays,
        // the adjacent seed differs, and every roll is a permutation.
        precondition(PlaybackState.libraryShuffleOrder(indices: [0, 1, 2, 3, 4, 5], seed: 7) == [0, 1, 4, 2, 3, 5], "seed 7 replays the exact pinned order")
        precondition(PlaybackState.libraryShuffleOrder(indices: [0, 1, 2, 3, 4, 5], seed: 8) == [5, 0, 3, 1, 4, 2], "the adjacent seed lands a different order")
        let rolled = PlaybackState.libraryShuffleOrder(indices: [2, 0, 1], seed: 99)
        precondition(rolled.sorted() == [0, 1, 2], "every roll is a permutation of the pool")
        precondition(PlaybackState.libraryShuffleOrder(indices: [], seed: 1) == [], "an empty pool rolls empty")
    }

    /// Sharing a BV does not make another part available offline.
    static func libraryDownloadedChecks() {
        let rows: [(index: Int, title: String, artist: String, duration: Double)] = [
            (index: 0, title: "晴天", artist: "周杰倫", duration: 269),
            (index: 1, title: "七里香", artist: "周杰倫", duration: 300),
            (index: 2, title: "Anaconda", artist: "nicki", duration: 260),
            (index: 3, title: "Bridge Over Troubled Water", artist: "Simon & Garfunkel", duration: 296)
        ]
        let bvids = ["a", "b", "c", "d"]

        func visible(_ downloaded: Set<Int>, enabled: Bool = true, sort: PlaybackState.LibrarySort = .title,
                     likedOnly: Bool = false, videos: [String]? = nil) -> [Int] {
            PlaybackState.libraryVisibleIndices(
                rows: rows, bvids: videos ?? bvids, counts: ["a": 1, "c": 3], recentBvids: ["d", "a"],
                likedBvids: ["c"], query: "", likedOnly: likedOnly,
                sort: sort, downloadedOnly: enabled, isDownloaded: { downloaded.contains($0) })
        }
        precondition(visible([2], enabled: false) == [2, 3, 1, 0])
        precondition(visible([2]) == [2])
        precondition(visible([2], videos: ["c", "b", "c", "d"]) == [2], "only the cached part is available")
        precondition(visible([0, 2]) == [2, 0])
        precondition(visible([]).isEmpty)
        precondition(visible([0, 2], likedOnly: true) == [2])
        precondition(visible([0, 2], sort: .plays) == [2, 0])
        precondition(visible([0, 3], sort: .recent) == [3, 0])
    }

    /// 211's 曲库字母索引条 (PlaybackState.libraryLetterBucket and friends):
    /// bucket classification (ASCII letters fold to their uppercase self,
    /// everything else — CJK, digits, symbols, the ß-trap — lands in "#"),
    /// first-appearance letter order, the jump anchor's first-row rule, and
    /// the drag y-mapping's clamped segments.
    static func libraryIndexChecks() {
        // Bucket classification: ASCII letters (both cases), and the
        // non-letter families all fold to "#". Leading whitespace is
        // skipped, so an indented "a" still buckets A; the empty and
        // all-whitespace titles collapse to "#" too.
        precondition(PlaybackState.libraryLetterBucket(for: "alpha") == "A", "lowercase ASCII buckets uppercase")
        precondition(PlaybackState.libraryLetterBucket(for: "Bravo") == "B", "uppercase ASCII passes through")
        precondition(PlaybackState.libraryLetterBucket(for: "晴天") == "#", "CJK folds to #")
        precondition(PlaybackState.libraryLetterBucket(for: "3rd") == "#", "digits fold to #")
        precondition(PlaybackState.libraryLetterBucket(for: "…ellipses") == "#", "symbols fold to #")
        precondition(PlaybackState.libraryLetterBucket(for: "ß-sample") == "#", "non-ASCII letters stay in # even though ß uppercases into SS")
        precondition(PlaybackState.libraryLetterBucket(for: "   indented") == "I", "leading whitespace is skipped")
        precondition(PlaybackState.libraryLetterBucket(for: "") == "#", "the empty title folds to #")
        precondition(PlaybackState.libraryLetterBucket(for: " \t\n ") == "#", "all-whitespace titles fold to #")

        // First-appearance order: the bar shows letters in the order the
        // rows carry them, deduplicated — sorted data yields alphabetical,
        // unsorted data yields first-seen order.
        precondition(PlaybackState.libraryIndexLetters(for: ["a1", "b1", "a2", "c1", "b2"]) == ["A", "B", "C"], "first appearance dedupes in row order")
        precondition(PlaybackState.libraryIndexLetters(for: ["中", "alpha", "3rd"]) == ["#", "A"], "the # bucket takes the order its rows arrive in")
        precondition(PlaybackState.libraryIndexLetters(for: []) == [], "no titles render no letters")

        // Jump anchors: the first row whose bucket matches wins; a letter
        // with no rows has no anchor (the bar never renders such a letter,
        // but a stale tap must not crash).
        let titles = ["alpha", "bravo", "中歌", "delta", "echo"]
        precondition(PlaybackState.libraryIndexAnchor(for: "B", titles: titles) == 1, "the anchor is the letter's first row")
        precondition(PlaybackState.libraryIndexAnchor(for: "#", titles: titles) == 2, "# anchors its own rows")
        precondition(PlaybackState.libraryIndexAnchor(for: "Z", titles: titles) == nil, "a letterless jump has no anchor")
        precondition(PlaybackState.libraryIndexAnchor(for: "E", titles: []) == nil, "an empty list anchors nothing")

        // The y-mapping: fixed 16pt letter rows, proportional segments with
        // clamped ends. y=0 is the first letter; the exact top edge of a
        // segment selects that following letter; the bar's bottom clamps to
        // the last letter; out-of-range y clamps rather than crashing.
        let letters = ["A", "B", "C", "D"]
        precondition(PlaybackState.libraryIndexLetter(atY: 0, height: 64, letters: letters) == "A", "the bar's top is the first letter")
        precondition(PlaybackState.libraryIndexLetter(atY: 15, height: 64, letters: letters) == "A", "the first segment reaches y=15")
        precondition(PlaybackState.libraryIndexLetter(atY: 16, height: 64, letters: letters) == "B", "a segment's top edge selects it")
        precondition(PlaybackState.libraryIndexLetter(atY: 64, height: 64, letters: letters) == "D", "the bar's bottom clamps to the last letter")
        precondition(PlaybackState.libraryIndexLetter(atY: -10, height: 64, letters: letters) == "A", "negative y clamps to the top")
        precondition(PlaybackState.libraryIndexLetter(atY: 500, height: 64, letters: letters) == "D", "overshooting y clamps to the bottom")
        precondition(PlaybackState.libraryIndexLetter(atY: 10, height: 0, letters: letters) == nil, "a zero-height bar maps nothing")
        precondition(PlaybackState.libraryIndexLetter(atY: 10, height: 64, letters: []) == nil, "an empty bar maps nothing")
    }

    /// 218's 收藏夹订阅管理页 (PlaybackState.favSyncRows): the binding
    /// store lists every fid, the playlist-name set only flags existence,
    /// and the sync stamp renders in coarse buckets against an injected
    /// clock — so the pin covers the merge, the sort and the buckets.
    static func favSyncChecks() {
        // An empty binding store lists nothing, whatever the playlists hold.
        precondition(PlaybackState.favSyncRows(bindings: [], playlistNames: ["a"], now: Date(timeIntervalSince1970: 1000)) == [], "an empty binding store lists nothing")

        // A binding whose list vanished still lists — unbinding is the
        // page's own action, not a data loss; the flag says so.
        let rows = PlaybackState.favSyncRows(bindings: [("f1", "Gone", Date.distantPast)],
                                             playlistNames: ["Here"], now: Date(timeIntervalSince1970: 1000))
        precondition(rows == [PlaybackState.FavSyncRow(fid: "f1", playlistName: "Gone", syncedText: "从未同步", listExists: false)],
                     "a vanished list keeps its row with the existence flag down")

        // Mixed keys: code-point order by playlist name puts Latin before
        // CJK; identical names break the tie on the fid.
        let mixed = PlaybackState.favSyncRows(bindings: [("f3", "晴天", Date.distantPast), ("f1", "Aster", Date.distantPast), ("f9", "Echo", Date.distantPast), ("f4", "Echo", Date.distantPast)],
                                              playlistNames: ["晴天", "Aster"], now: Date(timeIntervalSince1970: 1000))
        precondition(mixed.map(\.playlistName) == ["Aster", "Echo", "Echo", "晴天"], "rows sort by name code point, Latin before CJK")
        precondition(mixed.map(\.fid) == ["f1", "f4", "f9", "f3"], "a name tie falls back to the fid")
        precondition(mixed[0].listExists && mixed[3].listExists && !mixed[1].listExists, "the existence flag reads the playlist set")

        // The relative buckets against an injected now: never-synced, then
        // 刚刚 / 分钟 / 小时 / 天, and the month door degrades. Each door is
        // exclusive from the zero side, so exactly 60s already reads the
        // next bucket up.
        let now = Date(timeIntervalSince1970: 1_000_000)
        func text(_ synced: TimeInterval) -> String {
            PlaybackState.favSyncRelativeText(now: now, syncedAt: now.addingTimeInterval(-synced))
        }
        precondition(PlaybackState.favSyncRelativeText(now: now, syncedAt: .distantPast) == "从未同步", "a never-synced binding reads its own bucket")
        precondition(text(59.9) == "刚刚", "under a minute reads just now")
        precondition(text(60) == "1 分钟前", "exactly a minute crosses the door")
        precondition(text(3599.9) == "59 分钟前", "minutes run up to the hour door")
        precondition(text(3600) == "1 小时前", "exactly an hour crosses the door")
        precondition(text(86399.9) == "23 小时前", "hours run up to the day door")
        precondition(text(86400) == "1 天前", "exactly a day crosses the door")
        precondition(text(86400 * 29) == "29 天前", "days run up to the month door")
        precondition(text(86400 * 30) == "很久未同步", "exactly a month degrades to the stale bucket")

        // The entry label: bare when empty, count badge once populated.
        precondition(PlaybackState.favSyncsTitle(count: 0) == "收藏夹订阅", "an empty page keeps the bare title")
        precondition(PlaybackState.favSyncsTitle(count: 2) == "收藏夹订阅 · 2", "the title carries the count badge")
    }

    /// 63's 队列去重 pool (PlaybackState.queueDeduplicationPlan): every key
    /// keeps one copy, the playing row keeps its slot, and the removal
    /// rides the 60 funnel — so the pin only covers the index math.
    static func queueDeduplicationChecks() {
        // A fully unique queue plans nothing — the button is a no-op.
        precondition(PlaybackState.queueDeduplicationPlan(keys: ["a", "b", "c"], current: 0) == [], "a unique queue plans no removals")

        // One tail repeat: the later copy goes, first occurrence stays.
        precondition(PlaybackState.queueDeduplicationPlan(keys: ["a", "b", "a"], current: 0) == [2], "a tail repeat drops the later copy")

        // The playing row repeats an earlier row: the earlier twin is the
        // redundant one — the sounding track never leaves the plan.
        precondition(PlaybackState.queueDeduplicationPlan(keys: ["a", "b", "a", "c"], current: 2) == [0], "a playing-row repeat drops the earlier twin instead")

        // The same queue from row 0: now the tail copy is redundant.
        precondition(PlaybackState.queueDeduplicationPlan(keys: ["a", "b", "a", "c"], current: 0) == [2], "the same keys from row 0 drop the tail copy")

        // Repeats of the playing row's key from both sides: both twins go.
        precondition(PlaybackState.queueDeduplicationPlan(keys: ["a", "a", "a"], current: 1) == [0, 2], "every twin of the playing key drops")

        // Mid repeats of a non-playing key keep the first occurrence — and
        // the playing key's own later repeat folds too (the same rule the
        // tail-repeat and all-twins pins hold), so the post-dedupe queue
        // carries every key exactly once.
        precondition(PlaybackState.queueDeduplicationPlan(keys: ["b", "a", "b", "a", "b"], current: 1) == [2, 3, 4], "later repeats drop on every key: idle keys keep the first occurrence, the playing key keeps only its sounding row")

        // A single-row queue and a defensive out-of-range cursor are no-ops.
        precondition(PlaybackState.queueDeduplicationPlan(keys: ["a"], current: 0) == [], "a single row plans nothing")
        precondition(PlaybackState.queueDeduplicationPlan(keys: ["a", "a"], current: 5) == [], "an out-of-range cursor plans nothing")

        // Wording pin.
        precondition(PlaybackState.deduplicationToast(count: 3) == "已去重 3 首", "the toast names the removed count")
    }

    /// 收藏夹导入(feat 65): decodeMedias 的 bv 兜底/失效行剔除/total
    /// 搭载、itemsParams 的指纹族形状、decodeFolderInfo、parseFid 的双
    /// 形态解析。每条规则单独一组钉,不混组。
    static func biliFavChecks() {
        // decodeMedias: a full row maps bvid/title/author/duration and
        // https-ifies the cover; media_count rides along as total. play is
        // not carried — fav rows don't report it.
        let full = """
        {"code":0,"data":{"info":{"title":"我的收藏","media_count":7},
         "medias":[{"id":1,"type":2,"bvid":"BVfull","title":"夜跑","duration":301,
          "cid":9911,"cover":"//i0.hdslb.com/x.jpg","upper":{"name":"阿强"}}]}}
        """.data(using: .utf8)!
        guard let decoded = BiliFav.decodeMedias(full) else {
            preconditionFailure("a well-formed fav payload decodes")
        }
        precondition(decoded.total == 7, "media_count rides as the total")
        precondition(decoded.items.count == 1, "one row decodes")
        let item = decoded.items[0].item
        precondition(item.bvid == "BVfull" && item.title == "夜跑" && item.author == "阿强", "row fields map by name")
        precondition(item.durationSeconds == 301, "duration comes inline in seconds")
        precondition(item.pic?.absoluteString == "https://i0.hdslb.com/x.jpg", "the protocol-relative cover https-ifies")

        // bv fallback: the legacy field name fills the same slot.
        let legacy = """
        {"data":{"medias":[{"id":2,"type":2,"bv":"BVlegacy","title":"旧字段行","duration":120}]}}
        """.data(using: .utf8)!
        guard let legacyDecoded = BiliFav.decodeMedias(legacy) else {
            preconditionFailure("a bv-only payload still decodes")
        }
        precondition(legacyDecoded.items[0].item.bvid == "BVlegacy", "bv fills bvid when bvid is absent")

        // Junk rows drop: non-audio (type≠2), zero duration, blank title.
        let junk = """
        {"data":{"medias":[
          {"id":3,"type":24,"bvid":"BVfolder","title":"子夹","duration":10},
          {"id":4,"type":2,"bvid":"BVzero","title":"零时长","duration":0},
          {"id":5,"type":2,"bvid":"BVblank","title":"","duration":10},
          {"id":6,"type":2,"bvid":"BVgood","title":"活着","duration":60}]}}
        """.data(using: .utf8)!
        guard let junkDecoded = BiliFav.decodeMedias(junk) else {
            preconditionFailure("a payload with junk rows still decodes")
        }
        precondition(junkDecoded.items.map { $0.item.bvid } == ["BVgood"], "only the audio row with a title and duration survives")

        // Missing bvid identity entirely drops too.
        let noBvid = """
        {"data":{"medias":[{"id":7,"type":2,"title":"无 bv","duration":10}]}}
        """.data(using: .utf8)!
        guard let noBvidDecoded = BiliFav.decodeMedias(noBvid) else {
            preconditionFailure("a rowless payload still decodes")
        }
        precondition(noBvidDecoded.items.isEmpty, "a row without bv identity drops out")

        // Empty medias is a legal shape (未登录/私夹); a missing data
        // block is not decodeable — the two are distinct.
        let empty = #"{"code":0,"data":{"medias":[],"info":{"title":"空夹","media_count":0}}}"#.data(using: .utf8)!
        guard let emptyDecoded = BiliFav.decodeMedias(empty) else {
            preconditionFailure("an empty folder decodes")
        }
        precondition(emptyDecoded.items.isEmpty && emptyDecoded.total == 0, "an empty folder yields no rows")
        precondition(BiliFav.decodeMedias(#"{"code":-404}"#.data(using: .utf8)!) == nil, "a payload without data fails decode")

        // itemsParams: the core keys are deterministic and the page size
        // is 20; the fingerprint family rides the signed leg only.
        let params = BiliFav.itemsParams(fid: "654321", page: 2)
        precondition(params["media_id"] == "654321" && params["pn"] == "2", "fid and page ride the params")
        precondition(params["ps"] == "20" && params["order"] == "mtime", "the page size is 20, mtime order")
        precondition(params == BiliFav.itemsParams(fid: "654321", page: 2), "the params are deterministic")
        let bareParams = params
            .filter { !$0.key.hasPrefix("dm_") && $0.key != "web_location" && !$0.key.hasPrefix("x-bili-") }
            .map { "\($0.key)=\($0.value)" }.joined(separator: "&")
        precondition(bareParams.contains("media_id=654321"), "the bare leg keeps the fid")
        precondition(!bareParams.contains("dm_") && !bareParams.contains("x-bili-") && !bareParams.contains("web_location"),
                     "the bare leg strips the whole fingerprint family")

        // decodeFolderInfo: the folder page's title, nil on a missing body.
        let folder = #"{"code":0,"data":{"id":42,"title":"精选集","media_count":3}}"#.data(using: .utf8)!
        precondition(BiliFav.decodeFolderInfo(folder) == "精选集", "the folder page carries its title")
        precondition(BiliFav.decodeFolderInfo(#"{"code":-404}"#.data(using: .utf8)!) == nil, "a bodyless folder page reads nil")

        precondition(BiliFav.parseFid("654321") == "654321", "bare digits are a fid")
        precondition(BiliFav.parseFid(" https://space.bilibili.com/1/favlist?media_id=654321") == "654321", "the media_id query picks the fid")
        precondition(BiliFav.parseFid("https://space.bilibili.com/1/favlist?mid=987&fid=123&ftype=create") == "123")
        precondition(BiliFav.parseFid("https://space.bilibili.com/1/favlist?mid=987") == nil)
        precondition(BiliFav.parseFid("  12345 ") == "12345", "whitespace trims before the digit check")
        precondition(BiliFav.parseFid("fav/654321") == nil, "a path without a query is not a fid")
        precondition(BiliFav.parseFid("media_id=abc") == nil, "a non-numeric value is not a fid")
        precondition(BiliFav.parseFid("") == nil, "an empty string is not a fid")
        precondition(BiliFav.parseFid("https://space.bilibili.com/1/favlist") == nil, "a favlist URL without the query is not a fid")
    }

    static func favoriteRequestChecks() async throws {
        let suite = "coretest.favorite.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FavoriteRequestFixture.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let client = BiliDirectClient(session: session)
        BiliJctKey.save("fixture", defaults: defaults)
        for (sessionID, expected) in [
            ("paged", BiliFavOutcome.ok),
            ("expired", .notLoggedIn),
            ("empty", .rejected(reason: "没有可用的 B 站收藏夹")),
            ("custom", .rejected(reason: "未找到默认收藏夹，请从「保存」选择指定收藏夹"))
        ] {
            BiliSessdataKey.save(sessionID, defaults: defaults)
            let outcome = try await client.favVideo(bvid: "BV1GJ411x7h7", add: true, defaults: defaults)
            precondition(outcome == expected, "favorite path \(sessionID): \(outcome)")
        }
        BiliSessdataKey.save("explicit", defaults: defaults)
        let chosen = try await client.favVideo(bvid: "BV1GJ411x7h7", add: true, folderFid: "55", defaults: defaults)
        precondition(chosen == .ok)
    }

    /// 账号收藏夹 picker(feat 111): BiliFavFolderSummary.decode 的宽容
    /// 面——id 数字/字符串双形态、media_count 缺失/漂移不陪葬、缺 id/
    /// 标题行剔除、空数组合法、code 非 0/缺 data/junk 走 nil。
    static func favFolderPickerChecks() {
        // A well-formed payload maps both rows in order; the numeric id
        // lands as the picker's string fid.
        let full = """
        {"code":0,"data":[{"id":654321,"title":"夜跑收藏","media_count":12},
         {"id":2,"title":"纯音乐","media_count":3}]}
        """.data(using: .utf8)!
        guard let folders = BiliFavFolderSummary.decode(full) else {
            preconditionFailure("a well-formed folder payload decodes")
        }
        precondition(folders == [BiliFavFolderSummary(id: "654321", title: "夜跑收藏", mediaCount: 12),
                                 BiliFavFolderSummary(id: "2", title: "纯音乐", mediaCount: 3)],
                     "the rows map in order with the id as a string fid")

        // A string-shaped id and a missing or non-numeric media_count ride
        // through — one hard try must not sink the whole list.
        let drift = """
        {"code":0,"data":[{"id":"654321","title":"夜跑收藏"},
         {"id":9,"title":"无计数","media_count":"seven"}]}
        """.data(using: .utf8)!
        guard let drifted = BiliFavFolderSummary.decode(drift) else {
            preconditionFailure("a drifted payload still decodes")
        }
        precondition(drifted[0] == BiliFavFolderSummary(id: "654321", title: "夜跑收藏", mediaCount: 0),
                     "a string id and a missing count ride through as zero")
        precondition(drifted[1].mediaCount == 0, "a non-numeric count falls back to zero")

        // Rows missing the id or the title are dropped, the complete row stays.
        let broken = """
        {"code":0,"data":[{"id":3},{"title":"无名"},{"id":4,"title":"完整"}]}
        """.data(using: .utf8)!
        guard let brokenFolders = BiliFavFolderSummary.decode(broken) else {
            preconditionFailure("a payload with broken rows still decodes")
        }
        precondition(brokenFolders == [BiliFavFolderSummary(id: "4", title: "完整", mediaCount: 0)],
                     "id-less and title-less rows drop, the complete row stays")

        // An empty list is a legal decode (an account with no created folders).
        let empty = #"{"code":0,"data":[]}"#.data(using: .utf8)!
        precondition(BiliFavFolderSummary.decode(empty) == [], "an empty folder list is a legal decode")

        let nested = Data(#"{"code":0,"data":{"count":2,"has_more":false,"list":[{"id":"123","title":"自建"},{"media_id":"456","title":"默认收藏夹","media_count":"7"}]}}"#.utf8)
        let decoded = BiliFavFolderSummary.decode(nested)
        precondition(decoded?.first(where: \.isDefault)?.id == "456")
        precondition(decoded?.last?.mediaCount == 7)
        let zero = Data(#"{"code":0,"data":{"count":0,"list":null}}"#.utf8)
        precondition(BiliFavFolderSummary.decode(zero) == [])
        precondition(BiliFavFolderSummary.decode(Data(#"{"code":0,"data":null}"#.utf8)) == nil)
        precondition(BiliFavFolderSummary.decode(Data(#"{"code":0,"data":[{"id":0,"title":"默认收藏夹"}]}"#.utf8)) == nil)

        // Non-zero code, a missing data and junk all read nil.
        precondition(BiliFavFolderSummary.decode(#"{"code":-404}"#.data(using: .utf8)!) == nil, "a failed envelope reads nil")
        precondition(BiliFavFolderSummary.decode(#"{"code":0}"#.data(using: .utf8)!) == nil, "an envelope without data reads nil")
        precondition(BiliFavFolderSummary.decode(Data("junk".utf8)) == nil, "junk bytes read nil")
    }

    /// feat 101 评论点赞：CommentLike 纯函数面 + reply/main /
    /// reply/reply 条目的 action(已赞标记) 解码。乐观翻转与 B 站 like
    /// 参数约定（1=点赞 2=取消）在 core 层钉死，View 层只消费纯函数。

    /// feat 212 选夹收进 toast 纯函数：六面逐规则枚举（成功带夹名 /
    /// 成功无夹名 / 空白夹名 trim 归默认 / 未登录 / 拒单 / ok 优先级）。
    static func favOutcomeChecks() {
        // 逻辑/渲染分离：deal 响应体 → 三态判定住 VideoFav.outcome 纯
        // 函数，网络面死了也能钉全矩阵（真机 favVideo 只剩网络+打印）。
        let ok = """
        {"code":0,"message":"","ttl":1}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: ok) == .ok, "code 0 is ok")

        // 幂等码归 ok：11201 已在夹/11202 已移出都是终态已达成，回声
        // 漂移与重复 add 落这两个码，当拒单是误报。
        let already = """
        {"code":11201,"message":"已经收藏过了","ttl":1}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: already) == .ok, "11201 already-faved is ok")
        let alreadyRemoved = """
        {"code":11202,"message":"已经取消收藏了","ttl":1}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: alreadyRemoved) == .ok, "11202 already-removed is ok")

        let notLoggedIn = """
        {"code":-101,"message":"账号未登录","ttl":1}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: notLoggedIn) == .notLoggedIn, "-101 is notLoggedIn")

        // 服务端 message 短句透传（11010 收藏夹满一类）——人话由服务端
        // 给，reason 只拼 code+message，不本地映射不脑补。
        let full = """
        {"code":11010,"message":"收藏夹已达上限","ttl":1}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: full) == .rejected(reason: "服务端 code=11010：收藏夹已达上限"), "non-zero code passes the server message through verbatim")

        // message 带首尾空白先 trim 再拼。
        let padded = """
        {"code":11010,"message":"  收藏夹已达上限  "}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: padded) == .rejected(reason: "服务端 code=11010：收藏夹已达上限"), "message whitespace trims")

        // message 缺席/空/纯空白退裸 code，不出现孤悬冒号。
        let bare = """
        {"code":11005,"message":"","ttl":1}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: bare) == .rejected(reason: "服务端 code=11005"), "empty message falls back to bare code")
        let blank = """
        {"code":990001,"message":"   "}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: blank) == .rejected(reason: "服务端 code=990001"), "blank message falls back to bare code")
        let absent = """
        {"code":799}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: absent) == .rejected(reason: "服务端 code=799"), "absent message falls back to bare code")

        // 无 code = gaia 挑战(v_voucher) 或非 JSON 体。
        let voucher = """
        {"v_voucher":"x"}
        """.data(using: .utf8)!
        precondition(VideoFav.outcome(from: Data(#"{"code":0,"data":{"v_voucher":"test"}}"#.utf8)) != .ok)
        precondition(VideoFav.outcome(from: voucher) == .rejected(reason: "风控挑战"), "voucher body has no code → challenge")
        let junk = "<!DOCTYPE html>".data(using: .utf8)!
        precondition(VideoFav.outcome(from: junk) == .rejected(reason: "风控挑战"), "non-JSON body → challenge")
    }

    /// gaia 风控握手纯函数面：v_voucher 挑战体提取（BiliGaia.voucher）、
    /// 握手请求体（requestBody）与 token 响应判定（token）。挑战体提取
    /// 与 token 判定的失败臂统一归 nil——决定权交还调用方的降级腿。
    /// 130212 拒绝形状来自哑 voucher curl 探针的实测响应。
    static func gaiaChallengeChecks() {
        // 挑战提取：code 缺席（写接口三态的「风控挑战」臂）与 code:0
        // 两种挑战壳都取 voucher。
        let voucherBare = """
        {"data":{"v_voucher":"tok-abc123"}}
        """.data(using: .utf8)!
        precondition(BiliGaia.voucher(in: voucherBare) == "tok-abc123", "voucher extracted without code")
        let voucherZero = """
        {"code":0,"data":{"v_voucher":"tok-abc123"}}
        """.data(using: .utf8)!
        precondition(BiliGaia.voucher(in: voucherZero) == "tok-abc123", "voucher extracted under code 0")

        // 普通响应 data 没有 v_voucher 字段 → nil；空串同 nil。
        let normal = """
        {"code":0,"message":"0","ttl":1,"data":{"result":[]}}
        """.data(using: .utf8)!
        precondition(BiliGaia.voucher(in: normal) == nil, "plain body has no voucher")
        let emptyVoucher = """
        {"data":{"v_voucher":""}}
        """.data(using: .utf8)!
        precondition(BiliGaia.voucher(in: emptyVoucher) == nil, "empty voucher is nil")

        // 非 JSON 体（WAF HTML 中间页）与 data 缺席都归 nil。
        precondition(BiliGaia.voucher(in: "<!DOCTYPE html>".data(using: .utf8)!) == nil, "html body is nil")
        precondition(BiliGaia.voucher(in: "{}".data(using: .utf8)!) == nil, "body without data is nil")

        // 请求体是顶层 {"v_voucher":…}（与挑战响应的 data 包裹形状不
        // 同），钉语义回环不钉字节布局——带引号反斜杠的串必须原样过桥。
        let body = BiliGaia.requestBody(voucher: "to\"k\\x")
        let parsed = try! JSONSerialization.jsonObject(with: body) as? [String: String]
        precondition(parsed == ["v_voucher": "to\"k\\x"], "request body round-trips with escaping")

        // token 判定：成功形状按社区契约 code:0 + data.token。
        let ok = """
        {"code":0,"message":"0","ttl":1,"data":{"token":"gaia-token-1"}}
        """.data(using: .utf8)!
        precondition(BiliGaia.token(in: ok) == "gaia-token-1", "code 0 token extracted")

        // 130212 拒绝（哑 voucher curl 实测）与空 token 归 nil。
        let rejected = """
        {"code":130212,"message":"130212","ttl":1,"data":null}
        """.data(using: .utf8)!
        precondition(BiliGaia.token(in: rejected) == nil, "130212 reject is nil")
        let blankToken = """
        {"code":0,"data":{"token":""}}
        """.data(using: .utf8)!
        precondition(BiliGaia.token(in: blankToken) == nil, "blank token is nil")

        // code 缺席不装成功；非 JSON 同 nil。
        precondition(BiliGaia.token(in: "{}".data(using: .utf8)!) == nil, "absent code is nil")
        precondition(BiliGaia.token(in: "nope".data(using: .utf8)!) == nil, "non-json is nil")
    }

    static func favFolderToastChecks() {
        precondition(SongMatchPlan.favFolderToast(ok: true, needLogin: false, folderTitle: "夜跑收藏")
                     == "已收进收藏夹「夜跑收藏」",
                     "a named folder lands in the named success face")
        precondition(SongMatchPlan.favFolderToast(ok: true, needLogin: false, folderTitle: nil)
                     == "已收进 B 站收藏夹",
                     "a nil title rides the default-fav-folder face")
        precondition(SongMatchPlan.favFolderToast(ok: true, needLogin: false, folderTitle: "   ")
                     == "已收进 B 站收藏夹",
                     "a whitespace-only title trims into the default face")
        precondition(SongMatchPlan.favFolderToast(ok: false, needLogin: true, folderTitle: "夜跑收藏")
                     == "未登录 B 站，无法收藏",
                     "the login wall face wins over any title on failure")
        precondition(SongMatchPlan.favFolderToast(ok: false, needLogin: false, folderTitle: nil)
                     == "B 站收藏被拒（风控或网络）",
                     "the rejection face covers risk-control and network refusals")
        precondition(SongMatchPlan.favFolderToast(ok: true, needLogin: true, folderTitle: "夜跑收藏")
                     == "已收进收藏夹「夜跑收藏」",
                     "the ok gate takes precedence when both flags hold")
    }
    static func commentLikeChecks() {
        precondition(CommentLike.flip(isLiked: false) == true, "unliked flips to liked")
        precondition(CommentLike.flip(isLiked: true) == false, "liked flips to unliked")

        precondition(CommentLike.apiValue(isLiked: true) == 1, "the like action sends like=1")
        precondition(CommentLike.apiValue(isLiked: false) == 2, "the cancel action sends like=2")

        // 喜欢歌曲↔B站点赞：archive/like 的 like 参数与评论同族
        // （1=点亮 2=取消），表单字段顺序即契约。
        precondition(VideoLike.apiValue(isLiked: true) == 1, "the video like action sends like=1")
        precondition(VideoLike.apiValue(isLiked: false) == 2, "the video cancel action sends like=2")
        precondition(VideoLike.payload(bvid: "BV1d6Et6WE8E", isLiked: true, csrf: "tok") == "bvid=BV1d6Et6WE8E&like=1&csrf=tok", "form field order is the contract")
        precondition(VideoLike.payload(bvid: "BV1d6Et6WE8E", isLiked: false, csrf: "tok") == "bvid=BV1d6Et6WE8E&like=2&csrf=tok", "cancel rides the same form shape")

        // feat 178 收藏（新契约）：x/v3/fav/resource/deal 走
        // add_media_ids/del_media_ids 携目标收藏夹 fid，两键恒在、
        // 空值=不动（web 端同形）；rid=aid 走纯数学换码，字段顺序即
        // 契约（BV1d6Et6WE8E → 116708824058879 探针锚）。
        precondition(VideoFav.dealPayload(rid: 116_708_824_058_879, csrf: "tok", addMediaIds: ["4"], delMediaIds: []) == "rid=116708824058879&type=2&add_media_ids=4&del_media_ids=&csrf=tok", "fav form field order is the contract")
        precondition(VideoFav.dealPayload(rid: 116_708_824_058_879, csrf: "tok", addMediaIds: [], delMediaIds: ["4"]) == "rid=116708824058879&type=2&add_media_ids=&del_media_ids=4&csrf=tok", "unfav rides the same form shape")
        precondition(BiliIDConverter.aid(from: "BV1d6Et6WE8E") == 116_708_824_058_879, "the fav rid anchor round-trips through the converter")

        // 计数展示与初始态同向 = 显示原值（服务端计数已含自己的赞，
        // 不重复加）；点赞瞬间 +1、取消瞬间 -1 且钳到 0。
        precondition(CommentLike.countText(isLiked: false, initialLiked: false, count: 42) == "42")
        precondition(CommentLike.countText(isLiked: true, initialLiked: true, count: 42) == "42")
        precondition(CommentLike.countText(isLiked: true, initialLiked: false, count: 42) == "43")
        precondition(CommentLike.countText(isLiked: false, initialLiked: true, count: 1) == "0", "cancel clamps at zero")

        // action=1 解码成已赞初始态；主楼与内联楼中楼同字段。
        let pageJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"101\",\"like\":5,\"action\":1,\"rcount\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"u\",\"avatar\":\"\"},\"content\":{\"message\":\"m\"},\"replies\":[{\"rpid_str\":\"102\",\"like\":2,\"action\":1,\"ctime\":1760000100,\"member\":{\"uname\":\"v\",\"avatar\":\"\"},\"content\":{\"message\":\"r\"}}]}],\"cursor\":{\"next\":1,\"is_end\":false,\"all_count\":1}}}"
        guard let page = BiliCommentPage.decode(Data(pageJSON.utf8), now: 1760000060) else {
            preconditionFailure("the like-state fixture decodes")
        }
        precondition(page.comments[0].action == 1, "action=1 decodes as the liked initial state")
        precondition(page.comments[0].nested[0].action == 1, "the inline reply carries the same action field")

        // 未登录常见形态：action 缺省 → 0（从未点过）。
        let bareJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"103\",\"like\":7,\"ctime\":1760000000,\"member\":{\"uname\":\"w\",\"avatar\":\"\"},\"content\":{\"message\":\"m\"}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let bare = BiliCommentPage.decode(Data(bareJSON.utf8), now: 1760000060) else {
            preconditionFailure("the action-less fixture still decodes")
        }
        precondition(bare.comments[0].action == 0, "a missing action decodes as never-liked")

        // 楼中楼全量 (reply/reply) 条目同带 action。
        let threadJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"104\",\"like\":3,\"action\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"x\",\"avatar\":\"\"},\"content\":{\"message\":\"m\"}}],\"page\":{\"count\":1}}}"
        guard let thread = BiliThreadPage.decode(Data(threadJSON.utf8), now: 1760000060) else {
            preconditionFailure("the thread like-state fixture decodes")
        }
        precondition(thread.comments[0].action == 1, "the full thread decodes the liked initial state")
    }

    /// feat 195 评论头像直达 UP 主空间页：member.mid 双形宽容解码钉。
    /// B 站数字型为主键形状，字符串漂移兼收（UID 大数以字符串下发的
    /// 历史形态）；缺失恒 nil 只丢跳转面不弃整行。主楼（reply/main）
    /// 与楼中楼全量（reply/reply）两处 Payload.Member 同契约。
    static func commentSpaceMidChecks() {
        // 数字型直落。
        let numericJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"201\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"u\",\"avatar\":\"\",\"mid\":3344},\"content\":{\"message\":\"m\"}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let numeric = BiliCommentPage.decode(Data(numericJSON.utf8)) else {
            preconditionFailure("the numeric-mid fixture decodes")
        }
        precondition(numeric.comments[0].mid == 3344, "a numeric member.mid decodes into the jump surface")

        // 字符串漂移兼收。
        let stringJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"202\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"v\",\"avatar\":\"\",\"mid\":\"2894294340\"},\"content\":{\"message\":\"m\"}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let string = BiliCommentPage.decode(Data(stringJSON.utf8)) else {
            preconditionFailure("the string-mid fixture decodes")
        }
        precondition(string.comments[0].mid == 2_894_294_340, "a string member.mid drifts into the same field")

        // 缺失恒 nil：无 mid 的老 fixture 照样解出行。
        let bareJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"203\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"w\",\"avatar\":\"\"},\"content\":{\"message\":\"m\"}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let bare = BiliCommentPage.decode(Data(bareJSON.utf8)) else {
            preconditionFailure("the mid-less fixture still decodes")
        }
        precondition(bare.comments[0].mid == nil, "a missing member.mid is nil, not zero")

        // 楼中楼全量端点同契约。
        let threadJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"204\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"x\",\"avatar\":\"\",\"mid\":77},\"content\":{\"message\":\"m\"}}],\"page\":{\"count\":1}}}"
        guard let thread = BiliThreadPage.decode(Data(threadJSON.utf8)) else {
            preconditionFailure("the thread mid fixture decodes")
        }
        precondition(thread.comments[0].mid == 77, "the thread endpoint shares the mid contract")
    }

    /// feat 193 评论举报：CommentReportReason 码表纯数据面。B 站
    /// x/v2/reply/report 的 reason 枚举码（1 垃圾广告…8 其他）在 core
    /// 层钉死——码值与 UI 文案一一对应，CaseIterable 齐全。
    static func reportReasonChecks() {
        precondition(CommentReportReason.allCases.count == 8, "the report reason table covers all eight codes")
        // 码值逐项钉：case 定义序与 B 站 reason 码一一对应。
        precondition(CommentReportReason.spam.apiValue == 1, "spam sends reason=1")
        precondition(CommentReportReason.attack.apiValue == 2, "attack sends reason=2")
        precondition(CommentReportReason.porn.apiValue == 3, "porn sends reason=3")
        precondition(CommentReportReason.political.apiValue == 4, "political sends reason=4")
        precondition(CommentReportReason.violence.apiValue == 5, "violence sends reason=5")
        precondition(CommentReportReason.prohibited.apiValue == 6, "prohibited sends reason=6")
        precondition(CommentReportReason.spoiler.apiValue == 7, "spoiler sends reason=7")
        precondition(CommentReportReason.other.apiValue == 8, "other sends reason=8")
        // allCases 序即码值升序：confirmDialog 直排与表单值同构。
        for (index, reason) in CommentReportReason.allCases.enumerated() {
            precondition(reason.apiValue == index + 1, "allCases order tracks the code table")
        }
        // 文案齐全且互异：菜单项去重靠唯一 label。
        let labels = CommentReportReason.allCases.map(\.label)
        precondition(labels.allSatisfy { !$0.isEmpty }, "every reason carries a label")
        precondition(Set(labels).count == 8, "reason labels are distinct")
    }

    /// feat 194 置顶评论：top 节双形状解码（reply/main 现行的 cursor 形
    /// top.upper.reply 与旧形 top.upper 直挂 Reply）+ 漂移宽容（top 缺/
    /// null、upper.reply null 只弃置顶不弃整页）+ mergedComments 按
    /// rpid 把置顶行从列表里摘掉防双渲染。
    static func pinnedCommentChecks() {
        // 现行形状：top.upper 是 { reply: {...} } 盒子。
        let freshJSON = """
        {"data":{"replies":[{"rpid_str":"1","member":{"uname":"A","avatar":""},"content":{"message":"普通行"},"like":1,"ctime":1700000000}],"cursor":{"next":null,"is_end":true,"all_count":2},"top":{"upper":{"reply":{"rpid_str":"9","member":{"uname":"UP","avatar":""},"content":{"message":"置顶行"},"like":99,"ctime":1700000001}}}}}
        """
        guard let fresh = BiliCommentPage.decode(Data(freshJSON.utf8)) else {
            precondition(false, "cursor-shaped top page decodes")
        }
        precondition(fresh.pinned?.id == "9", "cursor-shaped top yields pinned comment")
        precondition(fresh.pinned?.message == "置顶行", "pinned carries its body")
        precondition(fresh.pinned?.uname == "UP", "pinned carries its author")
        precondition(fresh.comments.map(\.id) == ["1"], "replies land in the list")
        // 双处出现去重：置顶行同 rpid 混进 replies（B 站现行行为），
        // mergedComments 只留头位一份、普通行原位保留。
        let dupedJSON = """
        {"data":{"replies":[{"rpid_str":"9","member":{"uname":"UP","avatar":""},"content":{"message":"置顶行"},"like":99,"ctime":1700000001},{"rpid_str":"1","member":{"uname":"A","avatar":""},"content":{"message":"普通行"},"like":1,"ctime":1700000000}],"cursor":{"next":null,"is_end":true,"all_count":2},"top":{"upper":{"reply":{"rpid_str":"9","member":{"uname":"UP","avatar":""},"content":{"message":"置顶行"},"like":99,"ctime":1700000001}}}}}
        """
        guard let duped = BiliCommentPage.decode(Data(dupedJSON.utf8)) else {
            precondition(false, "duped top page decodes")
        }
        precondition(duped.comments.count == 2, "raw decode keeps both occurrences")
        precondition(duped.mergedComments().map(\.id) == ["1"], "mergedComments drops the pinned row from the list")
        // 旧形状：top.upper 直挂 Reply。
        let legacyJSON = """
        {"data":{"replies":[],"cursor":{"next":null,"is_end":true,"all_count":1},"top":{"upper":{"rpid_str":"8","member":{"uname":"UP","avatar":""},"content":{"message":"旧置顶"},"like":0,"ctime":1700000002}}}}
        """
        guard let legacy = BiliCommentPage.decode(Data(legacyJSON.utf8)) else {
            precondition(false, "legacy top page decodes")
        }
        precondition(legacy.pinned?.id == "8", "legacy top.upper direct Reply yields pinned")
        precondition(legacy.mergedComments().isEmpty, "list stays empty beside the legacy pin")
        // 漂移三面：top 缺、top null、upper.reply null——只弃置顶不弃页。
        let noTopJSON = """
        {"data":{"replies":[{"rpid_str":"1","member":{"uname":"A","avatar":""},"content":{"message":"普通行"},"like":1,"ctime":1700000000}],"cursor":{"next":null,"is_end":true,"all_count":1}}}
        """
        guard let noTop = BiliCommentPage.decode(Data(noTopJSON.utf8)) else {
            precondition(false, "top-less page decodes")
        }
        precondition(noTop.pinned == nil, "missing top keeps the page alive without a pin")
        precondition(noTop.mergedComments().map(\.id) == ["1"], "list unchanged without a pin")
        let nullTopJSON = """
        {"data":{"replies":[],"cursor":{"next":null,"is_end":true,"all_count":0},"top":null}}
        """
        guard let nullTop = BiliCommentPage.decode(Data(nullTopJSON.utf8)) else {
            precondition(false, "null-top page decodes")
        }
        precondition(nullTop.pinned == nil && nullTop.comments.isEmpty, "null top keeps the page alive")
        let nullReplyJSON = """
        {"data":{"replies":[],"cursor":{"next":null,"is_end":true,"all_count":0},"top":{"upper":{"reply":null}}}}
        """
        guard let nullReply = BiliCommentPage.decode(Data(nullReplyJSON.utf8)) else {
            precondition(false, "null upper.reply page decodes")
        }
        precondition(nullReply.pinned == nil, "null upper.reply yields no pin")
    }

    /// feat 103 评论发表：CommentPost 纯函数面。body 字段顺序、message
    /// 编码（JS encodeURIComponent 同 charset，与 wbi 一致）与发送可点
    /// 判据在 core 钉死，View 层与 BiliDirect 方法只消费纯函数。
    static func commentPostChecks() {
        // 编码面：表单分隔符 & = 会截断字段，空格与 CJK 必须转义。
        precondition(WbiSign.jsEncode("你好") == "%E4%BD%A0%E5%A5%BD", "CJK percent-encodes")
        precondition(WbiSign.jsEncode("a&b=c d") == "a%26b%3Dc%20d", "form separators encode")
        precondition(WbiSign.jsEncode("hi") == "hi", "ascii-safe text passes through")

        // 主楼 body：oid/type/message/csrf 固定顺序。
        precondition(CommentPost.payload(aid: 170001, text: "hi", csrf: "jct") == "oid=170001&type=1&message=hi&csrf=jct", "main body field order")
        precondition(CommentPost.payload(aid: 1, text: "你好", csrf: "j") == "oid=1&type=1&message=%E4%BD%A0%E5%A5%BD&csrf=j", "main body encodes CJK message")

        // 楼中楼 body：root/parent/plat=1 插在 message 前。
        precondition(CommentPost.replyPayload(aid: 170001, root: 100, parent: 200, text: "x", csrf: "jct") == "oid=170001&type=1&root=100&parent=200&message=x&plat=1&csrf=jct", "reply body field order")

        // 发送可点判据：空串与纯空白禁发，首尾空白裁掉后判。
        precondition(CommentPost.isSendable(" hi ") == true, "trimmed non-empty is sendable")
        precondition(CommentPost.isSendable("   ") == false, "whitespace-only is not sendable")
        precondition(CommentPost.isSendable("") == false, "empty is not sendable")
    }

    /// feat 106 关注 UP主：RelationModify 纯函数面（fid/act/re_src 字段
    /// 顺序、act 枚举与兜底名）+ BiliRelation 的关注面派生（attribute
    /// 2/3 算已关注、0 未关注）与宽容解码（缺 data 归 nil）。
    static func relationChecks() {
        precondition(RelationModify.payload(fid: 3, act: 1, csrf: "jct") == "fid=3&act=1&re_src=11&csrf=jct", "follow body field order")
        precondition(RelationModify.payload(fid: 999999999999, act: 2, csrf: "j") == "fid=999999999999&act=2&re_src=11&csrf=j", "unfollow body carries mid act two")
        precondition(RelationModify.actFollow == 1 && RelationModify.actUnfollow == 2, "relation act enum follows bilibili")
        precondition(RelationModify.actName(for: 1) == "关注", "actName hits follow")
        precondition(RelationModify.actName(for: 2) == "取消关注", "actName hits unfollow")
        precondition(RelationModify.actName(for: 9) == "关注", "actName falls back for unknown")

        precondition(BiliRelation(attribute: 0).isFollowed == false, "attribute zero is not followed")
        precondition(BiliRelation(attribute: 2).isFollowed == true, "attribute two is followed")
        precondition(BiliRelation(attribute: 3).isFollowed == true, "special-follow attribute three counts as followed")
        precondition(BiliRelation(attribute: 128).isFollowed == false, "blocked attribute is not followed")

        // 宽容解码：正常形状命中；data 缺失/形状漂移归 nil 不陪葬。
        func json(_ text: String) -> Data { text.data(using: .utf8)! }
        precondition(BiliRelation.decode(json(#"{"code":0,"data":{"attribute":2,"mtime":1700000000}}"#))?.isFollowed == true, "decode hits normal shape")
        precondition(BiliRelation.decode(json(#"{"code":0,"data":{"attribute":0}}"#))?.isFollowed == false, "decode hits attribute-only shape")
        precondition(BiliRelation.decode(json(#"{"code":-101}"#)) == nil, "missing data decodes to nil")
        precondition(BiliRelation.decode(json(#"{"code":0,"data":{"attribute":"2"}}"#)) == nil, "drifted attribute type decodes to nil")
        precondition(BiliRelation.decode(json("not json")) == nil, "non-json body decodes to nil")
    }

    /// 数据节省 + 视频开关: the video gate folds both controls — the user's
    /// toggle is the base (off always suppresses), 数据节省 covers it only on
    /// toggle+expensive together — and the audio pick biases to the ladder's
    /// cheapest tier on cellular regardless of the user's remembered choice,
    /// while Wi-Fi (or an unknown ladder) keeps whatever was requested.
    static func dataSaverChecks() {
        precondition(!PlaybackState.videoSuppressed(videoOn: true, dataSaverOn: true, isExpensive: true,
                                                    manualSelection: true), "explicit video tap during cellular saver")
        precondition(!PlaybackState.videoSuppressed(videoOn: false, dataSaverOn: false, isExpensive: false,
                                                    manualSelection: true), "one-time video is independent of automatic playback")
        precondition(PlaybackState.videoSuppressed(videoOn: true, dataSaverOn: true, isExpensive: true), "an armed saver on a cellular path drops the video stream")
        precondition(!PlaybackState.videoSuppressed(videoOn: true, dataSaverOn: true, isExpensive: false), "Wi-Fi keeps the video stream even with the saver armed")
        precondition(!PlaybackState.videoSuppressed(videoOn: true, dataSaverOn: false, isExpensive: true), "cellular keeps the video stream until the saver is armed")
        precondition(!PlaybackState.videoSuppressed(videoOn: true, dataSaverOn: false, isExpensive: false), "both gates off leaves playback untouched")
        precondition(PlaybackState.videoSuppressed(videoOn: false, dataSaverOn: false, isExpensive: false), "the video toggle's off wins even on Wi-Fi with the saver idle")
        precondition(PlaybackState.videoSuppressed(videoOn: false, dataSaverOn: true, isExpensive: false), "the video toggle's off wins even when the saver wants video kept")

        precondition(PlaybackState.dataSaverAudioID(dataSaverOn: false, isExpensive: true, requested: 30280, lowID: 30216) == 30280, "cellular keeps the user's 音质 pick until the saver is armed")
        precondition(PlaybackState.dataSaverAudioID(dataSaverOn: true, isExpensive: false, requested: 30280, lowID: 30216) == 30280, "Wi-Fi keeps the user's 音质 pick even with the saver armed")
        precondition(PlaybackState.dataSaverAudioID(dataSaverOn: true, isExpensive: true, requested: 30280, lowID: 30216) == 30216, "an armed saver on cellular forces the low tier over the user's pick")
        precondition(PlaybackState.dataSaverAudioID(dataSaverOn: true, isExpensive: true, requested: nil, lowID: 30216) == 30216, "the saver arms the low tier even with no remembered pick")
        precondition(PlaybackState.dataSaverAudioID(dataSaverOn: true, isExpensive: true, requested: 30280, lowID: nil) == 30280, "an unknown ladder keeps the requested pick")

        // feat 243 低电量自动省流: the armed predicate is an OR — 系统低电量
        // 与省流开关任一亮起即武装同一挂载门, 不另设第三开关。
        precondition(!PlaybackState.dataSaverArmed(dataSaverOn: false, isLowPower: false), "both idle leaves the gate unarmed")
        precondition(PlaybackState.dataSaverArmed(dataSaverOn: true, isLowPower: false), "the user toggle alone arms the gate")
        precondition(PlaybackState.dataSaverArmed(dataSaverOn: false, isLowPower: true), "low power alone arms the gate without touching the user's toggle")
        precondition(PlaybackState.dataSaverArmed(dataSaverOn: true, isLowPower: true), "both lit is still one armed gate, not a veto")

        precondition(BilibiliStreamResolver.dataSaverLowAudioID == 30216, "the saver biases to the ladder's 64K tier")
        precondition(BilibiliStreamResolver.audioLabel(for: BilibiliStreamResolver.dataSaverLowAudioID) == "64K", "the low tier maps to the ladder's cheapest label")
    }

    static func queueReorderChecks() {
        let queue = Array(0..<5)
        precondition(PlaybackState.moved(queue, from: [2], to: 4) == [0, 1, 3, 2, 4])
        precondition(PlaybackState.moved(queue, from: [2], to: 3) == queue)
        precondition(PlaybackState.moved(queue, from: [2], to: 0) == [2, 0, 1, 3, 4])
        precondition(PlaybackState.moved(queue, from: [1, 3], to: 4) == [0, 2, 1, 3, 4])
        precondition(PlaybackState.moved(queue, from: [0, 1], to: 5) == [2, 3, 4, 0, 1])
        precondition(PlaybackState.moved(queue, from: [2], to: 9) == queue)
        precondition(PlaybackState.moved(queue, from: [9], to: 0) == queue)
    }

    static func sleepTimerChecks() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        precondition(SleepTimer.choices == [15, 30, 60, 90])
        precondition(SleepTimer.off.caption(at: now) == nil)
        precondition(SleepTimer.afterTrack.caption(at: now) == "播完本曲停止")
        precondition(SleepTimer.afterQueue.caption(at: now) == "播完队列停止")
        for (remaining, expected) in [(1800.0, "剩余 30 分钟"), (1799.5, "剩余 30 分钟"),
                                      (61, "剩余 2 分钟"), (0.5, "剩余 1 分钟"),
                                      (0, "即将停止"), (-90, "即将停止")] {
            let deadline = now.addingTimeInterval(remaining)
            let timer = SleepTimer.until(deadline)
            precondition(timer.deadline == deadline)
            precondition(timer.caption(at: now) == expected)
        }
    }

    /// Sleep-timer fade: full loudness outside the fade span, a linear ramp
    /// across it, silence at (and past) the deadline, and a zero span that
    /// never fades at all.
    static func sleepFadeChecks() {
        let span = SleepTimer.fadeSpan
        precondition(span == 30, "the fade spans the timer's last half minute")
        precondition(PlaybackState.fadeVolume(secondsRemaining: 120, fadeSpan: span) == 1, "outside the fade span loudness stays full")
        precondition(abs(PlaybackState.fadeVolume(secondsRemaining: 15, fadeSpan: span) - 0.5) < 0.001, "half the span left means half loudness")
        precondition(abs(PlaybackState.fadeVolume(secondsRemaining: 3, fadeSpan: span) - 0.1) < 0.001, "the ramp stays linear down the span")
        precondition(PlaybackState.fadeVolume(secondsRemaining: 0, fadeSpan: span) == 0, "the deadline itself is silent")
        precondition(PlaybackState.fadeVolume(secondsRemaining: -5, fadeSpan: span) == 0, "a past deadline stays silent")
        precondition(PlaybackState.fadeVolume(secondsRemaining: 5, fadeSpan: 0) == 1, "a zero span never fades")
    }

    static func stopAfterQueueFiresChecks() {
        let queue = QueueOrder(count: 3, current: 1, shuffled: [2, 0, 1])
        let timer = SleepTimer.afterQueue
        precondition(timer.stopsAtTrackEnd(next: queue.automaticNext(.off)))
        precondition(!timer.stopsAtTrackEnd(next: queue.automaticNext(.all)))
        precondition(!timer.stopsAtTrackEnd(next: queue.automaticNext(.one)))
        precondition(!timer.stopsAtTrackEnd(next: 0))
        precondition(SleepTimer.afterTrack.stopsAtTrackEnd(next: queue.automaticNext(.one)))
        precondition(!SleepTimer.off.stopsAtTrackEnd(next: nil))
    }

    /// feat 283 缓存用量仪表: the ratio's boundary shapes are enumerated one
    /// per rule — unlimited (no bar), empty cache (zero bar), an ordinary
    /// quarter, an exact binary half, and the over-quota clamp. The caption
    /// pins both wordings against preformatted byte labels.
    static func cacheUsageMeterChecks() {
        precondition(PlaybackState.CacheUsageMeter.fillRatio(usedBytes: 0, quotaBytes: 0) == nil, "an unlimited quota draws no bar")
        precondition(PlaybackState.CacheUsageMeter.fillRatio(usedBytes: 0, quotaBytes: -1) == nil, "a negative quota reads as unlimited too")
        precondition(PlaybackState.CacheUsageMeter.fillRatio(usedBytes: 0, quotaBytes: 500) == 0, "an empty cache under a cap sits at zero")
        precondition(PlaybackState.CacheUsageMeter.fillRatio(usedBytes: 268_435_456, quotaBytes: 1_073_741_824) == 0.25, "a quarter of the quota reads a quarter")
        precondition(PlaybackState.CacheUsageMeter.fillRatio(usedBytes: 536_870_912, quotaBytes: 1_073_741_824) == 0.5, "an exact binary half reads one half")
        precondition(PlaybackState.CacheUsageMeter.fillRatio(usedBytes: 2_147_483_648, quotaBytes: 1_073_741_824) == 1, "an over-quota cache clamps full")
        precondition(PlaybackState.CacheUsageMeter.caption(usedLabel: "12.3 MB", quotaLabel: nil) == "已用 12.3 MB", "the unlimited caption omits the cap")
        precondition(PlaybackState.CacheUsageMeter.caption(usedLabel: "512.0 MB", quotaLabel: "1024.0 MB") == "已用 512.0 MB / 1024.0 MB", "the capped caption reads used over cap")
    }

    /// feat 284 缓存清除二次确认: the dialog copy is enumerated one per
    /// kind — the full wipe names the track count and total size (with a
    /// nil-label fallback), the orphan sweep names its count and the
    /// keep-set provenance.
    static func cacheWipePromptChecks() {
        precondition(PlaybackState.CacheWipePrompt.confirmTitle(kind: .all, count: 4) == "清除全部缓存？", "the full wipe title is a fixed question")
        precondition(PlaybackState.CacheWipePrompt.confirmMessage(kind: .all, usedLabel: "100.0 MB", count: 4) == "将删除 4 首已下载缓存（100.0 MB），不可恢复。", "the full wipe message names count and size")
        precondition(PlaybackState.CacheWipePrompt.confirmMessage(kind: .all, usedLabel: nil, count: 1) == "将删除 1 首已下载缓存（未知大小），不可恢复。", "a missing byte label falls back to unknown")
        precondition(PlaybackState.CacheWipePrompt.confirmTitle(kind: .orphans, count: 2) == "清理 2 首孤儿缓存？", "the orphan title names the count")
        precondition(PlaybackState.CacheWipePrompt.confirmMessage(kind: .orphans, usedLabel: "100.0 MB", count: 2) == "这些视频已不在曲库、歌单或历史中，删除后不可恢复。", "the orphan message explains the keep-set provenance")
        precondition(PlaybackState.CacheWipePrompt.actionLabel(kind: .all) == "清除缓存" && PlaybackState.CacheWipePrompt.actionLabel(kind: .orphans) == "清理孤儿缓存", "the confirm button echoes the menu wording")
    }

    /// 284 范式 (286): the wipe-history prompt pins. The dialog builder is
    /// single-source for both menus (曲库历史页 + 播放偏好), so the title
    /// is a fixed question, the message names the record count, and the
    /// confirm button echoes the menu wording the user tapped.
    static func historyClearPromptChecks() {
        precondition(PlaybackState.HistoryClearPrompt.confirmTitle() == "清除全部最近播放？", "the title is a fixed question")
        precondition(PlaybackState.HistoryClearPrompt.confirmMessage(count: 12) == "将清除 12 条最近播放记录（含分 P 定位），不可恢复。", "the message names the record count")
        precondition(PlaybackState.HistoryClearPrompt.actionLabel() == "清除最近播放", "the confirm button echoes the menu wording")
    }

    /// feat 287: 删除歌单二次确认的文案单源 (HistoryClearPrompt 同族)。
    /// 标题回显歌单名, 说明只讲真实销毁面, 确认键回显菜单措辞。
    static func playlistDeletePromptChecks() {
        precondition(PlaybackState.PlaylistDeletePrompt.confirmTitle(name: "深夜电台") == "删除歌单「深夜电台」？", "the title echoes the playlist name")
        precondition(PlaybackState.PlaylistDeletePrompt.confirmMessage() == "将删除这份歌单及其全部曲目，不可恢复。", "the message states the real destruction scope")
        precondition(PlaybackState.PlaylistDeletePrompt.actionLabel() == "删除歌单", "the confirm button echoes the menu wording")
    }

    /// feat 288 删除分组二次确认的文案形状 (playlistDeletePromptChecks 同
    /// 族)。标题回显分组名, 说明只讲真实销毁面 (分组散架、歌单存活移回未
    /// 分组), 确认键回显菜单措辞。
    static func groupDeletePromptChecks() {
        precondition(PlaybackState.GroupDeletePrompt.confirmTitle(name: "通勤") == "删除分组「通勤」？", "the title echoes the group name")
        precondition(PlaybackState.GroupDeletePrompt.confirmMessage() == "将删除这个分组，组内歌单移回未分组，分组结构不可恢复。", "the message states the real destruction scope")
        precondition(PlaybackState.GroupDeletePrompt.actionLabel() == "删除分组", "the confirm button echoes the menu wording")
    }

    /// feat 289 清除搜索记录二次确认文案 (284 pending 闸范式第六应用,
    /// HistoryClearPrompt/GroupDeletePrompt 同族)。标题固定问句, 说明带条
    /// 数且只讲真实销毁面 (整段搜索记录不可恢复, 与单条 ✕ 的轻破坏面分
    /// 开), 确认键回显菜单措辞。
    static func searchHistoryClearPromptChecks() {
        precondition(PlaybackState.SearchHistoryClearPrompt.confirmTitle() == "清除全部搜索记录？", "the title asks the fixed question")
        precondition(PlaybackState.SearchHistoryClearPrompt.confirmMessage(count: 3) == "将清除 3 条搜索记录，不可恢复。", "the message states the real destruction scope with the count")
        precondition(PlaybackState.SearchHistoryClearPrompt.actionLabel() == "清除搜索记录", "the confirm button echoes the menu wording")
    }

    /// feat 290 清空下载队列二次确认文案 (284 pending 闸范式第七应用,
    /// CacheWipePrompt/SearchHistoryClearPrompt 同族)。标题固定问句, 说明
    /// 带条数且只讲真实销毁面 (整段排队不可恢复, 正在下载的不在此列, 与
    /// 左滑单条取消的轻破坏面分开), 确认键回显菜单措辞。
    static func downloadQueueClearPromptChecks() {
        precondition(PlaybackState.DownloadQueueClearPrompt.confirmTitle() == "清空下载队列？", "the title asks the fixed question")
        precondition(PlaybackState.DownloadQueueClearPrompt.confirmMessage(count: 3) == "将清空 3 条排队曲目，正在下载的曲目不受影响。", "the message states the real destruction scope with the count")
        precondition(PlaybackState.DownloadQueueClearPrompt.actionLabel() == "清空队列", "the confirm button echoes the menu wording")
    }

    /// feat 330 配额调整二次确认文案 (284 pending 闸范式第八应用,
    /// CacheWipePrompt/DownloadQueueClearPrompt 同族)。标题固定问句, 说明
    /// 带新档 label 与真实驱逐行数 (销面讲行不讲队列), 确认键回显所选档
    /// 措辞 (284 判例: 确认键与入口词汇一致)。
    static func cacheQuotaChangePromptChecks() {
        precondition(PlaybackState.CacheQuotaChangePrompt.confirmTitle() == "调整缓存上限？", "the title asks the fixed question")
        precondition(PlaybackState.CacheQuotaChangePrompt.confirmMessage(newLabel: "200 MB", count: 3) == "新配额 200 MB 下将移出 3 首已下载缓存，超出部分从最旧开始。", "the message states the new tier and the real eviction count")
        precondition(PlaybackState.CacheQuotaChangePrompt.actionLabel(newLabel: "200 MB") == "调整到 200 MB", "the confirm button echoes the chosen tier wording")
    }

    /// feat 292 合并删除二次确认: the prompt's title echoes the source
    /// playlist name (the destructive clause is「删除该歌单」, not「删除目标」),
    /// the message states the real destruction scope (曲目先并入再毁源,
    /// 不可恢复), and the confirm button echoes the switch wording so the
    /// two-word vocabulary stays single-source.
    static func mergeDeletePromptChecks() {
        precondition(PlaybackState.MergeDeletePrompt.confirmTitle(name: "晚上听") == "合并「晚上听」并删除该歌单？", "the title echoes the source playlist name with the destructive clause")
        precondition(PlaybackState.MergeDeletePrompt.confirmMessage() == "将把它的全部曲目并入目标歌单，然后删除源歌单，不可恢复。", "the message states merge-then-delete as the real destruction scope")
        precondition(PlaybackState.MergeDeletePrompt.actionLabel() == "合并并删除", "the confirm button echoes the merge-delete switch wording")
    }

    /// 曲间过渡 (crossfade): the ladder and its chip, the arming boundary
    /// (inside the span while play runs, never at zero remaining, never
    /// when off), the fade-out reusing the linear sleep curve, and the
    /// fade-in ramping up from the track head and saturating past the span.
    static func crossfadeChecks() {
        precondition(PlaybackState.crossfadeSpans == [0, 3, 6], "the ladder offers YouTube Music's off/3s/6s choices")
        precondition(PlaybackState.crossfadeLabel(0) == "关", "the off span reads 关")
        precondition(PlaybackState.crossfadeLabel(3) == "3 秒", "a 3-second span reads its seconds")
        precondition(PlaybackState.crossfadeLabel(6) == "6 秒", "a 6-second span reads its seconds")
        precondition(!PlaybackState.shouldStartCrossfade(secondsRemaining: 10, span: 6), "outside the span the ramp stays disarmed")
        precondition(PlaybackState.shouldStartCrossfade(secondsRemaining: 5.5, span: 6), "dipping inside the span arms the ramp")
        precondition(PlaybackState.shouldStartCrossfade(secondsRemaining: 0.01, span: 6), "a hair of remaining track still arms")
        precondition(!PlaybackState.shouldStartCrossfade(secondsRemaining: 0, span: 6), "a finished track never arms the ramp")
        precondition(!PlaybackState.shouldStartCrossfade(secondsRemaining: 4, span: 0), "the off span never arms")
        precondition(abs(PlaybackState.fadeVolume(secondsRemaining: 3, fadeSpan: 6) - 0.5) < 0.001, "the fade-out rides the linear sleep curve")
        precondition(abs(PlaybackState.crossfadeInVolume(secondsElapsed: 0, span: 6)) < 0.001, "the next track opens silent")
        precondition(abs(PlaybackState.crossfadeInVolume(secondsElapsed: 3, span: 6) - 0.5) < 0.001, "halfway through the span means half loudness")
        precondition(PlaybackState.crossfadeInVolume(secondsElapsed: 7, span: 6) == 1, "past the span loudness saturates full")
        precondition(PlaybackState.crossfadeInVolume(secondsElapsed: 4, span: 0) == 1, "an off span plays at full loudness")
    }

    static func playNextChecks() {
        let order = [0, 1, 2, 3, 4]
        precondition(QueueOrder.move(to: .next, order: order, playing: 3, selection: [1])?.order == [0, 2, 3, 1, 4])
        precondition(QueueOrder.move(to: .next, order: order, playing: 1, selection: [4])?.order == [0, 1, 4, 2, 3])
        precondition(QueueOrder.move(to: .next, order: order, playing: 1, selection: [2])?.order == order)
        precondition(QueueOrder.move(to: .next, order: order, playing: 2, selection: [2]) == nil)
        precondition(QueueOrder.move(to: .next, order: order, playing: 9, selection: [1]) == nil)
    }

    /// Play next from a catalog row (PlaybackState.insertNextPosition):
    /// the resolved track slots directly after the playing row — even when
    /// the playing row is last — and an empty queue (no playing row)
    /// refuses so the model falls back to a plain append. nextUpToast pins
    /// the snackbar wording.
    static func insertNextChecks() {
        precondition(PlaybackState.insertNextPosition(count: 3, playing: 0) == 1, "the new track slots right after the playing row")
        precondition(PlaybackState.insertNextPosition(count: 5, playing: 2) == 3, "a mid-queue playing row keeps the same rule")
        precondition(PlaybackState.insertNextPosition(count: 3, playing: 2) == 3, "the last row's next lands at the queue tail")
        precondition(PlaybackState.insertNextPosition(count: 1, playing: 0) == 1, "a one-track queue still takes a next row")
        precondition(PlaybackState.insertNextPosition(count: 0, playing: 0) == nil, "an empty queue has no playing row to sit behind")
        precondition(PlaybackState.insertNextPosition(count: 3, playing: 9) == nil, "an out-of-range playing row is refused")
        precondition(PlaybackState.nextUpToast(title: "晴天") == "下一首播放：晴天", "the snackbar names the track that sounds next")
    }

    /// Remove from queue (PlaybackState.removed): the target drops and the
    /// playing row keeps its position-identity; the playing row and invalid
    /// selections are nil.
    static func removeQueueChecks() {
        // Removing a row ahead of the playing row shifts it up one.
        precondition(PlaybackState.removed(count: 5, playing: 3, target: 1) == [0, 2, 3, 4], "a removed row from before shifts the playing index up")
        precondition(PlaybackState.removed(count: 5, playing: 3, target: 1)?.firstIndex(of: 3) == 2, "the playing row follows its own shift")
        // Removing a row after the playing row leaves the index alone.
        precondition(PlaybackState.removed(count: 5, playing: 1, target: 4) == [0, 1, 2, 3], "a removed row from after keeps the playing index")
        // The playing row can't drop itself.
        precondition(PlaybackState.removed(count: 5, playing: 2, target: 2) == nil, "removing the playing row is refused")
        // Invalid input is inert.
        precondition(PlaybackState.removed(count: 5, playing: 9, target: 1) == nil, "an out-of-range playing index is refused")
        precondition(PlaybackState.removed(count: 5, playing: 1, target: 9) == nil, "an out-of-range target is refused")
        precondition(PlaybackState.removed(count: 1, playing: 0, target: 0) == nil, "a one-track queue has nothing to remove")
    }

    /// 48's clear queue (PlaybackState.clearedSurvivors): only the playing
    /// row survives, so the queue keeps the track that's sounding — the
    /// same invariant removal upholds. Invalid input is inert.
    static func clearQueueChecks() {
        // Mid-queue playing row survives; only its own index comes back.
        precondition(PlaybackState.clearedSurvivors(count: 5, playing: 3) == [3], "the playing row is the only survivor")
        // Boundary: playing row at either end survives the same way.
        precondition(PlaybackState.clearedSurvivors(count: 5, playing: 0) == [0], "the first row survives")
        precondition(PlaybackState.clearedSurvivors(count: 5, playing: 4) == [4], "the last row survives")
        // Invalid input is inert.
        precondition(PlaybackState.clearedSurvivors(count: 1, playing: 0) == nil, "a one-track queue has nothing to clear")
        precondition(PlaybackState.clearedSurvivors(count: 0, playing: 0) == nil, "an empty queue is refused")
        precondition(PlaybackState.clearedSurvivors(count: 5, playing: 5) == nil, "an out-of-range playing index is refused")
        precondition(PlaybackState.clearedSurvivors(count: 5, playing: -1) == nil, "a negative playing index is refused")
        // Wording pin: the toast names how many rows left.
        precondition(PlaybackState.clearQueueToast(removed: 4) == "已清空队列：移出 4 首", "the toast counts the rows that left")
    }

    /// The removal snackbar wording (PlaybackState.removalToast): names the
    /// row that left.
    static func removalToastChecks() {
        precondition(PlaybackState.removalToast(title: "样例接续 2") == "已从队列中移出：样例接续 2", "the toast names the removed row")
    }

    /// 60's batch removal plan (PlaybackState.queueRemovalPlan): the
    /// survivor permutation dropping several rows at once under the same
    /// invariant the single removal upholds — the playing row always
    /// survives. Invalid batches are refused whole, never partially run.
    static func queueRemovalPlanChecks() {
        // The survivors keep the stored order with both targets gone.
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 2, removing: [0, 1]) == [2, 3, 4], "head removal keeps the playing row and the stored order")
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 0, removing: [3, 4]) == [0, 1, 2], "tail removal keeps the playing row")
        // A set passes as itself: order is irrelevant, duplicates collapse.
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 4, removing: [1, 3]) == [0, 2, 4], "a scattered batch projects the survivors")
        // The playing row is never removable, so a batch that names it is
        // refused — the model drops it from the batch before calling.
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 2, removing: [1, 2]) == nil, "a batch naming the playing row is refused")
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 0, removing: [0]) == nil, "a batch of only the playing row is refused")
        // Invalid batches are inert.
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 2, removing: []) == nil, "an empty batch is refused")
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 2, removing: [1, 5]) == nil, "an index past the queue is refused")
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 2, removing: [1, -1]) == nil, "a negative index is refused")
        precondition(PlaybackState.queueRemovalPlan(total: 5, playing: 5, removing: [1]) == nil, "an out-of-range playing index is refused")
        precondition(PlaybackState.queueRemovalPlan(total: 1, playing: 0, removing: []) == nil, "a one-track queue has nothing to batch")
        // Wording pin: a batch names the size, unlike the single-row toast.
        precondition(PlaybackState.batchRemovalToast(count: 2) == "已移出 2 首", "the batch toast counts the rows that left")
    }

    static func playlistUndoEligibleChecks() {
        let suite = "coretest.playlistundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["夜跑": ["A", "B", "B", "C"]], forKey: LocalPlaylistStore.storageKey)
        let removal = LocalPlaylistStore.remove(["B"], from: "夜跑", defaults: defaults)!
        precondition(removal.removedCount == 2 && removal.after == ["A", "C"])
        for changed in [["C", "A"], ["A", "C", "D"], ["A"]] {
            precondition(!removal.matches { _ in changed })
        }
        precondition(LocalPlaylistStore.restoreRows(removal, defaults: defaults))
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["A", "B", "B", "C"])
        let all = LocalPlaylistStore.remove(["A", "B", "C"], from: "夜跑", defaults: defaults)!
        precondition(all.after.isEmpty && LocalPlaylistStore.restoreRows(all, defaults: defaults))
        LocalPlaylistStore.delete("夜跑", defaults: defaults)
        precondition(!LocalPlaylistStore.restoreRows(all, defaults: defaults))

        let parts = ["BV1#cid=1", "BV1#cid=2", "BV1#cid=3"]
        let original = ["A": parts, "B": [parts[1]]]
        defaults.set(original, forKey: LocalPlaylistStore.storageKey)
        let move = LocalPlaylistStore.remove(Array(parts.reversed()), from: "A", movingTo: "B", defaults: defaults)!
        precondition(move.after.isEmpty && move.destination?.after == [parts[1]])
        precondition(LocalPlaylistStore.restoreRows(move, defaults: defaults))
        precondition(defaults.object(forKey: LocalPlaylistStore.storageKey) as? [String: [String]] == original)
        let second = LocalPlaylistStore.remove([parts[2]], from: "A", movingTo: "B", defaults: defaults)!
        LocalPlaylistStore.append(bvids: ["new"], name: "B", defaults: defaults)
        precondition(!LocalPlaylistStore.restoreRows(second, defaults: defaults))
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids.isEmpty == true)
        precondition(PlaybackState.playlistRemoveToast(removed: 3) == "已从歌单移除 3 首", "the playlist removal toast names the site")
    }

    static func playlistDedupeUndoChecks() {
        precondition(PlaybackState.playlistDedupeToast(removed: 2) == "去重完成：移除 2 首重复", "the dedupe toast names the removal count")

        // Store round-trip: deduplicate keeps the first sighting, the
        // undo writes the pre-dedupe rows back wholesale.
        let suite = "coretest.playlistdedupe.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        // The repeat must be seeded straight into the storage key: append
        // dedupes on the way in (the admission gate), so it can never
        // produce the duplicate row this pin exercises (feat 98's note).
        defaults.set(["晨读": ["A", "B", "A", "C"]], forKey: LocalPlaylistStore.storageKey)
        let edit = LocalPlaylistStore.deduplicate("晨读", defaults: defaults)!
        precondition(edit.removedCount == 1)
        precondition(!edit.matches { _ in ["C", "B", "A"] })
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["A", "B", "C"], "the first sighting survives")
        precondition(LocalPlaylistStore.restoreRows(edit, defaults: defaults))
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["A", "B", "A", "C"], "the undo writes the pre-dedupe rows back")
    }

    /// 206's batch play-next plan (PlaybackState.queuePlayNextPlan): the
    /// selected rows keep their relative order and land right after the
    /// playing row in playback-order space, so the same plan serves both
    /// the sequential and the shuffle queue. Expectations enumerate every
    /// rule scope separately (the 63 mixed-key lesson: one combined batch
    /// can silently pass on an overlapping rule).
    static func queuePlayNextPlanChecks() {
        precondition(QueueOrder.move(to: .next, order: [0, 1, 2, 3, 4], playing: 0, selection: [3, 4])! == ([0, 3, 4, 1, 2], 2), "a tail batch lands right after the playing row with its order intact")
        precondition(QueueOrder.move(to: .next, order: [0, 1, 2, 3, 4], playing: 2, selection: [0, 4])! == ([1, 2, 0, 4, 3], 2), "a scattered batch keeps each row's relative order around the playing row")
        // Shuffle space: the order is shuffledOrder, not queue indices.
        precondition(QueueOrder.move(to: .next, order: [2, 0, 3, 1], playing: 0, selection: [2, 3])! == ([0, 2, 3, 1], 2), "a shuffle-space plan folds on the playback order")
        // A selected playing row stays put; only the others move.
        precondition(QueueOrder.move(to: .next, order: [0, 1, 2], playing: 0, selection: [0, 2])! == ([0, 2, 1], 1), "a selected playing row is excluded from the move")
        precondition(QueueOrder.move(to: .next, order: [0, 1], playing: 0, selection: [0]) == nil, "a batch of only the playing row is refused")
        precondition(QueueOrder.move(to: .next, order: [0, 1, 2], playing: 1, selection: []) == nil, "an empty batch is refused")
        precondition(QueueOrder.move(to: .next, order: [1, 2], playing: 0, selection: [1]) == nil, "a playing row missing from the order is refused")
        precondition(QueueOrder.move(to: .next, order: [0, 1, 2, 3], playing: 1, selection: [2])! == ([0, 1, 2, 3], 1), "an adjacent batch folds to the same order (the model surfaces a no-op)")
        // Wording pin: the batch names the size like the 60 removal pill.
        precondition(PlaybackState.batchPlayNextToast(count: 2) == "已将 2 首移到下一首", "the batch toast counts the rows that moved")
    }

    /// 250's batch move-to-end plan (PlaybackState.queueBatchMovePlan):
    /// the 206 play-next shape with the landing zone at the very end of
    /// the queue instead of right after the playing row. Relative order
    /// holds, the playing row can't move, refusals stay whole, and a
    /// batch already sitting at the tail folds to the same order (the
    /// model surfaces a no-op note).
    static func queueBatchMovePlanChecks() {
        precondition(QueueOrder.move(to: .end, order: [0, 1, 2, 3, 4], playing: 0, selection: [1, 3])! == ([0, 2, 4, 1, 3], 2), "a scattered batch sinks to the end with its order intact")
        // Shuffle space: the order is shuffledOrder, not queue indices.
        precondition(QueueOrder.move(to: .end, order: [2, 0, 3, 1], playing: 0, selection: [2, 3])! == ([0, 1, 2, 3], 2), "a shuffle-space plan folds on the playback order")
        // A selected playing row stays put; only the others move.
        precondition(QueueOrder.move(to: .end, order: [0, 1, 2], playing: 2, selection: [0, 2])! == ([1, 2, 0], 1), "a selected playing row is excluded from the move")
        precondition(QueueOrder.move(to: .end, order: [0, 1], playing: 0, selection: [0]) == nil, "a batch of only the playing row is refused")
        precondition(QueueOrder.move(to: .end, order: [0, 1, 2], playing: 1, selection: []) == nil, "an empty batch is refused")
        precondition(QueueOrder.move(to: .end, order: [1, 2], playing: 0, selection: [1]) == nil, "a playing row missing from the order is refused")
        precondition(QueueOrder.move(to: .end, order: [0, 1, 2], playing: 0, selection: [1, 2])! == ([0, 1, 2], 2), "a tail batch folds to the same order (the model surfaces a no-op)")
        // Wording pin: the batch names the size like the 206 play-next pill.
        precondition(PlaybackState.batchMoveEndToast(count: 3) == "已将 3 首移到队列末尾", "the batch toast counts the rows that moved")
    }

    /// feat 263's batch move-to-top plan: 250's move-to-end twin — the
    /// selected rows rise to the very front of the queue in their relative
    /// order, everything else holding positions. Same rule set as 250: a
    /// selected playing row stays put, and invalid batches are refused
    /// whole (31/60 mirror contract).
    static func queueBatchMoveTopPlanChecks() {
        precondition(QueueOrder.move(to: .top, order: [0, 1, 2, 3, 4], playing: 0, selection: [1, 3])! == ([1, 3, 0, 2, 4], 2), "a scattered batch rises to the top with its order intact")
        // Shuffle space: the order is shuffledOrder, not queue indices.
        precondition(QueueOrder.move(to: .top, order: [2, 0, 3, 1], playing: 0, selection: [2, 3])! == ([2, 3, 0, 1], 2), "a shuffle-space plan folds on the playback order")
        // A selected playing row stays put; only the others move. Picked
        // so the result is NOT the identity order — the fold case is
        // pinned separately below.
        precondition(QueueOrder.move(to: .top, order: [3, 0, 1, 2], playing: 1, selection: [0, 1])! == ([0, 3, 1, 2], 1), "a selected playing row is excluded from the move")
        precondition(QueueOrder.move(to: .top, order: [0, 1], playing: 0, selection: [0]) == nil, "a batch of only the playing row is refused")
        precondition(QueueOrder.move(to: .top, order: [0, 1, 2], playing: 1, selection: []) == nil, "an empty batch is refused")
        precondition(QueueOrder.move(to: .top, order: [1, 2], playing: 0, selection: [1]) == nil, "a playing row missing from the order is refused")
        precondition(QueueOrder.move(to: .top, order: [1, 3, 0, 2, 4], playing: 2, selection: [1, 3])! == ([1, 3, 0, 2, 4], 2), "a head batch folds to the same order (the model surfaces a no-op)")
        // Movers keep their relative order even when scattered across the
        // whole queue.
        precondition(QueueOrder.move(to: .top, order: [4, 2, 0, 3, 1], playing: 0, selection: [4, 2, 1])! == ([4, 2, 1, 0, 3], 3), "scattered movers rise together in relative order")
        // Wording pin: the batch names the size like 250's move-to-end pill.
        precondition(PlaybackState.batchMoveTopToast(count: 3) == "已将 3 首移到队列顶部", "the batch toast counts the rows that moved")
    }

    static func batchDownloadPlanChecks() {
        let song = DemoTrack.bilibiliSample
        var queue = PlaybackQueue(Array(repeating: song, count: 5), at: 2, shuffle: true, order: [3, 2, 4, 0, 1])
        let ids = queue.ids
        let selected: Set<UUID> = [ids[0], ids[3], ids[4]]
        precondition(queue.selectedIndices(selected) == [3, 4, 0])
        precondition(queue.selectedIndices(Set(ids)) == [3, 2, 4, 0, 1])
        precondition(queue.selectedIndices([]).isEmpty)
        precondition(queue.selectedIndices([UUID()]).isEmpty)
        precondition(queue.duplicateIndices == [0, 1, 3, 4])
        queue.keep([0, 2, 3])
        precondition(queue.selectedIndices(selected) == [2, 0])
        precondition(queue.ids[queue.order.current] == ids[2])
        queue.toggleShuffle()
        precondition(queue.selectedIndices(selected) == [0, 2])
        queue.insert([song], next: true, selectInserted: false)
        precondition(queue.selectedIndices(selected) == [0, 3])
        precondition(queue.ids[queue.order.current] == ids[2])
        // Wording pin: the toast names the requested size, counting the
        // rows the funnel will short-circuit as already cached.
        precondition(PlaybackState.batchDownloadToast(count: 2) == "已加入 2 首下载", "the batch toast counts the requested rows")
    }

    /// feat 198 reply-thread load-more paging: the ceil-based page math
    /// the 加载更多 pill runs on. nextPage must add one to the consumed
    /// page count (half-page 25/40 → page 3, never floor-divide), and
    /// hasMore uses the strict < gate so loaded == total collapses the
    /// pill. Boundary values stay off the pageSize threshold on the
    /// wrong side of each expectation.
    static func threadPagePlanChecks() {
        precondition(ThreadPagePlan.pageCount(total: 0) == 0, "an empty thread has no pages")
        precondition(ThreadPagePlan.pageCount(total: 1) == 1, "a single row still needs one page")
        precondition(ThreadPagePlan.pageCount(total: 20) == 1, "an exactly full page stays one page")
        precondition(ThreadPagePlan.pageCount(total: 21) == 2, "one row past the page size spills to a second page")
        precondition(ThreadPagePlan.pageCount(total: 40) == 2, "two exactly full pages stay two pages")
        precondition(ThreadPagePlan.pageCount(total: 41) == 3, "one row past two pages spills to a third page")
        precondition(ThreadPagePlan.nextPage(loaded: 0) == 1, "the first load targets page 1")
        precondition(ThreadPagePlan.nextPage(loaded: 20) == 2, "a full consumed page moves to page 2")
        precondition(ThreadPagePlan.nextPage(loaded: 25) == 3, "a half page keeps the ceil-based page number: 25 rows are 2 consumed pages so next is 3")
        precondition(ThreadPagePlan.nextPage(loaded: 40) == 3, "two consumed pages move to page 3")
        precondition(ThreadPagePlan.hasMore(loaded: 0, total: 25), "a fresh expand of a 25-row thread shows the pill")
        precondition(ThreadPagePlan.hasMore(loaded: 24, total: 25), "one row short of the total still shows the pill")
        precondition(!ThreadPagePlan.hasMore(loaded: 25, total: 25), "loaded == total collapses the pill (strict <)")
        precondition(ThreadPagePlan.hasMore(loaded: 25, total: 40), "a half-page thread still has more to load")
        precondition(!ThreadPagePlan.hasMore(loaded: 40, total: 40), "a fully loaded thread hides the pill")
        precondition(!ThreadPagePlan.hasMore(loaded: 20, total: 0), "a missing total (0) never offers the pill")
    }

    /// feat 208 联合投稿贡献者 (BiliVideoDetail.staff + creditsRows):
    /// view 接口 staff[] 的宽容行解码与显示行投影——mid 数字/字符串
    /// 双兼容,坏行（零 mid/空白名）剔除,重复 mid 取首个;显示侧联合
    /// 视频走 staff（无 title 行兜底「联合投稿」）,单主视频回退 owner
    /// 一行「UP主」,无 owner mid 的降级腿净零不显示。
    static func creditsChecks() {
        let staffJSON = """
        {"code":0,"data":{"title":"t","owner":{"name":"A","mid":7},"stat":{"view":1,"like":2,"reply":3},
        "staff":[{"mid":7,"name":"A","title":"UP主","face":"f1"},
        {"mid":"99","name":"B"},
        {"mid":99,"name":"B","title":"和声"},
        {"mid":0,"name":"ghost"},
        {"mid":88,"name":"  "},
        {"mid":"77","name":"C","title":"主唱","face":"f3"}]}}
        """
        let staffDetail = BiliVideoDetail.decode(Data(staffJSON.utf8))
        precondition(staffDetail != nil, "a staff-bearing body still decodes the card")
        precondition(staffDetail?.staff.map(\.mid) == [7, 99, 77],
                     "staff keeps numeric/string mids in order; zero-mid, blank-name and duplicate-mid rows drop")
        let staffRows = BiliVideoDetail.creditsRows(detail: staffDetail!)
        precondition(staffRows.map(\.name) == ["A", "B", "C"],
                     "creditsRows projects the gated staff rows in order")
        precondition(staffRows[0].role == "UP主" && staffRows[1].role == "联合投稿"
                     && staffRows[2].role == "主唱",
                     "a titled row passes through; a title-less row falls back to 联合投稿")
        precondition(staffRows[0].face == "f1" && staffRows[1].face == "" && staffRows[2].face == "f3",
                     "missing face decodes empty; present faces pass through")

        // 单主视频没有 staff 键：回退 owner 一行；无 owner mid 的
        // archive/stat 降级腿净零（渲染侧零行不显示）。
        let synth = BiliVideoDetail(title: "t", pic: nil, ownerName: "UP",
                                    view: 0, like: 0, reply: 0, ownerMid: 42)
        let synthRows = BiliVideoDetail.creditsRows(detail: synth)
        precondition(synthRows.count == 1 && synthRows[0].mid == 42
                     && synthRows[0].name == "UP" && synthRows[0].role == "UP主"
                     && synthRows[0].face == "",
                     "a single-owner video falls back to the owner row titled UP主")
        let degraded = BiliVideoDetail(title: "t", pic: nil, ownerName: "UP",
                                       view: 0, like: 0, reply: 0, ownerMid: nil)
        precondition(BiliVideoDetail.creditsRows(detail: degraded).isEmpty,
                     "a degraded leg without owner mid shows no credits")

        // staff 形状整体漂移（对象/字符串）只丢贡献者，卡片照常解出。
        let drifted = BiliVideoDetail.decode(
            Data(#"{"code":0,"data":{"title":"t","owner":{"name":"A","mid":7},"staff":{"mid":1}}}"#.utf8))
        precondition(drifted != nil && drifted?.staff.isEmpty == true,
                     "a drifted staff shape drops silently without killing the card")
        let junkRows = BiliVideoDetail.decode(
            Data(#"{"code":0,"data":{"title":"t","owner":{"name":"A","mid":7},"staff":[1,"x",null]}}"#.utf8))
        precondition(junkRows != nil && junkRows?.staff.isEmpty == true,
                     "non-object staff rows drop; the card survives")
    }

    /// feat 145 简介时间戳 (BiliVideoDetail.descSegments): the parse the
    /// detail card renders — h:mm:ss / m:ss stamps into tappable segments,
    /// malformed or zero-value stamps dropped, colon-chained residue
    /// suppressed, plain lines kept as one text segment.
    static func descTimestampsChecks() {
        func secondsOf(_ line: String) -> [Int] {
            BiliVideoDetail.descSegments(line).filter(\.isStamp).map(\.seconds)
        }
        // Healthy: hour-prefixed, bare minutes, zero-padded minutes.
        precondition(secondsOf("开场 1:23:45 高潮 12:34 收尾 0:56") == [5025, 754, 56],
            "h:mm:ss, mm:ss and m:ss stamps all parse with exact seconds")
        // Segments alternate text/stamp in parse order.
        precondition(BiliVideoDetail.descSegments("前奏 00:05 副歌 01:02") == [
            BiliVideoDetail.DescSegment(text: "前奏 ", isStamp: false, seconds: 0),
            BiliVideoDetail.DescSegment(text: "00:05", isStamp: true, seconds: 5),
            BiliVideoDetail.DescSegment(text: " 副歌 ", isStamp: false, seconds: 0),
            BiliVideoDetail.DescSegment(text: "01:02", isStamp: true, seconds: 62),
        ], "segments alternate text and stamp fragments in parse order")
        // Malformed: single-digit seconds and minute-60 never match.
        precondition(secondsOf("比例 1:5 与 1:60 都不是时间戳").isEmpty,
            "a single-digit second or a 60th minute never matches")
        precondition(secondsOf("88:88 超界分钟不匹配").isEmpty,
            "minutes above 59 never match")
        // 00:00 has no seek value.
        precondition(secondsOf("起点 00:00 不跳").isEmpty,
            "a zero-second stamp is dropped, not a tap target")
        // Colon chain: the leftmost match eats the whole run, no residue.
        precondition(secondsOf("12:34:56") == [45296],
            "an hour-prefixed chain parses whole and leaves no 34:56 residue")
        precondition(secondsOf("1:2:34") == [3754],
            "an unpadded h:m:s chain parses to exact seconds (1:02:34)")
        // A stamp preceded by a digit is suppressed: the regex re-anchors
        // inside the digit run, so "track123:45" matches from "23" whose
        // left neighbour "1" is a digit.
        precondition(secondsOf("track123:45").isEmpty,
            "a match whose left neighbour is a digit is suppressed")
        // 对照: 空格分隔的分P前缀不触发守卫, 保持真时间戳。
        precondition(secondsOf("P3 9:59") == [599],
            "a space-separated P3 9:59 stays a real stamp")
        // 渲染面逐行进(descLineView), 各行独立拆段: 无时间戳行整行
        // 一段正文; 含时间戳行拆正文+染色段交替, 解析顺序保持。
        let plain = BiliVideoDetail.descSegments("纯文字行")
        precondition(plain.count == 1
            && plain[0] == BiliVideoDetail.DescSegment(text: "纯文字行", isStamp: false, seconds: 0),
            "a plain line stays one text segment")
        let stamped = BiliVideoDetail.descSegments("第一段 0:10 尾注")
        precondition(stamped.count == 3
            && stamped[0] == BiliVideoDetail.DescSegment(text: "第一段 ", isStamp: false, seconds: 0)
            && stamped[1] == BiliVideoDetail.DescSegment(text: "0:10", isStamp: true, seconds: 10)
            && stamped[2] == BiliVideoDetail.DescSegment(text: " 尾注", isStamp: false, seconds: 0),
            "a stamped line splits text and stamp segments in parse order")
        precondition(BiliVideoDetail.descSegments("没有时间戳的行") == [
            BiliVideoDetail.DescSegment(text: "没有时间戳的行", isStamp: false, seconds: 0),
        ], "a plain line stays one text segment")
        precondition(BiliVideoDetail.descSegments("").isEmpty, "an empty line yields nothing")
        precondition(BiliVideoDetail.descTimestamps("").isEmpty, "an empty desc yields no stamps")
    }

    /// feat 187 评论区时间戳 (BiliVideoDetail.commentSegments): 评论文本按
    /// 行拆段复用 descSegments——逐行独立解析、空行零段、单行无戳整行正文。
    static func commentSegmentsChecks() {
        // 多行混排: 各行独立进 descSegments, 段序逐行保持。
        precondition(BiliVideoDetail.commentSegments("开头\n0:30 副歌\n结尾") == [
            [BiliVideoDetail.DescSegment(text: "开头", isStamp: false, seconds: 0)],
            [BiliVideoDetail.DescSegment(text: "0:30", isStamp: true, seconds: 30),
             BiliVideoDetail.DescSegment(text: " 副歌", isStamp: false, seconds: 0)],
            [BiliVideoDetail.DescSegment(text: "结尾", isStamp: false, seconds: 0)],
        ], "each line parses independently into text/stamp rows")
        // 空行零段: omittingEmptySubsequences 丢掉, 不产空行占位。
        precondition(BiliVideoDetail.commentSegments("A\n\nB") == [
            [BiliVideoDetail.DescSegment(text: "A", isStamp: false, seconds: 0)],
            [BiliVideoDetail.DescSegment(text: "B", isStamp: false, seconds: 0)],
        ], "empty lines are dropped, no zero-segment placeholder rows")
        precondition(BiliVideoDetail.commentSegments("").isEmpty, "an empty comment yields nothing")
        // 逐行隔离: 戳不跨行串扰, 失配行(1:60 超界分钟)整行正文。
        func stampSeconds(_ text: String) -> [[Int]] {
            BiliVideoDetail.commentSegments(text).map { $0.filter(\.isStamp).map(\.seconds) }
        }
        precondition(stampSeconds("1:23 上行\n第 1:60 分钟") == [[83], []],
            "stamps stay per-line and a malformed line stays plain")
    }

    /// feat 190 评论表情 (BiliComment.emoteSplit + content.emote 解码):
    /// token 键含括号、未匹配括号块与无闭合尾巴照字面、连续 token 零
    /// 空段;解码宽容面(null/坏形状只弃表情不弃整行),主楼与楼中楼同构。
    static func emoteChecks() {
        let emotes = ["[doge]": "http://x/doge.png", "[妙啊]": "http://x/miao.png"]
        // 无括号纯文本单段;空文本零段(ForEach 零占位)。
        precondition(BiliComment.emoteSplit("纯文字", emotes: emotes) == [BiliComment.EmoteSpan(text: "纯文字", emoteURL: nil)],
            "a bracket-free line is one text span")
        precondition(BiliComment.emoteSplit("", emotes: emotes).isEmpty, "an empty line yields nothing")
        // 前/中/后夹 token;连续 token 不产空文本段。
        precondition(BiliComment.emoteSplit("[doge]前[妙啊]后", emotes: emotes) == [
            BiliComment.EmoteSpan(text: "[doge]", emoteURL: "http://x/doge.png"),
            BiliComment.EmoteSpan(text: "前", emoteURL: nil),
            BiliComment.EmoteSpan(text: "[妙啊]", emoteURL: "http://x/miao.png"),
            BiliComment.EmoteSpan(text: "后", emoteURL: nil),
        ], "tokens split out of the middle with surrounding text kept")
        precondition(BiliComment.emoteSplit("[doge][doge]", emotes: emotes) == [
            BiliComment.EmoteSpan(text: "[doge]", emoteURL: "http://x/doge.png"),
            BiliComment.EmoteSpan(text: "[doge]", emoteURL: "http://x/doge.png"),
        ], "consecutive tokens produce no empty text span")
        // 未匹配括号块照字面;无闭合括号尾巴整段纯文本。
        precondition(BiliComment.emoteSplit("前[doge]中[笑cry]尾[没闭合", emotes: emotes) == [
            BiliComment.EmoteSpan(text: "前", emoteURL: nil),
            BiliComment.EmoteSpan(text: "[doge]", emoteURL: "http://x/doge.png"),
            BiliComment.EmoteSpan(text: "中[笑cry]尾[没闭合", emoteURL: nil),
        ], "unmatched bracket blocks stay literal with the tail")
        // 与时间戳正交合成: descSegments 先拆, token 段再进 emoteSplit。
        let stamped = BiliVideoDetail.commentSegments("1:23 [doge]")
        precondition(stamped.count == 1 && stamped[0].count == 2 && stamped[0][0].isStamp, "the stamp segment still splits first")
        precondition(BiliComment.emoteSplit(stamped[0][1].text, emotes: emotes) == [
            BiliComment.EmoteSpan(text: " ", emoteURL: nil),
            BiliComment.EmoteSpan(text: "[doge]", emoteURL: "http://x/doge.png"),
        ], "the trailing text segment splits into its own emote span")

        // 解码面: content.emote 键含括号,主楼行注入 emotes;action 字段
        // 同 fixture 家族顺手带上。
        let emoteJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"201\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"u\",\"avatar\":\"\"},\"content\":{\"message\":\"赞[doge]\",\"emote\":{\"[doge]\":{\"url\":\"http://x/doge.png\"},\"[妙啊]\":{\"url\":\"http://x/miao.png\"}}}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let emotePage = BiliCommentPage.decode(Data(emoteJSON.utf8), now: 1760000060) else {
            preconditionFailure("the emote fixture decodes")
        }
        precondition(emotePage.comments[0].emotes == ["[doge]": "http://x/doge.png", "[妙啊]": "http://x/miao.png"],
            "content.emote decodes into a token-to-url map")
        // 宽容: emote 为 null/数组/坏条目只弃表情不弃整行;空串 url 过滤。
        let nullJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"202\",\"like\":0,\"ctime\":1760000000,\"member\":{\"uname\":\"w\",\"avatar\":\"\"},\"content\":{\"message\":\"m\",\"emote\":null}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let nullPage = BiliCommentPage.decode(Data(nullJSON.utf8), now: 1760000060) else {
            preconditionFailure("an emote:null row still decodes")
        }
        precondition(nullPage.comments[0].emotes.isEmpty, "a null emote decodes as no emotes")
        let weirdJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"203\",\"like\":0,\"ctime\":1760000000,\"member\":{\"uname\":\"w\",\"avatar\":\"\"},\"content\":{\"message\":\"m\",\"emote\":[\"bad\"]}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let weirdPage = BiliCommentPage.decode(Data(weirdJSON.utf8), now: 1760000060) else {
            preconditionFailure("an emote shape drift still decodes the row")
        }
        precondition(weirdPage.comments[0].emotes.isEmpty, "a drifted emote shape decodes as no emotes")
        let emptyJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"204\",\"like\":0,\"ctime\":1760000000,\"member\":{\"uname\":\"w\",\"avatar\":\"\"},\"content\":{\"message\":\"m\",\"emote\":{\"[x]\":{\"url\":\"\"}}}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let emptyPage = BiliCommentPage.decode(Data(emptyJSON.utf8), now: 1760000060) else {
            preconditionFailure("an empty-url emote row still decodes")
        }
        precondition(emptyPage.comments[0].emotes.isEmpty, "an empty url is filtered out")
        // 楼中楼全量同构: reply/reply 行也注入 emotes。
        let threadJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"205\",\"like\":3,\"ctime\":1760000000,\"member\":{\"uname\":\"x\",\"avatar\":\"\"},\"content\":{\"message\":\"哈[doge]\",\"emote\":{\"[doge]\":{\"url\":\"http://x/doge.png\"}}}}],\"page\":{\"count\":1}}}"
        guard let thread = BiliThreadPage.decode(Data(threadJSON.utf8), now: 1760000060) else {
            preconditionFailure("the thread emote fixture decodes")
        }
        precondition(thread.comments[0].emotes == ["[doge]": "http://x/doge.png"], "the full thread carries the same emote map")
    }

    /// feat 196 评论 @提及 (BiliComment.mentionSplit + content.members
    /// 解码): 只命中名单的 @run 染段,未命中照字面;解码宽容面漂移只弃
    /// 名单,主楼与楼中楼同构。
    static func mentionChecks() {
        let roster = [BiliMention(uname: "老番茄", mid: 3), BiliMention(uname: "Algebra", mid: nil)]
        func span(_ t: String, _ u: String?, _ m: UInt64? = nil) -> BiliComment.MentionSpan {
            BiliComment.MentionSpan(text: t, uname: u, mid: m)
        }
        // 无 @ 纯文本单段;空文本零段;空名单恒单段(邮箱式 @ 不误染)。
        precondition(BiliComment.mentionSplit("没有提及", mentions: roster) == [span("没有提及", nil)],
            "an at-free line is one text span")
        precondition(BiliComment.mentionSplit("", mentions: roster).isEmpty, "an empty line yields nothing")
        precondition(BiliComment.mentionSplit("a@b.com", mentions: roster) == [span("a@b.com", nil)],
            "an unlisted at-run stays literal")
        // 命中段:整 run 染段带 uname/mid,纯文本尾巴保留。
        precondition(BiliComment.mentionSplit("谢谢 @老番茄", mentions: roster)
            == [span("谢谢 ", nil), span("@老番茄", "老番茄", 3)],
            "a hit mention is its own span carrying the roster mid")
        precondition(BiliComment.mentionSplit("看看@老番茄@Algebra", mentions: roster)
            == [span("看看", nil), span("@老番茄", "老番茄", 3), span("@Algebra", "Algebra", nil)],
            "back-to-back mentions split without whitespace")
        precondition(BiliComment.mentionSplit("@老番茄@Algebra @路人甲", mentions: roster)
            == [span("@老番茄", "老番茄", 3), span("@Algebra", "Algebra", nil), span(" @路人甲", nil)],
            "mixed hits and misses interleave text spans")
        precondition(BiliComment.mentionSplit("@algebra", mentions: roster) == [span("@algebra", nil)],
            "matching is case-exact")

        // 解码面: content.members 嵌套 member 形状注入主楼,平铺漂移
        // 形状同样收(mid 走 flexibleUInt64 字符串兼容);缺 members 的
        // 行名单恒 nil;坏形状只弃名单不弃整行。
        let mtJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"221\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"u\",\"avatar\":\"\"},\"content\":{\"message\":\"@Algebra 看看\",\"members\":[{\"member\":{\"uname\":\"老番茄\",\"mid\":3}},{\"uname\":\"Algebra\"}]}},{\"rpid_str\":\"222\",\"like\":0,\"ctime\":1760000001,\"member\":{\"uname\":\"v\",\"avatar\":\"\"},\"content\":{\"message\":\"无名单\"}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":2}}}"
        guard let mtPage = BiliCommentPage.decode(Data(mtJSON.utf8), now: 1760000060) else {
            preconditionFailure("the mention fixture decodes")
        }
        precondition(mtPage.comments[0].mentions == [BiliMention(uname: "老番茄", mid: 3), BiliMention(uname: "Algebra")],
            "nested member shape decodes, flat entries join the roster")
        precondition(mtPage.comments[1].mentions == nil, "a comment without members keeps a nil roster")

        // 楼中楼同构:thread 解码的 content.members 同样注入,字符串
        // mid 漂移收成数字。
        let threadMtJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"205\",\"like\":3,\"ctime\":1760000000,\"member\":{\"uname\":\"x\",\"avatar\":\"\"},\"content\":{\"message\":\"@Algebra\",\"members\":[{\"uname\":\"Algebra\",\"mid\":\"7\"}]}}],\"page\":{\"count\":1}}}"
        guard let threadMt = BiliThreadPage.decode(Data(threadMtJSON.utf8), now: 1760000060) else {
            preconditionFailure("the thread mention fixture decodes")
        }
        precondition(threadMt.comments[0].mentions == [BiliMention(uname: "Algebra", mid: 7)],
            "the thread path carries the roster with a string mid")
    }

    static func pictureChecks() {
        // fit 纯函数: 宽横/竖长/正方按比例折算到 maxSide 内;宽高缺失
        // 或非正回退方形(与缺失信息同权,不猜形状)。
        func pic(_ w: Int?, _ h: Int?) -> BiliComment.ImageAttachment {
            BiliComment.ImageAttachment(url: "http://x/p.png", width: w, height: h)
        }
        precondition(BiliComment.ImageAttachment.fit(pic(320, 240), maxSide: 120) == CGSize(width: 120, height: 90),
            "a 4:3 image fits into 120x90")
        precondition(BiliComment.ImageAttachment.fit(pic(200, 400), maxSide: 120) == CGSize(width: 60, height: 120),
            "a tall image fits into 60x120")
        precondition(BiliComment.ImageAttachment.fit(pic(100, 100), maxSide: 120) == CGSize(width: 120, height: 120),
            "a small square scales up to the cap")
        precondition(BiliComment.ImageAttachment.fit(pic(nil, nil), maxSide: 120) == CGSize(width: 120, height: 120),
            "missing dims fall back to a square")
        precondition(BiliComment.ImageAttachment.fit(pic(0, 0), maxSide: 120) == CGSize(width: 120, height: 120),
            "non-positive dims fall back to a square too")

        // 解码面: content.pictures 主楼注入附件,空 url 条目过滤。
        let picJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"211\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"u\",\"avatar\":\"\"},\"content\":{\"message\":\"看图\",\"pictures\":[{\"img_src\":\"http://x/a.png\",\"img_width\":320,\"img_height\":240},{\"img_src\":\"\"}]}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let picPage = BiliCommentPage.decode(Data(picJSON.utf8), now: 1760000060) else {
            preconditionFailure("the pictures fixture decodes")
        }
        precondition(picPage.comments[0].pictures == [BiliComment.ImageAttachment(url: "http://x/a.png", width: 320, height: 240)],
            "content.pictures decodes into attachments with the empty url filtered")
        // 宽容: pictures 为 null/缺键/形状漂移(字符串数组)只弃图不弃整行。
        let nullJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"212\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"w\",\"avatar\":\"\"},\"content\":{\"message\":\"m\",\"pictures\":null}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let nullPage = BiliCommentPage.decode(Data(nullJSON.utf8), now: 1760000060) else {
            preconditionFailure("a pictures:null row still decodes")
        }
        precondition(nullPage.comments[0].pictures == nil, "a null pictures decodes as no attachments")
        let weirdJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"213\",\"like\":1,\"ctime\":1760000000,\"member\":{\"uname\":\"w\",\"avatar\":\"\"},\"content\":{\"message\":\"m\",\"pictures\":[\"bad\"]}}],\"cursor\":{\"next\":null,\"is_end\":true,\"all_count\":1}}}"
        guard let weirdPage = BiliCommentPage.decode(Data(weirdJSON.utf8), now: 1760000060) else {
            preconditionFailure("a pictures shape drift still decodes the row")
        }
        precondition(weirdPage.comments[0].pictures == nil, "a drifted pictures shape decodes as no attachments")
        // 楼中楼全量同构: reply/reply 行也注入 pictures(宽高缺省 nil)。
        let threadJSON = "{\"code\":0,\"data\":{\"replies\":[{\"rpid_str\":\"215\",\"like\":2,\"ctime\":1760000000,\"member\":{\"uname\":\"x\",\"avatar\":\"\"},\"content\":{\"message\":\"图\",\"pictures\":[{\"img_src\":\"http://x/t.png\"}]}}],\"page\":{\"count\":1}}}"
        guard let thread = BiliThreadPage.decode(Data(threadJSON.utf8), now: 1760000060) else {
            preconditionFailure("the thread pictures fixture decodes")
        }
        precondition(thread.comments[0].pictures == [BiliComment.ImageAttachment(url: "http://x/t.png", width: nil, height: nil)],
            "the full thread carries attachments with dims optional")
    }

    static func credentialVerdictChecks() {
        // 有凭据且 nav 确认登录 = ok, 一切照旧。
        precondition(BiliCredentialVerdict.verdict(hasCredentials: true, isLogin: true) == .ok,
            "stored credentials confirmed by nav stay ok")
        // 有凭据但 nav 说未登录 = 过期 —— 该分支存在的理由, 与从未登录同形状。
        precondition(BiliCredentialVerdict.verdict(hasCredentials: true, isLogin: false) == .expired,
            "stored credentials rejected by nav are expired, not anonymous")
        // 无凭据 = 从未登录, nav 形状不参与。
        precondition(BiliCredentialVerdict.verdict(hasCredentials: false, isLogin: false) == .anonymous,
            "no stored credentials are anonymous regardless of nav")
        // 凭据缺失压倒一切: 即便形状异常 isLogin=true 也不判 ok。
        precondition(BiliCredentialVerdict.verdict(hasCredentials: false, isLogin: true) == .anonymous,
            "missing credentials dominate a stray isLogin shape")
    }

    /// feat 108 队列自动排序: 三键稳定排列纯函数, 期望逐规则枚举钉死。
    /// 等值键以播放位置并列决胜, 复算原图顺序; 播放顺序空间传任意
    /// shuffle 顺序也按同一键稳定重排; 空 order 给空排列。
    static func queueSortChecks() {
        let base = DemoTrack.bilibiliSample
        func row(_ title: String, _ artist: String, _ duration: Double) -> DemoTrack {
            DemoTrack(title: title, artist: artist, artworkURL: base.artworkURL,
                      lyrics: base.lyrics, bilibiliURL: base.bilibiliURL, bvid: base.bvid, cid: base.cid,
                      duration: duration, version: base.version, lyricsTranslation: base.lyricsTranslation)
        }
        // 原队列: 0 晴天/周杰伦/210, 1 Lofi Beats/Lofi Girl/305, 2 晴天/周杰伦/181,
        // 3 Apple/Lofi Girl/305 — 标题键与艺人键各两组等值。
        let rows = [row("晴天", "周杰伦", 210), row("Lofi Beats", "Lofi Girl", 305),
                    row("晴天", "周杰伦", 181), row("Apple", "Lofi Girl", 305)]

        // 标题键: Apple(3) < Lofi Beats(1) < 晴天(0, 2 原相对顺序) — 拉丁恒在 CJK 前。
        precondition(PlaybackState.queueSortOrder(rows: rows, order: [0, 1, 2, 3], by: .title) == [3, 1, 0, 2],
                     "title key sorts latin before CJK and keeps equal titles in original order")
        // 艺人键: Lofi Girl(1, 3) 原相对顺序在前, 周杰伦(0, 2) 随后。
        precondition(PlaybackState.queueSortOrder(rows: rows, order: [0, 1, 2, 3], by: .artist) == [1, 3, 0, 2],
                     "artist key keeps equal-artist rows in original order")
        // 时长键: 181(2) < 210(0) < 305(1, 3 原相对顺序)。
        precondition(PlaybackState.queueSortOrder(rows: rows, order: [0, 1, 2, 3], by: .duration) == [2, 0, 1, 3],
                     "duration key compares numerically and keeps equal durations in original order")
        // 播放顺序空间: shuffle 顺序 [2, 0, 3, 1] 按标题键稳定重排 →
        // Apple(3) < Lofi Beats(1) < 晴天(位置0) < 晴天(位置1) → [3, 1, 2, 0]。
        precondition(PlaybackState.queueSortOrder(rows: rows, order: [2, 0, 3, 1], by: .title) == [3, 1, 2, 0],
                     "sorting a shuffled playback order stays stable by playback position")
        // 空 order 给空排列。
        precondition(PlaybackState.queueSortOrder(rows: [], order: [], by: .duration) == [],
                     "an empty playback order sorts to empty")

        // feat 315: 队列文本导出——总览行带曲目数, 序号从 1 起, \n 连接。
        precondition(PlaybackState.queueExportText(rows: ["晴天 - 周杰伦"])
                     == "播放队列 (1 首)\n1. 晴天 - 周杰伦",
                     "single-row export carries a count header and 1-based numbering")
        precondition(PlaybackState.queueExportText(rows: ["A - X", "B - Y"])
                     == "播放队列 (2 首)\n1. A - X\n2. B - Y",
                     "multi-row export numbers rows in order")
        precondition(PlaybackState.queueExportText(rows: []) == "",
                     "an empty queue exports an empty string")
    }


    /// feat 49 画面比例 (PlaybackState video gravity): the two-step cycle
    /// alternates fit and fill, the label names each mode in Chinese, the
    /// sanitizer admits only the cycle's own steps (foreign or empty falls
    /// back to fit so a mangled persisted value can neither wedge the
    /// cycle nor hold an unknown gravity), and every cycle output
    /// re-sanitizes to itself so the persisted write re-seeds cleanly.
    static func videoGravityChecks() {
        precondition(PlaybackState.nextVideoGravity(after: "fit") == "fill", "the cycle steps from fit to fill")
        precondition(PlaybackState.nextVideoGravity(after: "fill") == "fit", "the cycle wraps fill back to fit")
        precondition(PlaybackState.nextVideoGravity(after: "stretch") == "fit", "a foreign current restarts the cycle at fit")

        precondition(PlaybackState.videoGravityLabel(for: "fit") == "画面 适应全屏", "fit labels 适应全屏")
        precondition(PlaybackState.videoGravityLabel(for: "fill") == "画面 裁切填充", "fill labels 裁切填充")

        precondition(PlaybackState.sanitizedVideoGravity("fit") == "fit", "fit survives verbatim")
        precondition(PlaybackState.sanitizedVideoGravity("fill") == "fill", "fill survives verbatim")
        precondition(PlaybackState.sanitizedVideoGravity("stretch") == "fit", "a foreign mode falls back to fit")
        precondition(PlaybackState.sanitizedVideoGravity("") == "fit", "an empty value falls back to fit")
        for mode in PlaybackState.videoGravityModes {
            precondition(PlaybackState.sanitizedVideoGravity(mode) == mode, "gravity mode \(mode) round-trips")
        }
    }

    static func backdropChecks() {
        precondition(ArtworkColor.sample([255, 0, 0, 255, 255, 0, 0, 255]) == ArtworkColor(red: 255, green: 0, blue: 0))
        precondition(ArtworkColor.sample([255, 0, 0, 255, 0, 0, 255, 255]) == ArtworkColor(red: 128, green: 0, blue: 128))
        precondition(ArtworkColor.sample([128, 128, 128, 255]) == ArtworkColor(red: 128, green: 128, blue: 128))
        precondition(ArtworkColor.sample([255, 0, 0]) == nil)
        precondition(ArtworkColor.sample([]) == nil)
    }

    /// A-B 段落循环: the tick gate rewinds a crossed armed end back to the
    /// loop start (the `>=` crossing fires at the end point itself, so two
    /// 0.5s ticks can't slide past it); unarmed, one-armed and inverted
    /// pairs leave the playhead free. The pair sanitize clamps finite
    /// ratios into [0, 1], keeps a lone point as the armed waiting state,
    /// and collapses an inverted or degenerate pair to unarmed. Labels
    /// mirror the three chip states.
    static func abLoopChecks() {
        // Tick gate: only a fully armed, in-order pair whose end the
        // current ratio has crossed rewinds.
        precondition(PlaybackState.abLoopEndpoint(current: 0.9, start: nil, end: nil) == nil, "an unarmed loop never rewinds")
        precondition(PlaybackState.abLoopEndpoint(current: 0.9, start: 0.2, end: nil) == nil, "an armed-A waiting state never rewinds")
        precondition(PlaybackState.abLoopEndpoint(current: 0.9, start: nil, end: 0.8) == nil, "an end without a start never rewinds")
        precondition(PlaybackState.abLoopEndpoint(current: 0.5, start: 0.2, end: 0.8) == nil, "play inside the window stays free")
        precondition(PlaybackState.abLoopEndpoint(current: 0.799999, start: 0.2, end: 0.8) == nil, "just under the end stays free")
        precondition(PlaybackState.abLoopEndpoint(current: 0.8, start: 0.2, end: 0.8) == 0.2, "the end point itself fires the rewind")
        precondition(PlaybackState.abLoopEndpoint(current: 0.95, start: 0.2, end: 0.8) == 0.2, "past the end rewinds to the start")
        precondition(PlaybackState.abLoopEndpoint(current: 0.9, start: 0.0, end: 0.5) == 0.0, "a zero start rewinds to the head")
        precondition(PlaybackState.abLoopEndpoint(current: 0.0, start: 0.0, end: 0.5) == nil, "the head itself inside the window stays free")
        precondition(PlaybackState.abLoopEndpoint(current: 0.6, start: 0.8, end: 0.2) == nil, "an inverted pair never rewinds")
        // Sanitize: clamping, lone points, degenerate collapse, NaN.
        precondition(PlaybackState.sanitizedABLoop(start: nil, end: nil) == (nil, nil), "an empty pair stays unarmed")
        precondition(PlaybackState.sanitizedABLoop(start: 0.3, end: nil) == (0.3, nil), "a lone start survives as the waiting state")
        precondition(PlaybackState.sanitizedABLoop(start: nil, end: 0.7) == (nil, 0.7), "a lone end survives")
        precondition(PlaybackState.sanitizedABLoop(start: -0.1, end: 0.8) == (0.0, 0.8), "a below-range start clamps to 0")
        precondition(PlaybackState.sanitizedABLoop(start: 0.2, end: 1.7) == (0.2, 1.0), "an above-range end clamps to 1")
        precondition(PlaybackState.sanitizedABLoop(start: 0.8, end: 0.2) == (nil, nil), "an inverted pair collapses to unarmed")
        precondition(PlaybackState.sanitizedABLoop(start: 0.5, end: 0.5) == (nil, nil), "a zero-width pair collapses to unarmed")
        precondition(PlaybackState.sanitizedABLoop(start: 1.2, end: 1.7) == (nil, nil), "two clamped-equal points collapse to unarmed")
        precondition(PlaybackState.sanitizedABLoop(start: Double.nan, end: 0.8) == (nil, 0.8), "a NaN point drops out")
        precondition(PlaybackState.sanitizedABLoop(start: 0.2, end: 0.9) == (0.2, 0.9), "a well-formed pair passes through")
        // Labels: unarmed plain name, lone start reads the ratio, a full
        // window reads both, rounded to whole percents.
        precondition(PlaybackState.abLoopLabel(start: nil, end: nil) == "A-B 循环", "unarmed labels the plain name")
        precondition(PlaybackState.abLoopLabel(start: 0.3, end: nil) == "A-B A:30%", "a lone start labels its percent")
        precondition(PlaybackState.abLoopLabel(start: 0.256, end: nil) == "A-B A:26%", "the percent rounds")
        precondition(PlaybackState.abLoopLabel(start: 0.3, end: 0.8) == "A-B 30-80%", "a full window labels both ends")
        precondition(PlaybackState.abLoopLabel(start: nil, end: 0.7) == "A-B 循环", "a lone end labels the plain name")
    }

    static func bufferedChecks() {
        let head = PlaybackBuffer([(0, 120)])
        precondition(PlaybackBuffer().fraction(at: 0, duration: 240) == 0)
        precondition(head.fraction(at: 0, duration: 0) == 0)
        precondition(head.fraction(at: 0, duration: -5) == 0)
        precondition(head.fraction(at: 0, duration: .nan) == 0)
        precondition(head.fraction(at: 0, duration: 240) == 0.5)
        precondition(head.fraction(at: 0, duration: 90) == 1)
        let split = PlaybackBuffer([(150, 180), (-5, 60), (120, 150), (130, 165)])
        precondition(split.fraction(at: 0, duration: 240) == 0.25)
        precondition(split.end(at: 90) == nil)
        precondition(split.fraction(at: 125, duration: 240) == 0.75)
        precondition(split.end(at: 150) == 180)
        precondition(PlaybackBuffer([(0, .nan), (120, 60)]).end(at: 0) == nil)
    }

    static func clearPlayedChecks() {
        precondition(PlaybackState.playedPrefix(count: 5, playing: 2) == 0..<2)
        precondition(PlaybackState.playedPrefix(count: 5, playing: 4) == 0..<4)
        precondition(PlaybackState.playedPrefix(count: 1, playing: 0) == nil)
        precondition(PlaybackState.playedPrefix(count: 5, playing: 5) == nil)
        precondition(PlaybackState.playedPrefix(count: 5, playing: -1) == nil)
    }

    /// 56's nerd stats: buffer health is the seconds of buffered stream
    /// still ahead of the playhead — zero past the buffer's end (or with no
    /// buffer at all), clamped to the unplayed tail when the duration is
    /// known, and untouched when the duration is unknown (zero).
    static func nerdStatsChecks() {
        precondition(PlaybackState.nerdBufferHealth(now: 1, bufferedEnd: nil, duration: 200) == 0, "no buffered range reads zero health")
        precondition(PlaybackState.nerdBufferHealth(now: 5, bufferedEnd: 4, duration: 200) == 0, "a buffer behind the playhead reads zero health")
        precondition(PlaybackState.nerdBufferHealth(now: 1, bufferedEnd: 4, duration: 200) == 3, "three buffered seconds past the playhead read 3s of health")
        precondition(PlaybackState.nerdBufferHealth(now: 10, bufferedEnd: 20, duration: 12) == 2, "a buffer past the end clamps to the unplayed tail")
        precondition(PlaybackState.nerdBufferHealth(now: 10, bufferedEnd: 20, duration: 0) == 10, "an unknown duration leaves the raw health")
        precondition(PlaybackState.nerdBufferHealth(now: 13, bufferedEnd: 20, duration: 12) == 7, "a playhead past the end reports the raw buffer")
    }

    /// CC subtitles (feat 57): sanitation drops blank text, non-finite
    /// starts, zero-width and inverted windows while trimming surviving
    /// text and capping the archive; the lookup reads the last covering
    /// cue in archive order (so a nested later window wins), nil in gaps,
    /// past the half-open end and on a non-finite playhead.
    static func subtitleChecks() {
        let cue = SubtitleCue(from: 0, to: 4, text: " 字幕种子行 ")
        precondition(PlaybackState.sanitizedSubtitles([cue]) == [SubtitleCue(from: 0, to: 4, text: "字幕种子行")], "sanitation trims cue text")
        precondition(PlaybackState.sanitizedSubtitles([SubtitleCue(from: 0, to: 0, text: "x")]) == [], "a zero-width window drops")
        precondition(PlaybackState.sanitizedSubtitles([SubtitleCue(from: 4, to: 0, text: "x")]) == [], "an inverted window drops")
        precondition(PlaybackState.sanitizedSubtitles([SubtitleCue(from: .nan, to: 4, text: "x")]) == [], "a non-finite start drops")
        precondition(PlaybackState.sanitizedSubtitles([SubtitleCue(from: .infinity, to: 5, text: "x")]) == [], "a non-finite start drops for infinity too")
        precondition(PlaybackState.sanitizedSubtitles([SubtitleCue(from: 0, to: 4, text: "   ")]) == [], "a blank text drops")
        let many = (0..<(PlaybackState.subtitleCueCap + 10)).map { SubtitleCue(from: Double($0), to: Double($0) + 1, text: "\($0)") }
        precondition(PlaybackState.sanitizedSubtitles(many).count == PlaybackState.subtitleCueCap, "sanitation caps the archive")
        precondition(SubtitleTimeline([]).cue(at: 1)?.text == nil, "an empty archive reads nil")
        precondition(SubtitleTimeline([cue]).cue(at: -1)?.text == nil, "before the first window reads nil")
        precondition(SubtitleTimeline(PlaybackState.sanitizedSubtitles([cue])).cue(at: 2)?.text == "字幕种子行", "inside the window reads the sanitized text")
        precondition(SubtitleTimeline([cue]).cue(at: 4)?.text == nil, "the half-open end reads nil")
        let gapped = [SubtitleCue(from: 0, to: 2, text: "a"), SubtitleCue(from: 3, to: 5, text: "b")]
        precondition(SubtitleTimeline(gapped).cue(at: 2.5)?.text == nil, "a gap between windows reads nil")
        let disordered = [SubtitleCue(from: 0, to: 6, text: "late"), SubtitleCue(from: 1, to: 3, text: "early")]
        precondition(SubtitleTimeline(disordered).cue(at: 2)?.text == "early", "the later covering cue wins in archive order")
        precondition(SubtitleTimeline(disordered).cue(at: 5)?.text == "late", "the trailing window still covers past the nested one")
        precondition(SubtitleTimeline([cue]).cue(at: .nan)?.text == nil, "a non-finite playhead reads nil")
    }

    /// feat 209 (CC 字幕语言): lan_doc 随清单解码、挑选纯函数偏好序
    /// (精确偏好 > zh 族 > 首条) 与语言偏好持久化。选择面在设置 Picker,
    /// 这里钉数据与挑选两半。
    static func subtitlePickChecks() {
        let listJSON = """
        {"code":0,"data":{"subtitle":{"subtitles":[
            {"lan":"en","lan_doc":"English","subtitle_url":"//e"},
            {"lan":"zh-Hans","subtitle_url":"//z"},
            {"lan":"ai-zh","lan_doc":"AI 中文","subtitle_url":"//a"}
        ]}}}
        """
        let list = BiliDirectClient.decodeSubtitleList(Data(listJSON.utf8))
        precondition(list?.needLogin == false, "a populated list is not the login wall")
        precondition(list?.rows.count == 3, "every URL-bearing row decodes")
        precondition(list?.rows[0].lanDoc == "English", "lan_doc rides the decode")
        precondition(list?.rows[1].lanDoc == "", "a missing lan_doc folds to blank")
        // 登录墙形状: need_login_subtitle 挂 data 层, 清单空。
        let wallJSON = """
        {"code":0,"data":{"subtitle":{"subtitles":[]},"need_login_subtitle":true}}
        """
        let wall = BiliDirectClient.decodeSubtitleList(Data(wallJSON.utf8))
        precondition(wall?.needLogin == true && wall?.rows.isEmpty == true,
                     "the login wall reads from the data level")
        let rows = list?.rows ?? []
        let langRows = BiliDirectClient.subtitleLangRows(rows)
        precondition(langRows.map(\.lan) == ["en", "zh-Hans", "ai-zh"], "lang rows keep list order")
        precondition(langRows[0].lanDoc == "English" && langRows[2].lanDoc == "AI 中文", "lang rows carry the display names")
        // 挑选序: 精确偏好命中最先, 偏好不在清单则回落 zh 族, 再回落首条。
        precondition(BiliDirectClient.pickSubtitleEntry(rows, preferredLan: "ai-zh")?.subtitleURL == "//a",
                     "the preferred lan wins an exact match")
        precondition(BiliDirectClient.pickSubtitleEntry(rows, preferredLan: "ko")?.subtitleURL == "//z",
                     "an unmet preference falls through to the zh family")
        precondition(BiliDirectClient.pickSubtitleEntry(rows, preferredLan: nil)?.subtitleURL == "//z",
                     "no preference keeps the zh-family default")
        precondition(BiliDirectClient.pickSubtitleEntry(rows, preferredLan: "")?.subtitleURL == "//z",
                     "a blank preference behaves like none")
        precondition(BiliDirectClient.pickSubtitleEntry(Array(rows.reversed()), preferredLan: nil)?.lan == "ai-zh",
                     "the ai-zh row counts as zh family too")
        let englishOnly = [rows[0]]
        precondition(BiliDirectClient.pickSubtitleEntry(englishOnly, preferredLan: nil)?.lan == "en",
                     "no zh row at all folds to the first entry")
        precondition(BiliDirectClient.pickSubtitleEntry([], preferredLan: "en") == nil,
                     "an empty list reads nil and the caller treats it as no CC")
        // 偏好持久化: 空 = 无偏好, 覆盖写与清除走同一 store。
        let suite = "coretest.subtitlelan.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalSubtitleLanguageStore.lan(defaults: defaults) == nil, "a fresh store has no preference")
        LocalSubtitleLanguageStore.save("en", defaults: defaults)
        precondition(LocalSubtitleLanguageStore.lan(defaults: defaults) == "en", "the saved lan reads back")
        LocalSubtitleLanguageStore.save("", defaults: defaults)
        precondition(LocalSubtitleLanguageStore.lan(defaults: defaults) == nil, "a blank write reads back as no preference")
        LocalSubtitleLanguageStore.clear(defaults: defaults)
        precondition(LocalSubtitleLanguageStore.lan(defaults: defaults) == nil, "a clear leaves no preference")
    }

    /// feat 210 (CC 双语对照): the translation pick and the line-binding
    /// mirror. The pick skips the primary lan and folds to nil when nothing
    /// else remains; the binding overlays each translation line on the
    /// nearest primary line inside the strict half-second window, keeping
    /// the primary spelling so the view's exact-seconds lookup hits.
    static func subtitleTranslationChecks() {
        let rows: [(lan: String, lanDoc: String, subtitleURL: String)] = [
            ("zh-Hans", "简体中文", "//z"), ("en", "English", "//e"), ("ko", "한국어", "//k"),
        ]
        precondition(BiliDirectClient.pickTranslationEntry(rows, primaryLan: "zh-Hans")?.subtitleURL == "//e",
                     "the translation is the first non-primary row")
        precondition(BiliDirectClient.pickTranslationEntry(rows, primaryLan: "en")?.subtitleURL == "//z",
                     "skipping the primary keeps list order")
        precondition(BiliDirectClient.pickTranslationEntry(rows, primaryLan: "ko")?.subtitleURL == "//z",
                     "an unrelated primary still skips only itself")
        precondition(BiliDirectClient.pickTranslationEntry(rows, primaryLan: nil) == nil,
                     "a nil primary drops the translation leg")
        let zhOnly = [rows[0]]
        precondition(BiliDirectClient.pickTranslationEntry(zhOnly, primaryLan: "zh-Hans") == nil,
                     "the primary alone leaves no translation")
        precondition(BiliDirectClient.pickTranslationEntry([], primaryLan: nil) == nil,
                     "an empty list reads nil and the caller drops the leg")

        let primary = [
            LyricLine(time: "00:08.00", text: "主行一"),
            LyricLine(time: "00:20.00", text: "主行二"),
            LyricLine(time: "00:32.50", text: "主行三"),
        ]
        let aligns = LyricLine.alignTranslationLines(
            primary: primary,
            translation: [
                LyricLine(time: "00:08.20", text: "line one"),
                LyricLine(time: "00:20.30", text: "line two"),
                LyricLine(time: "00:32.10", text: "line three"),
                LyricLine(time: "00:41.00", text: "interlude"),
            ])
        precondition(aligns.count == 3, "the out-of-window interlude drops")
        precondition(aligns[0].time == "00:08.00" && aligns[0].text == "line one",
                     "a close line binds to the nearest primary")
        precondition(aligns[1].time == "00:20.00", "the binding keeps the primary's spelling")
        precondition(aligns[2].time == "00:32.50", "a line nearer another primary binds there")
        precondition(LyricLine.alignTranslationLines(primary: [], translation: [LyricLine(time: "00:08.20", text: "x")]).isEmpty,
                     "no primary lines means no bindings")
        let threshold = LyricLine.alignTranslationLines(
            primary: primary, translation: [LyricLine(time: "00:08.50", text: "edge")])
        precondition(threshold.isEmpty, "exactly at the 0.5s window stays unbound")
    }

    /// feat 332 (字幕原文优先): the latin-title primary pick, the cached
    /// payload's lan trust gate, and the whole-cue lookup the overlay uses
    /// for its translation key. A latin-titled video's zh-family rows are
    /// AI translations, so the pick reaches for a foreign original first
    /// and only falls back to manual zh, then ai-zh; the explicit user
    /// preference still outranks the heuristic. The cache gate keeps old
    /// Chinese-video snapshots valid while forcing a fresh network leg on
    /// snapshots that most likely captured the ai-zh face.
    static func subtitleOriginalLanChecks() {
        precondition(BiliDirectClient.titleIsLatin("Hello World"), "pure ASCII spells latin")
        precondition(BiliDirectClient.titleIsLatin(""), "an empty title defaults to latin")
        precondition(!BiliDirectClient.titleIsLatin("晴天"), "a CJK ideograph breaks the latin run")
        precondition(!BiliDirectClient.titleIsLatin("㐀"), "CJK extension A breaks the latin run too")
        precondition(!BiliDirectClient.titleIsLatin("アニメ"), "kana breaks the latin run")
        precondition(!BiliDirectClient.titleIsLatin("한국어"), "hangul breaks the latin run")
        precondition(!BiliDirectClient.titleIsLatin("Hello 你好"), "one CJK scalar in a latin run breaks it")

        let rows: [BiliDirectClient.SubtitleEntry] = [
            (lan: "zh-Hans", lanDoc: "简体中文", subtitleURL: "//z"),
            (lan: "en", lanDoc: "English", subtitleURL: "//e"),
            (lan: "ai-zh", lanDoc: "AI 中文", subtitleURL: "//a"),
        ]
        precondition(BiliDirectClient.pickSubtitleEntry(rows, preferredLan: nil, titleIsLatin: true)?.subtitleURL == "//e",
                     "a latin video reaches past the zh family for the foreign original")
        precondition(BiliDirectClient.pickSubtitleEntry([rows[0]], preferredLan: nil, titleIsLatin: true)?.subtitleURL == "//z",
                     "a manual zh row is the latin fallback when no foreign track exists")
        precondition(BiliDirectClient.pickSubtitleEntry([rows[2]], preferredLan: nil, titleIsLatin: true)?.subtitleURL == "//a",
                     "an ai-only list still reads the ai track rather than nothing")
        precondition(BiliDirectClient.pickSubtitleEntry(rows, preferredLan: "ai-zh", titleIsLatin: true)?.subtitleURL == "//a",
                     "the user's explicit pick outranks the latin heuristic")
        precondition(BiliDirectClient.pickSubtitleEntry(rows, preferredLan: nil, titleIsLatin: false)?.subtitleURL == "//z",
                     "a CJK title keeps the old zh-family default (regression)")

        precondition(!BiliDirectClient.cacheLanTrustworthy("ai-zh", title: "Hello"),
                     "an ai snapshot never passes the gate")
        precondition(BiliDirectClient.cacheLanTrustworthy("en", title: "Hello"),
                     "a recorded original lan passes")
        precondition(!BiliDirectClient.cacheLanTrustworthy(nil, title: "Hello"),
                     "an old latin-title snapshot most likely holds the ai face")
        precondition(BiliDirectClient.cacheLanTrustworthy(nil, title: "晴天"),
                     "an old CJK-title snapshot stays cache-hit cheap")
        precondition(BiliDirectClient.cacheLanTrustworthy("lrc", title: "Hello"),
                     "the LRC fallback marker reads trustworthy")
        precondition(!BiliDirectClient.cacheLanTrustworthy("", title: "Hello"),
                     "a blank record behaves like a missing one")

        let sequential = SubtitleTimeline([
            SubtitleCue(from: 0, to: 2, text: "A"),
            SubtitleCue(from: 3, to: 5, text: "B"),
        ])
        precondition(sequential.cue(at: 1.5)?.text == "A", "an in-window second reads its cue")
        precondition(sequential.cue(at: 1.5)?.from == 0, "the returned cue carries from for the translation key")
        precondition(sequential.cue(at: 0)?.text == "A", "the from boundary is inclusive")
        precondition(sequential.cue(at: 2) == nil, "the to boundary is exclusive")
        precondition(sequential.cue(at: 2.5) == nil, "a gap reads nil")
        precondition(sequential.cue(at: 4)?.text == "B", "the second window reads its own cue")
        precondition(sequential.cue(at: -1) == nil, "a negative playhead reads nil")
        precondition(sequential.cue(at: 5) == nil, "past the last window reads nil")
        precondition(sequential.cue(at: .nan) == nil, "a non-finite playhead reads nil")
        let overlapping = SubtitleTimeline([
            SubtitleCue(from: 0, to: 2, text: "A"),
            SubtitleCue(from: 1, to: 3, text: "B"),
        ])
        precondition(overlapping.cue(at: 1.5)?.text == "B", "a non-sequential archive takes the last covering cue")
    }

    /// feat 100 (B站 CC 字幕当歌词): the cue → lyric-line conversion
    /// spells each start time in the same `[mm:ss.xx]` LRC format the
    /// timestamp parser accepts, so every produced line re-parses to its
    /// own cue start — the active-line timeline and the displayed rows
    /// stay one array. Pure math on integer hundredths, no float drift.
    static func subtitleLyricLinesChecks() {
        let lines = LyricLine.lines(fromSubtitleCues: [
            SubtitleCue(from: 8.34, to: 12, text: "第一行"),
            SubtitleCue(from: 75, to: 78, text: "第二行"),
        ])
        precondition(lines.count == 2, "one cue becomes one lyric line")
        precondition(lines[0].time == "00:08.34", "a sub-minute start spells mm:ss.xx")
        precondition(lines[0].seconds == 8.34, "the spelled time re-parses to the cue start")
        precondition(lines[0].text == "第一行", "cue text passes through verbatim")
        precondition(lines[1].time == "01:15.00", "a past-minute start carries the minute")
        precondition(lines[1].seconds == 75, "the minute spelling re-parses exactly")
        precondition(LyricLine.lines(fromSubtitleCues: []).isEmpty, "an empty archive yields empty lyrics")
        // 0.999s rounds up into the next hundredth — the format stays
        // parseable rather than bleeding a float artifact into the text.
        let rounded = LyricLine.lines(fromSubtitleCues: [SubtitleCue(from: 0.999, to: 2, text: "x")])
        precondition(rounded[0].time == "00:01.00", "hundredth rounding keeps the format parseable")
        precondition(rounded[0].seconds == 1.0, "the rounded spelling re-parses to the rounded start")
        let late = LyricLine.lines(fromSubtitleCues: [SubtitleCue(from: 3599.999, to: 3600, text: "x")])
        precondition(late[0].time == "60:00.00", "the hour mark spills into the minute field (%02d has no 59 cap)")
        precondition(late[0].seconds == 3600.0, "the spilled-minute spelling still re-parses exactly")
    }

    /// Stream cache eviction (StreamCache.evictionPlan): oldest files go
    /// first until the directory fits the cap, a fitting directory loses
    /// nothing, and one oversize file is dropped whole.
    static func streamCacheChecks() {
        func entry(_ name: String, _ size: Int, _ minutesAgo: Int) -> StreamCache.Entry {
            StreamCache.Entry(name: name, size: size, modified: Date(timeIntervalSinceNow: Double(-minutesAgo * 60)))
        }
        let files = [entry("new.mp3", 40, 1), entry("mid.mp3", 40, 10), entry("old.mp3", 40, 60)]
        precondition(StreamCache.evictionPlan(files, capBytes: 120) == [], "a fitting directory loses nothing")
        precondition(StreamCache.evictionPlan(files, capBytes: 100) == ["old.mp3"], "the oldest file goes first")
        precondition(StreamCache.evictionPlan(files, capBytes: 50) == ["old.mp3", "mid.mp3"], "eviction continues until it fits")
        let oversize = [entry("huge.mp3", 300, 5), entry("small.mp3", 10, 1)]
        precondition(StreamCache.evictionPlan(oversize, capBytes: 100) == ["huge.mp3"], "one oversize file is dropped whole")
        precondition(StreamCache.evictionPlan([], capBytes: 0) == [], "an empty directory never evicts")
        precondition(StreamCache.evictionPlan(files, capBytes: -1) == [], "a negative cap is inert")
        let a = StreamCache.fileURL(for: "BV1d6Et6WE8E", cid: 42, kind: "audio")
        let b = StreamCache.fileURL(for: "BV1d6Et6WE8E", cid: 43, kind: "audio")
        precondition(a != b, "distinct cids map to distinct files")
        precondition(a.lastPathComponent == "BV1d6Et6WE8E-42.audio", "the file name carries bvid, cid and kind")
        precondition(StreamCache.totalBytes(files) == 120, "totalBytes sums every entry")
        precondition(StreamCache.totalBytes([]) == 0, "an empty directory sums to zero")
        precondition(StreamCache.formattedSize(0) == "0.0 MB", "an empty cache formats as 0.0 MB")
        precondition(StreamCache.formattedSize(1_048_576) == "1.0 MB", "a mebibyte formats as 1.0 MB")
        precondition(StreamCache.formattedSize(2_621_440) == "2.5 MB", "fractions keep one decimal")
        // 149 cache-quota: the 不限 choice (cap 0) is inert — eviction must
        // not read "everything exceeds zero" and wipe the directory.
        precondition(StreamCache.evictionPlan(files, capBytes: 0) == [], "an unlimited cap evicts nothing")
        quotaChangeEvictionChecks()
        cacheQuotaChecks()
    }

    /// feat 330 配额调整破坏面预演 (StreamCache.quotaChangeEvictionCount):
    /// 驱逐文件折回曲目行数——双文件组部分驱逐与整组俱灭同记一行, 未解析
    /// 文件折零行, cap 0 (不限) 与装得下都零驱逐零弹窗。钉测边界沿 2853
    /// 同款: 140 总量对 100/70/30/25 四档, 每档销面手工镜像 (257 判例:
    /// 期望必须逐档独立推)。
    static func quotaChangeEvictionChecks() {
        func entry(_ name: String, _ size: Int, _ minutesAgo: Int) -> StreamCache.Entry {
            StreamCache.Entry(name: name, size: size, modified: Date(timeIntervalSinceNow: Double(-minutesAgo * 60)))
        }
        let files = [
            entry("BV1a-10.audio", 40, 60), entry("BV1a-10.video", 40, 50),
            entry("BV2b-20.audio", 30, 40), entry("BV3c-30.audio", 30, 30)]
        precondition(StreamCache.quotaChangeEvictionCount(entries: files, newCapBytes: 0) == 0,
                     "downgrading to unlimited never evicts (cap 0 stays inert)")
        precondition(StreamCache.quotaChangeEvictionCount(entries: files, newCapBytes: 200) == 0,
                     "a fitting directory prompts nothing")
        precondition(StreamCache.quotaChangeEvictionCount(entries: files, newCapBytes: 100) == 1,
                     "a partial eviction of a two-file row still counts that one row")
        precondition(StreamCache.quotaChangeEvictionCount(entries: files, newCapBytes: 70) == 1,
                     "a fully evicted row folds its two files back to one row")
        precondition(StreamCache.quotaChangeEvictionCount(entries: files, newCapBytes: 30) == 2,
                     "eviction across rows counts each hit row once")
        precondition(StreamCache.quotaChangeEvictionCount(entries: files, newCapBytes: 25) == 3,
                     "every hit row is counted when all are evicted")
        precondition(StreamCache.quotaChangeEvictionCount(entries: [], newCapBytes: 50) == 0,
                     "an empty cache prompts nothing")
        precondition(StreamCache.quotaChangeEvictionCount(entries: [entry("garbage.bin", 100, 80)], newCapBytes: 50) == 0,
                     "unparsed files evict bytes but fold to zero library rows")
    }

    /// Cache quota choice + store (feat 149): the byte/label mapping for
    /// every picker row, the absent-key default, save/read round-trips and
    /// the corrupt-value fallback, all through an isolated defaults suite.
    static func cacheQuotaChecks() {
        let suites: [String] = ["ytm_quota_a", "ytm_quota_b"]
        for name in suites { UserDefaults().removePersistentDomain(forName: name) }
        let suite = UserDefaults(suiteName: suites[0])
        precondition(suite != nil, "isolated defaults suite missing")

        precondition(CacheQuotaChoice.mb200.bytes == 200 * 1024 * 1024, "the default choice maps to the historical 200 MB cap")
        precondition(CacheQuotaChoice.mb500.bytes == 500 * 1024 * 1024, "500 MB maps to its byte count")
        precondition(CacheQuotaChoice.gb1.bytes == 1024 * 1024 * 1024, "1 GB maps to its byte count")
        precondition(CacheQuotaChoice.gb2.bytes == 2 * 1024 * 1024 * 1024, "2 GB maps to its byte count")
        precondition(CacheQuotaChoice.unlimited.bytes == 0, "unlimited maps to the inert zero cap")
        precondition(CacheQuotaChoice.mb200.label == "200 MB", "sub-gigabyte rows label in MB")
        precondition(CacheQuotaChoice.gb1.label == "1 GB", "gigabyte rows label in GB")
        precondition(CacheQuotaChoice.gb2.label == "2 GB", "two gigabytes label as 2 GB")
        precondition(CacheQuotaChoice.unlimited.label == "不限", "the unlimited row labels 不限")
        precondition(CacheQuotaChoice.allCases.count == 5, "the picker offers five rows")

        precondition(LocalCacheQuotaStore.choice(defaults: suite!) == .mb200, "an absent key reads as the 200 MB default, not unlimited")
        LocalCacheQuotaStore.save(.gb1, defaults: suite!)
        precondition(LocalCacheQuotaStore.choice(defaults: suite!) == .gb1, "a saved choice round-trips")
        LocalCacheQuotaStore.save(.unlimited, defaults: suite!)
        precondition(LocalCacheQuotaStore.choice(defaults: suite!) == .unlimited, "the explicit unlimited choice survives a round-trip")
        suite!.set(7777, forKey: LocalCacheQuotaStore.storageKey)
        precondition(LocalCacheQuotaStore.choice(defaults: suite!) == .mb200, "a corrupt raw value falls back to the default")
        LocalCacheQuotaStore.clear(defaults: suite!)
        precondition(LocalCacheQuotaStore.choice(defaults: suite!) == .mb200, "clearing restores the default")
        let other = UserDefaults(suiteName: suites[1])
        precondition(other != nil && LocalCacheQuotaStore.choice(defaults: other!) == .mb200, "suites stay isolated")
        for name in suites { UserDefaults().removePersistentDomain(forName: name) }
    }

    static func smartDownloadPlanChecks() {
        let first = DemoTrack.MediaID(bvid: "B1", cid: 1)
        let second = DemoTrack.MediaID(bvid: "B1", cid: 2)
        precondition(StreamCache.smartDownloadPlan(liked: [first, second, second], cached: [first],
                                                   enabled: true, limit: 10) == [second],
                     "a cached part must not suppress a different selected part")

        precondition(
            StreamCache.smartDownloadPlan(liked: ["B1"], cached: [], enabled: false, limit: 10) == [],
            "the toggle gates the whole plan"
        )
        precondition(
            StreamCache.smartDownloadPlan(liked: ["B1", "B2"], cached: [], enabled: true, limit: 10)
                == ["B1", "B2"],
            "an enabled plan names fresh rows"
        )
        precondition(
            StreamCache.smartDownloadPlan(liked: ["B1", "B2", "B3"], cached: ["B2"], enabled: true, limit: 10)
                == ["B1", "B3"],
            "rows already on the device drop out"
        )
        precondition(
            StreamCache.smartDownloadPlan(liked: ["B1", "B1", "B2"], cached: [], enabled: true, limit: 10)
                == ["B1", "B2"],
            "duplicates keep their first mention"
        )
        precondition(
            StreamCache.smartDownloadPlan(liked: ["B1", "B2", "B3"], cached: [], enabled: true, limit: 2)
                == ["B1", "B2"],
            "the limit truncates in order"
        )
        precondition(
            StreamCache.smartDownloadPlan(liked: ["B1"], cached: [], enabled: true, limit: 0) == [],
            "a zero limit is inert"
        )
        precondition(
            StreamCache.smartDownloadPlan(liked: ["B1", "B2"], cached: ["B1", "B2"], enabled: true, limit: 5)
                == [],
            "a fully-on-device batch plans nothing"
        )
        let suiteName = "ytm_smartdownload_checks"
        let suite = UserDefaults(suiteName: suiteName)!
        suite.removeObject(forKey: LocalSmartDownloadsStore.storageKey)
        precondition(LocalSmartDownloadsStore.isEnabled(defaults: suite), "an absent key reads as on")
        LocalSmartDownloadsStore.save(enabled: false, defaults: suite)
        precondition(!LocalSmartDownloadsStore.isEnabled(defaults: suite), "the saved off state sticks")
        suite.removeObject(forKey: LocalSmartDownloadsStore.storageKey)
        precondition(LocalSmartDownloadsStore.isEnabled(defaults: suite), "re-reading an absent key reads as on again")
        UserDefaults().removePersistentDomain(forName: suiteName)
    }

    /// feat 275 队列恢复门逐规则钉: 三门各自独立拦, 全过才放行重踢排水循环。
    static func downloadQueueResumeChecks() {
        precondition(
            StreamCache.shouldResumeDownloadQueue(queueCount: 2, paused: true, allowed: true) == false,
            "a paused queue never re-kicks"
        )
        precondition(
            StreamCache.shouldResumeDownloadQueue(queueCount: 2, paused: false, allowed: false) == false,
            "resume still honors the smart-download gate"
        )
        precondition(
            StreamCache.shouldResumeDownloadQueue(queueCount: 0, paused: false, allowed: true) == false,
            "an empty queue has nothing to resume"
        )
        precondition(
            StreamCache.shouldResumeDownloadQueue(queueCount: 1, paused: false, allowed: true) == true,
            "all three gates passing re-kicks the drain loop"
        )
    }

    /// feat 291 失败重试计划逐规则钉: busy 面拦在途/落盘, 失败序保真,
    /// 清单内重复取首现; 无上限——失败条目当初就是排队过的, 回队不设新闸。
    static func downloadRetryPlanChecks() {
        precondition(
            StreamCache.downloadRetryPlan(failed: ["B1", "B2"], busy: ["B1"]) == ["B2"],
            "an already-busy id never re-queues"
        )
        precondition(
            StreamCache.downloadRetryPlan(failed: ["B3", "B1", "B2"], busy: []) == ["B3", "B1", "B2"],
            "the failure order survives the plan"
        )
        precondition(
            StreamCache.downloadRetryPlan(failed: ["B1", "B2", "B1"], busy: []) == ["B1", "B2"],
            "an in-list duplicate keeps its first mention"
        )
        precondition(
            StreamCache.downloadRetryPlan(failed: ["B1", "B2", "B3"], busy: ["B2"]) == ["B1", "B3"],
            "a busy id drops out without disturbing the order of the rest"
        )
        precondition(
            StreamCache.downloadRetryPlan(failed: ["B1", "B2"], busy: ["B1", "B2"]) == [],
            "a fully-busy failure list plans nothing"
        )
    }

    /// feat 351 自动重试门逐规则钉: 上限内(counting 2 恰在门上是契约本身)
    /// 且未摘出且属喜欢才排; 摘出与未喜欢各自单独拦。Pure 函数逐参数面。
    static func downloadAutoRetryPlanChecks() {
        precondition(
            StreamCache.downloadAutoRetryPlan(
                attempts: 1, dismissed: false, liked: true, maxAttempts: 2),
            "the first failure schedules an auto retry"
        )
        precondition(
            StreamCache.downloadAutoRetryPlan(
                attempts: 2, dismissed: false, liked: true, maxAttempts: 2),
            "the max-attempts boundary still schedules the last auto retry"
        )
        precondition(
            StreamCache.downloadAutoRetryPlan(
                attempts: 3, dismissed: false, liked: true, maxAttempts: 2) == false,
            "beyond the cap the row waits for a manual retry"
        )
        precondition(
            StreamCache.downloadAutoRetryPlan(
                attempts: 1, dismissed: true, liked: true, maxAttempts: 2) == false,
            "a user-dismissed row never auto-requeues"
        )
        precondition(
            StreamCache.downloadAutoRetryPlan(
                attempts: 1, dismissed: false, liked: false, maxAttempts: 2) == false,
            "unliked rows never auto-requeue (feat 221 liked-only)"
        )
    }

    /// feat 351 指数退避曲线钉: 第 n 次等 base * 2^(n-1), 首试恰等 base,
    /// 非法 0 次钳回 base; 烟测缩小 base 倍率关系不变形。
    static func downloadAutoRetryDelayChecks() {
        precondition(
            StreamCache.downloadAutoRetryDelay(attempt: 1, base: 5) == 5,
            "the first failure waits exactly the base delay"
        )
        precondition(
            StreamCache.downloadAutoRetryDelay(attempt: 2, base: 5) == 10,
            "the second attempt doubles the delay"
        )
        precondition(
            StreamCache.downloadAutoRetryDelay(attempt: 3, base: 5) == 20,
            "the third attempt doubles again"
        )
        precondition(
            StreamCache.downloadAutoRetryDelay(attempt: 0, base: 5) == 5,
            "a nonsensical attempt count clamps to the base delay"
        )
        precondition(
            StreamCache.downloadAutoRetryDelay(attempt: 2, base: 0.5) == 1.0,
            "a smoke-scaled base keeps the doubling ratio"
        )
    }

    static func downloadNotifyBodyChecks() {
        precondition(
            StreamCache.downloadNotifyBody(finished: 0, total: 3, title: nil) == nil,
            "a zero-finished batch is the failure face, not a notify"
        )
        precondition(
            StreamCache.downloadNotifyBody(finished: 2, total: 0, title: nil) == nil,
            "an empty batch notifies nothing"
        )
        precondition(
            StreamCache.downloadNotifyBody(finished: -1, total: 3, title: nil) == nil,
            "a negative finished count is inert"
        )
        precondition(
            StreamCache.downloadNotifyBody(finished: 1, total: 1, title: "A") == "已下载「A」",
            "a single full batch names the track"
        )
        precondition(
            StreamCache.downloadNotifyBody(finished: 1, total: 1, title: nil) == "已下载 1 首",
            "a single full batch without a title still counts"
        )
        precondition(
            StreamCache.downloadNotifyBody(finished: 3, total: 3, title: "A") == "已下载 3 首",
            "a multi full batch reports the count, not one title"
        )
        precondition(
            StreamCache.downloadNotifyBody(finished: 2, total: 3, title: nil) == "2 首已下载，1 首失败",
            "a partial batch splits finished and failed"
        )
        precondition(
            StreamCache.downloadNotifyBody(finished: 2, total: 3, title: "A") == "2 首已下载，1 首失败",
            "a partial batch ignores the title"
        )
    }

    /// feat 224 缓存孤儿 plan 六面: 空缓存惰性/非空保留集救不了空缓存/
    /// 空保留集=全孤儿/混合保序/重复保首现/保留超集出空。
    static func orphanCacheBvidsChecks() {
        precondition(
            StreamCache.orphanCacheBvids(cached: [], kept: []) == [],
            "an empty cache plans no orphans"
        )
        precondition(
            StreamCache.orphanCacheBvids(cached: [], kept: ["B1"]) == [],
            "a non-empty keep set does not rescue an empty cache"
        )
        precondition(
            StreamCache.orphanCacheBvids(cached: ["B1", "B2"], kept: []) == ["B1", "B2"],
            "an empty keep set marks every cached bvid an orphan"
        )
        precondition(
            StreamCache.orphanCacheBvids(cached: ["B1", "B2", "B3"], kept: ["B2"]) == ["B1", "B3"],
            "orphans keep cache order"
        )
        precondition(
            StreamCache.orphanCacheBvids(cached: ["B1", "B1", "B2"], kept: ["B2"]) == ["B1"],
            "duplicates keep their first mention"
        )
        precondition(
            StreamCache.orphanCacheBvids(cached: ["B1", "B2"], kept: ["B1", "B2", "B3"]) == [],
            "a keep-set superset orphanates nothing"
        )
    }

    /// feat 225 歌词全文搜索: LocalLyricsStore 存取语义 (键形状/空行丢弃/
    /// 幂等/删链) + LyricsSearch 纯函数面 (空白查询零命中/CJK 精确命中/
    /// 拉丁大小写折叠+每曲首行/排序与 limit 截断/snippet 短行原样+长窗
    /// 三向裁剪)。store 走隔离 suite 与 loudnessStoreChecks 同门。
    static func lyricsSearchChecks() {
        let suite = "coretest.lyrics.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalLyricsStore.key(bvid: "BV1", cid: 42) == "BV1-42",
                     "key must mirror the StreamCache filename layout")
        precondition(LocalLyricsStore.text(bvid: "BV1", cid: 42, defaults: defaults) == nil,
                     "an unstored track reads nil")
        precondition(LocalLyricsStore.entries(defaults: defaults).isEmpty,
                     "an empty store yields no entries")
        LocalLyricsStore.save(bvid: "BV1", cid: 42, lines: ["第一行", "", "第二行"], defaults: defaults)
        precondition(LocalLyricsStore.text(bvid: "BV1", cid: 42, defaults: defaults) == "第一行\n第二行",
                     "blank lines drop and the rest join with newlines")
        LocalLyricsStore.save(bvid: "BV1", cid: 42, lines: ["第一行", "第二行"], defaults: defaults)
        precondition(LocalLyricsStore.text(bvid: "BV1", cid: 42, defaults: defaults) == "第一行\n第二行",
                     "an identical save stays idempotent")
        LocalLyricsStore.save(bvid: "BV1", cid: 42, lines: ["", "  "], defaults: defaults)
        precondition(LocalLyricsStore.text(bvid: "BV1", cid: 42, defaults: defaults) == "第一行\n第二行",
                     "an all-blank save keeps the previous text")
        LocalLyricsStore.save(bvid: "BV1", cid: 42, lines: ["换行文本"], defaults: defaults)
        precondition(LocalLyricsStore.text(bvid: "BV1", cid: 42, defaults: defaults) == "换行文本",
                     "a changed save overwrites")
        LocalLyricsStore.save(bvid: "BV2", cid: 7, lines: ["别的曲目"], defaults: defaults)
        let stored = LocalLyricsStore.entries(defaults: defaults)
        precondition(stored.count == 2, "two stored tracks read back as two entries")
        precondition(stored.contains { $0.bvid == "BV1" && $0.cid == 42 && $0.text == "换行文本" },
                     "each entry keeps its bvid/cid/text")
        LocalLyricsStore.remove(bvid: "BV1", cid: 42, defaults: defaults)
        precondition(LocalLyricsStore.text(bvid: "BV1", cid: 42, defaults: defaults) == nil,
                     "remove drops one key")
        precondition(LocalLyricsStore.text(bvid: "BV2", cid: 7, defaults: defaults) == "别的曲目",
                     "remove spares the other key")
        LocalLyricsStore.removeAll(defaults: defaults)
        precondition(LocalLyricsStore.entries(defaults: defaults).isEmpty,
                     "removeAll empties the store")

        func entry(_ bvid: String, _ cid: UInt64, _ text: String) -> LyricsSearch.Entry {
            LyricsSearch.Entry(bvid: bvid, cid: cid, text: text)
        }
        let a = entry("BVA", 1, "skyline in the dark\nsecond line")
        let b = entry("BVB", 2, "under the sky\nSKY again")
        let c = entry("BVC", 3, "月光落在左手上\n另一行歌词")
        let d = entry("BVD", 4, "nothing relevant here")
        precondition(
            LyricsSearch.matches(query: "  ", entries: [a, b, c, d], limit: 5).isEmpty,
            "a blank query matches nothing"
        )
        precondition(
            LyricsSearch.matches(query: "月光", entries: [a, c], limit: 5) ==
                [LyricsSearch.Match(bvid: "BVC", cid: 3, line: "月光落在左手上")],
            "a CJK query pins an exact hit row"
        )
        let sky = LyricsSearch.matches(query: "SKY", entries: [a, b], limit: 5)
        precondition(sky.count == 2, "a latin query folds case across two entries")
        precondition(sky[0].bvid == "BVA" && sky[0].line == "skyline in the dark",
                     "the first matching line of an entry wins")
        precondition(sky[1].bvid == "BVB" && sky[1].line == "under the sky",
                     "case folding matches the second entry's first line")
        let both = LyricsSearch.matches(query: "sky", entries: [b], limit: 5)
        precondition(both.count == 1 && both[0].line == "under the sky",
                     "an entry reports only its first matching line")
        let ordered = LyricsSearch.matches(query: "sky", entries: [d, b, a], limit: 5)
        precondition(ordered.map { $0.bvid } == ["BVA", "BVB"], "hits sort by bvid regardless of entry order")
        precondition(
            LyricsSearch.matches(query: "sky", entries: [a, b, c, d], limit: 1).map { $0.bvid } == ["BVA"],
            "limit truncates in sorted order"
        )
        precondition(
            LyricsSearch.matches(query: "sky", entries: [a, b, c, d], limit: 5) ==
                LyricsSearch.matches(query: "sky", entries: [a, b, c, d], limit: 9),
            "a limit above the hit count changes nothing"
        )
        precondition(!LyricsSearch.isHit(line: "skyline", query: "  "),
                     "a blank query hits nothing even on a matching line")
        precondition(LyricsSearch.isHit(line: "skyline", query: "SKY") && !LyricsSearch.isHit(line: "flatline", query: "SKY"),
                     "isHit mirrors the folded rule")
        precondition(
            LyricsSearch.snippet(line: "月光落在左手上", query: "月光", max: 36) == "月光落在左手上",
            "a short line passes through verbatim"
        )
        precondition(
            LyricsSearch.snippet(line: "abcd", query: "b", max: 4) == "abcd",
            "a line at exactly max stays verbatim"
        )
        // 长行三向: 头部命中只带尾省略/尾部命中只带头省略/中部命中双省略,
        // 无命中行折回头部截断——同一条 16 字母线钉四面。
        let line = "abcdefghijklmnop"
        precondition(LyricsSearch.snippet(line: line, query: "cde", max: 4) == "abcd…",
                     "a head hit keeps a trailing ellipsis only")
        precondition(LyricsSearch.snippet(line: line, query: "nop", max: 6) == "…klmnop",
                     "a tail hit keeps a leading ellipsis only")
        precondition(LyricsSearch.snippet(line: line, query: "hij", max: 4) == "…fghi…",
                     "a middle hit is ellipsized on both sides")
        precondition(LyricsSearch.snippet(line: line, query: "zzz", max: 4) == "abcd…",
                     "a miss trims from the head with a trailing ellipsis")
    }

    /// feat 281 歌词载荷缓存: LocalLyricsPayload 纯函数面 (make 映射与
    /// 译文排序/joinedText 空行丢弃/roundtrip 等值) + 双写语义 (text 键
    /// 同源/空载荷静默丢弃/坏串落 miss) + mergeTranslations 立档与换段 +
    /// remove/removeAll 双键齐清邻键幸存。store 走隔离 suite 与
    /// lyricsSearchChecks 同门。
    static func lyricsPayloadChecks() {
        let suite = "coretest.lyricspayload.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        let made = LocalLyricsPayload.make(
            cues: [SubtitleCue(from: 0.5, to: 2.0, text: "CC0")],
            lyrics: [LyricLine(time: "00:01.50", text: "first"),
                     LyricLine(time: "00:02.75", text: "second")],
            translations: [3.0: "三", 1.5: "一", 2.0: "二"]
        )
        precondition(made.cues.count == 1 && made.cues[0].from == 0.5 && made.cues[0].to == 2.0 && made.cues[0].text == "CC0",
                     "make maps each cue's endpoints and text verbatim")
        precondition(made.lines.map { $0.time } == ["00:01.50", "00:02.75"],
                     "make keeps the LRC time strings for seconds re-derivation")
        precondition(made.translations.map { $0.seconds } == [1.5, 2.0, 3.0],
                     "make sorts translations by seconds for stable encoding")
        precondition(made.joinedText == "first\nsecond", "joinedText joins the non-blank lines")
        precondition(LocalLyricsPayload(cues: made.cues, lines: made.lines, translations: made.translations) == made,
                     "payload equality is memberwise")

        // 双写: payload JSON 与 text 键同键落盘, roundtrip 等值; text 孪生
        // 沿 joinedText, 搜索面 entries() 无感。
        LocalLyricsStore.save(bvid: "BVX", cid: 42, payload: made, defaults: defaults)
        let round = LocalLyricsStore.payload(bvid: "BVX", cid: 42, defaults: defaults)
        precondition(round == made, "a saved payload roundtrips verbatim")
        precondition(LocalLyricsStore.text(bvid: "BVX", cid: 42, defaults: defaults) == "first\nsecond",
                     "the text twin carries the joined non-blank lines")
        LocalLyricsStore.save(bvid: "BVX", cid: 43, payload: LocalLyricsPayload(), defaults: defaults)
        precondition(LocalLyricsStore.payload(bvid: "BVX", cid: 43, defaults: defaults) == nil,
                     "an empty payload is silently discarded as a miss")
        precondition(LocalLyricsStore.text(bvid: "BVX", cid: 43, defaults: defaults) == nil,
                     "an empty payload writes no text twin either")
        var corrupt = defaults.dictionary(forKey: LocalLyricsStore.payloadKey) ?? [:]
        corrupt[LocalLyricsStore.key(bvid: "BVX", cid: 44)] = "{not json"
        defaults.set(corrupt, forKey: LocalLyricsStore.payloadKey)
        precondition(LocalLyricsStore.payload(bvid: "BVX", cid: 44, defaults: defaults) == nil,
                     "a corrupt snapshot decodes as a miss, not a crash")

        // mergeTranslations: 无载荷以当前词行立档, 有载荷并段回填 (存量段
        // 保留+新段并入), 译文按秒排序落盘; 邻轨不受牵连。
        LocalLyricsStore.mergeTranslations(bvid: "BVX", cid: 45,
                                           translations: [2.0: "二"],
                                           lyrics: [LyricLine(time: "00:01.00", text: "only")],
                                           defaults: defaults)
        let fresh = LocalLyricsStore.payload(bvid: "BVX", cid: 45, defaults: defaults)
        precondition(fresh?.cues.isEmpty == true && fresh?.lines.map { $0.time } == ["00:01.00"],
                     "a merge without a prior payload records the current lyrics")
        precondition(fresh?.translations.map { $0.text } == ["二"],
                     "the merged translations land verbatim")
        LocalLyricsStore.mergeTranslations(bvid: "BVX", cid: 45,
                                           translations: [3.0: "三", 1.5: "一"],
                                           lyrics: [],
                                           defaults: defaults)
        let merged = LocalLyricsStore.payload(bvid: "BVX", cid: 45, defaults: defaults)
        precondition(merged?.lines.map { $0.time } == ["00:01.00"]
                     && merged?.translations.map { $0.text } == ["一", "二", "三"],
                     "a merge on an existing payload keeps the lyrics and replaces translations sorted by seconds")
        precondition(LocalLyricsStore.payload(bvid: "BVX", cid: 42, defaults: defaults)?.translations.map { $0.text } == ["一", "二", "三"],
                     "a merge touches only its own track")

        // remove 双键齐清 (payload + text 孪生), 邻键幸存。
        LocalLyricsStore.remove(bvid: "BVX", cid: 42, defaults: defaults)
        precondition(LocalLyricsStore.payload(bvid: "BVX", cid: 42, defaults: defaults) == nil
                     && LocalLyricsStore.text(bvid: "BVX", cid: 42, defaults: defaults) == nil,
                     "a remove clears both twins")
        precondition(LocalLyricsStore.payload(bvid: "BVX", cid: 45, defaults: defaults) != nil,
                     "a remove keeps the neighbouring track")
        LocalLyricsStore.removeAll(defaults: defaults)
        precondition(LocalLyricsStore.payload(bvid: "BVX", cid: 45, defaults: defaults) == nil
                     && LocalLyricsStore.text(bvid: "BVX", cid: 45, defaults: defaults) == nil,
                     "removeAll clears both stores")
    }

    /// feat 226 统计 CSV 导出: StatsCSV 纯函数面 (field 转义四形态——
    /// 逗号/引号翻倍/回车/换行, plain 与 CJK 与空串原样; document 表头
    /// 恒在/行序沿入参不重排/整行等值/转义行拼装/plays 数字直出)。
    static func statsCSVChecks() {
        precondition(StatsCSV.field("plain") == "plain",
                     "an ascii field passes through verbatim")
        precondition(StatsCSV.field("晴天") == "晴天",
                     "cjk needs no escaping and is not trimmed")
        precondition(StatsCSV.field("") == "",
                     "an empty field stays empty")
        precondition(StatsCSV.field("A,B") == "\"A,B\"",
                     "a comma wraps the field in quotes")
        precondition(StatsCSV.field("A\"B") == "\"A\"\"B\"",
                     "a quote wraps and doubles")
        precondition(StatsCSV.field("A,\"B") == "\"A,\"\"B\"",
                     "comma and quote compose in one pass")
        precondition(StatsCSV.field("A\nB") == "\"A\nB\"",
                     "a newline wraps and survives inside the quotes")
        precondition(StatsCSV.field("A\rB") == "\"A\rB\"",
                     "a carriage return wraps too")
        precondition(StatsCSV.header == "标题,艺人,播放次数,BV号",
                     "the header is the four-column contract")
        precondition(StatsCSV.document(rows: []) == StatsCSV.header,
                     "an empty row set still emits the header")
        precondition(
            StatsCSV.document(rows: [StatsCSV.Row(title: "T", artist: "A", plays: 2, bvid: "BV1")]) ==
                "标题,艺人,播放次数,BV号\nT,A,2,BV1",
            "one plain row joins all four columns in order")
        let ordered = StatsCSV.document(rows: [
            StatsCSV.Row(title: "T1", artist: "", plays: 27, bvid: "BV1"),
            StatsCSV.Row(title: "T2", artist: "", plays: 0, bvid: "BV2"),
            StatsCSV.Row(title: "T3", artist: "", plays: 1, bvid: "BV3"),
        ])
        precondition(ordered == "标题,艺人,播放次数,BV号\nT1,,27,BV1\nT2,,0,BV2\nT3,,1,BV3",
                     "rows keep input order and zero/two-digit plays render raw")
        precondition(
            StatsCSV.document(rows: [StatsCSV.Row(title: "曲,名", artist: "", plays: 3, bvid: "BVID1")]) ==
                "标题,艺人,播放次数,BV号\n\"曲,名\",,3,BVID1",
                "an escaping title quotes itself while bare columns stay unquoted")
    }

    /// feat 276 播放历史导出 CSV: HistoryCSV 纯函数面。表头四列契约、
    /// 空行集仍出表头、行序沿入参不重排 (recentBvids 的最近在前序由
    /// 调用方保证, 此处不重排)、epoch 秒 Int 直出 (数字列零时区歧义)、
    /// 逗号+引号标题包引号翻倍而裸列不引。
    static func historyCSVChecks() {
        precondition(HistoryCSV.header == "标题,艺人,最近播放,BV号",
                     "the header is the four-column history contract")
        precondition(HistoryCSV.document(rows: []) == HistoryCSV.header,
                     "an empty row set still emits the header")
        precondition(
            HistoryCSV.document(rows: [HistoryCSV.Row(title: "T", artist: "A", lastPlayed: 1, bvid: "BV1")]) ==
                "标题,艺人,最近播放,BV号\nT,A,1,BV1",
            "one plain row joins all four columns with the epoch seconds raw")
        let ordered = HistoryCSV.document(rows: [
            HistoryCSV.Row(title: "T1", artist: "", lastPlayed: 900, bvid: "BV1"),
            HistoryCSV.Row(title: "T2", artist: "", lastPlayed: 60, bvid: "BV2"),
        ])
        precondition(ordered == "标题,艺人,最近播放,BV号\nT1,,900,BV1\nT2,,60,BV2",
                     "rows keep input order — recency ordering belongs to the caller")
        precondition(
            HistoryCSV.document(rows: [HistoryCSV.Row(title: "hist,276\"two\"", artist: "", lastPlayed: 2, bvid: "BV2")]) ==
                "标题,艺人,最近播放,BV号\n\"hist,276\"\"two\"\"\",,2,BV2",
                "a comma-and-quote title quotes and doubles while bare columns stay unquoted")
    }

    /// feat 227 收听时段热力图: 24 格小时直方图与最常听时段。注入固定
    /// UTC 日历钉死小时边界(与 activeDays 钉测同样板), 空历史是全零网
    /// 格且峰位缺席, 并列峰取最早小时。
    static func hourHistogramChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func at(_ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: hour))!.timeIntervalSince1970
        }
        let bins = ListenStats.hourHistogram(history: ["a": at(9), "b": at(9), "c": at(23)], calendar: calendar)
        precondition(bins.count == 24, "the histogram is always a full 24-bin grid")
        precondition(bins[9] == 2 && bins[23] == 1, "entries land in their own hour and count together")
        precondition(bins[0] == 0 && bins[8] == 0 && bins[10] == 0 && bins[22] == 0, "untouched hours stay zero")
        precondition(ListenStats.peakHour(bins) == 9, "the heaviest hour is the peak")
        let tied = ListenStats.hourHistogram(history: ["a": at(5), "b": at(15)], calendar: calendar)
        precondition(tied[5] == 1 && tied[15] == 1, "both tied hours count once")
        precondition(ListenStats.peakHour(tied) == 5, "equal peaks break to the earliest hour")
        let empty = ListenStats.hourHistogram(history: [:], calendar: calendar)
        precondition(empty.allSatisfy({ $0 == 0 }), "an empty history is an all-zero grid")
        precondition(ListenStats.peakHour(empty) == nil, "an all-zero grid names no peak")
        let extremes = ListenStats.hourHistogram(history: ["a": at(0), "b": at(23)], calendar: calendar)
        precondition(extremes[0] == 1 && extremes[23] == 1, "midnight and 23:00 both land without spilling")
    }

    /// feat 228 收听趋势: 14 日竖条与连听天数。注入固定 UTC 日历与
    /// today 钉死窗口边界 (与 hourHistogram 同样板, 不吃当前时刻漂移):
    /// 恰好 7 天前的旧条目落在窗外, 今天 0 点恰好落在末位。
    static func dayTrendChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func day(_ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: hour))!.timeIntervalSince1970
        }
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 12))!
        let trend = ListenStats.dayTrend(
            history: ["a": day(16, 10), "b": day(16, 21), "c": day(15, 9), "d": day(9, 7)],
            today: today, days: 7, calendar: calendar)
        precondition(trend.count == 7, "the trend is a full 7-day grid")
        precondition(trend[5] == 1 && trend[6] == 2, "yesterday and today land in their own trailing bins")
        precondition(trend[0] == 0 && trend[4] == 0, "untouched days stay zero")
        precondition(ListenStats.dayTrend(history: [:], today: today, days: 7, calendar: calendar).allSatisfy({ $0 == 0 }),
                     "an empty history is an all-zero grid")
        precondition(ListenStats.dayTrend(history: ["a": day(16, 1)], today: today, days: 0, calendar: calendar).isEmpty,
                     "a non-positive window is empty")
        precondition(
            ListenStats.dayTrend(history: ["a": day(9, 23), "b": day(16, 0)], today: today, days: 7, calendar: calendar) == [0, 0, 0, 0, 0, 0, 1],
            "23:00 seven days back still falls outside; midnight today lands in the last bin")
        // 连听: 严格含今天语义——今天缺播即 0, 断链停在最近缺口前。
        precondition(ListenStats.streakDays(history: ["a": day(16, 10), "b": day(15, 10), "c": day(14, 10)], today: today, calendar: calendar) == 3,
                     "today plus the two prior days is a three-day streak")
        precondition(ListenStats.streakDays(history: ["a": day(16, 10), "b": day(15, 10)], today: today, calendar: calendar) == 2,
                     "a gap ends the streak at yesterday")
        precondition(ListenStats.streakDays(history: ["a": day(15, 10), "b": day(14, 10)], today: today, calendar: calendar) == 0,
                     "no play today means a zero streak even if yesterday played")
        precondition(ListenStats.streakDays(history: ["a": day(16, 0), "b": day(16, 23)], today: today, calendar: calendar) == 1,
                     "two entries on the same day count once and streak exactly one day")
    }

    static func weekdayHistogramChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func day(_ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: hour))!.timeIntervalSince1970
        }
        // 2026-12-16 is a Wednesday (weekday 4 → Monday-anchored bin 2),
        // 12-15 Tuesday → 1, 12-14 Monday → 0, 12-13 Sunday → 6.
        precondition(ListenStats.weekdayHistogram(history: [:], calendar: calendar).allSatisfy({ $0 == 0 }),
                     "an empty history is an all-zero histogram")
        var bins = ListenStats.weekdayHistogram(history: ["a": day(16, 10), "b": day(16, 23)], calendar: calendar)
        precondition(bins[2] == 2 && bins.reduce(0, +) == 2, "both Wednesday entries aggregate into bin 2 regardless of hour")
        bins = ListenStats.weekdayHistogram(
            history: ["mon": day(14, 8), "tue": day(15, 9), "sun": day(13, 20)], calendar: calendar)
        precondition(bins == [1, 1, 0, 0, 0, 0, 1], "Monday anchors bin 0 and Sunday wraps into bin 6")
        precondition(ListenStats.peakWeekday([0, 0, 0, 0, 0, 0, 0]) == nil,
                     "an all-zero histogram names no weekday")
        precondition(ListenStats.peakWeekday(bins) == 0,
                     "a tie between Monday and Sunday takes the earliest bin")
        precondition(ListenStats.peakWeekday([0, 0, 3, 0, 0, 0, 2]) == 2,
                     "the heaviest weekday wins the headline")
        // hour independence: 23:59 与 00:01 同日同格——直方图按星期定格,
        // 不按时钟; 两枚跨午夜晨昏仍聚同一格。
        bins = ListenStats.weekdayHistogram(history: ["late": day(16, 23), "early": day(16, 0)], calendar: calendar)
        precondition(bins[2] == 2 && bins.reduce(0, +) == 2, "midnight and midnight-near plays on one day share the same bin")
    }

    static func monthTrendChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func month(_ y: Int, _ m: Int, _ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!.timeIntervalSince1970
        }
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 12))!
        // 12 格: 最后一格锚定 2026-12, 格 0 = 2026-01, 年界自然回卷。
        var bins = ListenStats.monthTrend(history: [:], today: today, months: 12, calendar: calendar)
        precondition(bins.count == 12 && bins.allSatisfy({ $0 == 0 }), "an empty history is an all-zero 12-month grid")
        bins = ListenStats.monthTrend(
            history: ["a": month(2026, 12, 16, 10), "b": month(2026, 12, 3, 23)], today: today, months: 12, calendar: calendar)
        precondition(bins[11] == 2 && bins.reduce(0, +) == 2, "two December entries aggregate into the trailing bin regardless of hour")
        bins = ListenStats.monthTrend(
            history: ["a": month(2026, 12, 16, 9), "b": month(2026, 11, 10, 21)], today: today, months: 12, calendar: calendar)
        precondition(bins[10] == 1 && bins[11] == 1 && bins.reduce(0, +) == 2, "November lands in bin 10 and December in bin 11")
        precondition(
            ListenStats.monthTrend(history: ["old": month(2026, 1, 5, 8)], today: today, months: 12, calendar: calendar)
                == [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            "January 2026 anchors the first bin")
        precondition(
            ListenStats.monthTrend(history: ["stale": month(2025, 12, 20, 8)], today: today, months: 12, calendar: calendar)
                .allSatisfy({ $0 == 0 }),
            "December 2025 sits one month before the window and is truncated")
        // 月界: 11-30 23:59 与 12-01 00:01 各归各月, 不被时钟漂移拖走。
        bins = ListenStats.monthTrend(
            history: ["edge": month(2026, 11, 30, 23), "next": month(2026, 12, 1, 0)], today: today, months: 12, calendar: calendar)
        precondition(bins[10] == 1 && bins[11] == 1, "November 30 and December 1 stay in their own months")
        precondition(ListenStats.monthTrend(history: ["a": month(2026, 12, 1, 0)], today: today, months: 0, calendar: calendar).isEmpty,
                     "a non-positive window is empty")
        precondition(ListenStats.peakMonth([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) == nil,
                     "an all-zero trend names no month")
        bins = ListenStats.monthTrend(
            history: ["a": month(2026, 12, 2, 8), "b": month(2026, 7, 15, 9), "c": month(2026, 7, 20, 10)],
            today: today, months: 12, calendar: calendar)
        precondition(bins[6] == 2 && bins[11] == 1, "July outcounts December")
        precondition(ListenStats.peakMonth(bins) == 6, "the heaviest month wins the headline")
        precondition(ListenStats.peakMonth([0, 2, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0]) == 1,
                     "a tie takes the earliest bin")
    }

    static func recordsChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func stamp(_ y: Int, _ m: Int, _ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!.timeIntervalSince1970
        }
        // 空集: 双纪录全 nil。
        precondition(ListenStats.busiestDay(history: [:], calendar: calendar) == nil,
                     "an empty history names no busiest day")
        precondition(ListenStats.busiestMonth(history: [:], calendar: calendar) == nil,
                     "an empty history names no busiest month")
        // 单条目: 日与月各计数 1, 落格都是该条目的自然日/月。
        let day = ListenStats.busiestDay(history: ["a": stamp(2026, 12, 16, 9)], calendar: calendar)!
        precondition(
            calendar.isDate(day.day, inSameDayAs: calendar.date(from: DateComponents(year: 2026, month: 12, day: 16))!),
            "a single entry anchors its own day")
        precondition(day.count == 1, "a single entry counts one play on the day record")
        let month = ListenStats.busiestMonth(history: ["a": stamp(2026, 12, 16, 9)], calendar: calendar)!
        precondition(month.count == 1 && calendar.component(.month, from: month.monthStart) == 12,
                     "a single entry anchors its own month")
        // 同日不同时刻聚合: 09 时与 23 时仍同一天。
        let day2 = ListenStats.busiestDay(history: ["a": stamp(2026, 12, 16, 9), "b": stamp(2026, 12, 16, 23)], calendar: calendar)!
        precondition(day2.count == 2, "midnight and midnight-near plays aggregate into the same day record")
        // 跨日分布: 峰值日胜出, 另一天只计数 1。
        let day3 = ListenStats.busiestDay(
            history: ["a": stamp(2026, 12, 16, 10), "b": stamp(2026, 12, 16, 11), "c": stamp(2026, 12, 15, 8)],
            calendar: calendar)!
        precondition(day3.count == 2 && calendar.isDate(day3.day, inSameDayAs: calendar.date(from: DateComponents(year: 2026, month: 12, day: 16))!),
                     "the heavier day wins the day record")
        // 并列取最早日: 12-15 与 12-16 各一枚 → 取 12-15。
        let day4 = ListenStats.busiestDay(history: ["a": stamp(2026, 12, 16, 8), "b": stamp(2026, 12, 15, 9)], calendar: calendar)!
        precondition(day4.count == 1 && calendar.isDate(day4.day, inSameDayAs: calendar.date(from: DateComponents(year: 2026, month: 12, day: 15))!),
                     "a day tie takes the earliest day")
        // 月界: 11-30 23 时与 12-01 0 时各归各月; 月并列取最早。
        let month2 = ListenStats.busiestMonth(
            history: ["a": stamp(2026, 11, 30, 23), "b": stamp(2026, 12, 1, 0)], calendar: calendar)!
        precondition(month2.count == 1, "November 30 and December 1 stay in their own months")
        precondition(calendar.component(.month, from: month2.monthStart) == 11, "a month tie takes the earliest month")
        // 无窗口截断: 100 天前的条目照样参与纪录——这是 231 与 228/230
        // 的分水岭 (trend 家族只看今天往前, 纪录扫整段 history)。
        let old = ListenStats.busiestDay(
            history: ["a": stamp(2026, 8, 5, 10), "b": stamp(2026, 8, 5, 22), "c": stamp(2026, 12, 16, 9)],
            calendar: calendar)!
        precondition(old.count == 2 && calendar.isDate(old.day, inSameDayAs: calendar.date(from: DateComponents(year: 2026, month: 8, day: 5))!),
                     "an August day outcounts today — the record scans the full history, no window")
        let oldMonth = ListenStats.busiestMonth(
            history: ["a": stamp(2026, 8, 5, 10), "b": stamp(2026, 8, 20, 22), "c": stamp(2026, 12, 16, 9)],
            calendar: calendar)!
        precondition(oldMonth.count == 2 && calendar.component(.month, from: oldMonth.monthStart) == 8,
                     "an August month outcounts December across a four-month span")
        // 跨年: 去年 12 月不与今年 12 月聚格。
        let crossYear = ListenStats.busiestMonth(
            history: ["a": stamp(2025, 12, 20, 9), "b": stamp(2026, 12, 16, 10)], calendar: calendar)!
        precondition(crossYear.count == 1, "last December and this December are separate month buckets")
    }

    /// feat 232 收听概览: uniqueTracks 曲种数 / listeningDays 收听天数跨度
    /// / dailyAverage 日均播放三面钉测。
    static func overviewChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func stamp(_ y: Int, _ m: Int, _ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!.timeIntervalSince1970
        }
        // uniqueTracks: 空集 0 / 0 计数键不算种 / 键数即种数, 与量级无关。
        precondition(ListenStats.uniqueTracks([:]) == 0, "an empty tally names no track kinds")
        precondition(ListenStats.uniqueTracks(["a": 0]) == 0, "a zero-count key is not a track kind")
        precondition(ListenStats.uniqueTracks(["a": 7, "b": 1]) == 2, "two keyed tracks are two kinds regardless of magnitude")
        // listeningDays: 空集 nil / 只听今天 1 天 / 首条 5 天前跨度 6(两端含)。
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 9))!
        precondition(ListenStats.listeningDays(history: [:], today: today, calendar: calendar) == nil,
                     "an empty history names no listening span")
        precondition(ListenStats.listeningDays(history: ["a": stamp(2026, 12, 16, 23)], today: today, calendar: calendar) == 1,
                     "listening only today is a one-day span")
        precondition(ListenStats.listeningDays(history: ["a": stamp(2026, 12, 11, 8)], today: today, calendar: calendar) == 6,
                     "a five-days-ago first play spans six calendar days inclusive")
        // 中间断档不截断: 首条 3 天前, 14/15 两天没听, 跨度仍 4——与
        // streakDays 断档即止相对。
        precondition(ListenStats.listeningDays(history: ["a": stamp(2026, 12, 16, 8), "b": stamp(2026, 12, 13, 22)], today: today, calendar: calendar) == 4,
                     "a gap in the middle does not cut the span short")
        // dailyAverage: days 0 归 0 / 7÷2 向下取整 3 / 8÷2 恰 4。
        precondition(ListenStats.dailyAverage(total: 7, days: 0) == 0, "no listening days averages to zero")
        precondition(ListenStats.dailyAverage(total: 7, days: 2) == 3, "a fractional daily average floors")
        precondition(ListenStats.dailyAverage(total: 8, days: 2) == 4, "an even split averages exactly")
        // 三面联动: 今天+昨天各一枚 → 跨度 2, 两种 3 次, 日均 1。
        let span = ListenStats.listeningDays(history: ["a": stamp(2026, 12, 16, 9), "b": stamp(2026, 12, 15, 10)], today: today, calendar: calendar)!
        precondition(span == 2 && ListenStats.uniqueTracks(["a": 2, "b": 1]) == 2
                     && ListenStats.dailyAverage(total: 3, days: span) == 1,
                     "two days, two kinds and three plays average to one play a day")
    }

    static func firstListenChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func stamp(_ y: Int, _ m: Int, _ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!.timeIntervalSince1970
        }
        func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d))!
        }
        // 空集 nil / 单枚返回该自然日(深夜 23 时仍落当日)。
        precondition(ListenStats.firstListen(history: [:], calendar: calendar) == nil,
                     "an empty history names no first listen")
        precondition(ListenStats.firstListen(history: ["a": stamp(2026, 12, 16, 23)], calendar: calendar) == day(2026, 12, 16),
                     "a lone entry names its own calendar day")
        // 多键取最早戳 / 两键同日并列同格。
        precondition(ListenStats.firstListen(history: ["a": stamp(2026, 12, 16, 9), "b": stamp(2026, 12, 12, 21)], calendar: calendar) == day(2026, 12, 12),
                     "the earliest entry across keys names the first listen")
        precondition(ListenStats.firstListen(history: ["a": stamp(2026, 12, 14, 8), "b": stamp(2026, 12, 14, 22)], calendar: calendar) == day(2026, 12, 14),
                     "two entries on one day collapse to that same day")
        // 日界: 16 日 0 时 vs 15 日 23 时取 15——startOfDay 钉死边界。
        precondition(ListenStats.firstListen(history: ["a": stamp(2026, 12, 16, 0), "b": stamp(2026, 12, 15, 23)], calendar: calendar) == day(2026, 12, 15),
                     "a stamp one hour before midnight wins the boundary day")
    }

    static func lastListenChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func stamp(_ y: Int, _ m: Int, _ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!.timeIntervalSince1970
        }
        func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d))!
        }
        // 空集 nil / 单枚返回该自然日(深夜 23 时仍落当日)。
        precondition(ListenStats.lastListen(history: [:], calendar: calendar) == nil,
                     "an empty history names no last listen")
        precondition(ListenStats.lastListen(history: ["a": stamp(2026, 12, 16, 23)], calendar: calendar) == day(2026, 12, 16),
                     "a lone entry names its own calendar day")
        // 多键取最晚戳 / 两键同日并列同格。
        precondition(ListenStats.lastListen(history: ["a": stamp(2026, 12, 16, 9), "b": stamp(2026, 12, 12, 21)], calendar: calendar) == day(2026, 12, 16),
                     "the latest entry across keys names the last listen")
        precondition(ListenStats.lastListen(history: ["a": stamp(2026, 12, 14, 8), "b": stamp(2026, 12, 14, 22)], calendar: calendar) == day(2026, 12, 14),
                     "two entries on one day collapse to that same day")
        // 日界: 15 日 23 时 vs 16 日 0 时取 16——startOfDay 钉死边界
        // (firstListen 的镜像, 同一历史方向相反)。
        precondition(ListenStats.lastListen(history: ["a": stamp(2026, 12, 15, 23), "b": stamp(2026, 12, 16, 0)], calendar: calendar) == day(2026, 12, 16),
                     "a stamp just after midnight wins the boundary day")
        // 与 firstListen 同源不粘连: 三日历史里一个取最早一个取最晚。
        let spread = ["a": stamp(2026, 12, 10, 9), "b": stamp(2026, 12, 12, 21), "c": stamp(2026, 12, 14, 8)]
        precondition(ListenStats.lastListen(history: spread, calendar: calendar) == day(2026, 12, 14)
                     && ListenStats.firstListen(history: spread, calendar: calendar) == day(2026, 12, 10),
                     "first and last listen read opposite ends of one history")
    }

    static func longestGapChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func stamp(_ y: Int, _ m: Int, _ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!.timeIntervalSince1970
        }
        func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d))!
        }
        let today = day(2026, 12, 16)
        // 空集 nil / 单枚今天=零空窗(今天有收听, 无零日段)。
        precondition(ListenStats.longestGapDays(history: [:], today: today, calendar: calendar) == nil,
                     "an empty history names no gap")
        precondition(ListenStats.longestGapDays(history: ["a": stamp(2026, 12, 16, 9)], today: today, calendar: calendar) == 0,
                     "listening today closes every gap")
        // 单枚 5 天前: 尾段吃满 5 天(11→16 的零日段)。
        precondition(ListenStats.longestGapDays(history: ["a": stamp(2026, 12, 11, 21)], today: today, calendar: calendar) == 5,
                     "a lone past entry leaves the whole trailing run to today")
        // 中段断档: 13 与 16 之间隔 2 天零段(14/15), 今天有收听尾段 0。
        precondition(ListenStats.longestGapDays(history: ["a": stamp(2026, 12, 13, 9), "b": stamp(2026, 12, 16, 10)], today: today, calendar: calendar) == 2,
                     "an interior hole between two listen days counts its empty days")
        // 尾段长于中段: 8 与 10 收听, 今天 16 无收听 → 尾段 6 压过中段 1。
        precondition(ListenStats.longestGapDays(history: ["a": stamp(2026, 12, 8, 9), "b": stamp(2026, 12, 10, 21)], today: today, calendar: calendar) == 6,
                     "the trailing run past the last listen outruns a shorter interior hole")
        // 多段取最长: 6/7/9/12/16 的间隔零段 0/1/2/3 → 3。
        let scattered = ["a": stamp(2026, 12, 16, 9), "b": stamp(2026, 12, 12, 21), "c": stamp(2026, 12, 9, 8),
                         "d": stamp(2026, 12, 7, 22), "e": stamp(2026, 12, 6, 9)]
        precondition(ListenStats.longestGapDays(history: scattered, today: today, calendar: calendar) == 3,
                     "the longest of several holes wins")
        // 与 streakDays 同源不粘连: 同一历史 streak 数连续有播放段(1),
        // longestGap 数连续无播放段(3), 各归各的。
        precondition(ListenStats.streakDays(history: scattered, today: today, calendar: calendar) == 1
                     && ListenStats.longestGapDays(history: scattered, today: today, calendar: calendar) == 3,
                     "streak and longest gap read opposite runs of one history")
        // 日界: 15 日 23 时与 16 日 0 时两枚 startOfDay 相邻, 间隔-1=0。
        precondition(ListenStats.longestGapDays(history: ["a": stamp(2026, 12, 15, 23), "b": stamp(2026, 12, 16, 0)], today: today, calendar: calendar) == 0,
                     "stamps on adjacent calendar days leave no empty day between")
    }

    static func longestStreakChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        func stamp(_ y: Int, _ m: Int, _ d: Int, _ hour: Int) -> Double {
            calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!.timeIntervalSince1970
        }
        func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
            calendar.date(from: DateComponents(year: y, month: m, day: d))!
        }
        let today = day(2026, 12, 16)
        // 空集 nil / 单枚=连听 1 (无零日段可数, 有播放日即一段)。
        precondition(ListenStats.longestStreakDays(history: [:], calendar: calendar) == nil,
                     "an empty history names no streak")
        precondition(ListenStats.longestStreakDays(history: ["a": stamp(2026, 12, 16, 9)], calendar: calendar) == 1,
                     "a lone listen day is a one-day streak")
        // 单枚 5 天前仍是 1——历史极值不吃 today (镜像 237 尾段空窗 5)。
        precondition(ListenStats.longestStreakDays(history: ["a": stamp(2026, 12, 11, 21)], calendar: calendar) == 1,
                     "an old lone entry keeps its one-day streak regardless of today")
        // 相邻两天连听 = 2。
        precondition(ListenStats.longestStreakDays(history: ["a": stamp(2026, 12, 11, 9), "b": stamp(2026, 12, 12, 21)], calendar: calendar) == 2,
                     "two adjacent listen days join into one streak")
        // 中段断档各孤立: 13 与 16 相隔两天零段, 两侧都只有 1。
        precondition(ListenStats.longestStreakDays(history: ["a": stamp(2026, 12, 13, 9), "b": stamp(2026, 12, 16, 10)], calendar: calendar) == 1,
                     "a hole between two listen days splits both streaks to one")
        // 长连续段取最长: 8-12 五连 = 5, 16 孤立 1。
        let long = ["a": stamp(2026, 12, 8, 9), "b": stamp(2026, 12, 9, 21), "c": stamp(2026, 12, 10, 8),
                    "d": stamp(2026, 12, 11, 22), "e": stamp(2026, 12, 12, 9), "f": stamp(2026, 12, 16, 10)]
        precondition(ListenStats.longestStreakDays(history: long, calendar: calendar) == 5,
                     "the longest consecutive run wins")
        // 同史与 longestGap 互为镜像不粘连: 6/7/9/12/16 的连听段 2,
        // 空窗段 3, 各归各的。
        let scattered = ["a": stamp(2026, 12, 16, 9), "b": stamp(2026, 12, 12, 21), "c": stamp(2026, 12, 9, 8),
                         "d": stamp(2026, 12, 7, 22), "e": stamp(2026, 12, 6, 9)]
        precondition(ListenStats.longestStreakDays(history: scattered, calendar: calendar) == 2
                     && ListenStats.longestGapDays(history: scattered, today: today, calendar: calendar) == 3,
                     "longest streak and longest gap read opposite runs of one history")
        // 同日多枚 (不同 bvid) 去重成一天, 仍单日 1。
        precondition(ListenStats.longestStreakDays(history: ["a": stamp(2026, 12, 15, 9), "b": stamp(2026, 12, 15, 22)], calendar: calendar) == 1,
                     "multiple listens on one day collapse into a single day")
        // 日界: 15 日 23 时与 16 日 0 时相邻两日 = 连听 2。
        precondition(ListenStats.longestStreakDays(history: ["a": stamp(2026, 12, 15, 23), "b": stamp(2026, 12, 16, 0)], calendar: calendar) == 2,
                     "stamps on adjacent calendar days join the streak")
    }

    static func cachedAudioCidsChecks() {
        func entry(_ name: String) -> StreamCache.Entry {
            StreamCache.Entry(name: name, size: 10, modified: .distantPast)
        }
        let entries = ["A-12.audio", "A-27.audio", "A-29.video", "B-3.audio", "C-invalid.audio", "bogus.audio"]
        precondition(StreamCache.cachedAudioCids(from: entries.map(entry)) == ["A": [12, 27], "B": [3]])
        precondition(StreamCache.cachedAudioCids(from: []).isEmpty)

        // Downloads management: the filename parser inverts fileURL, and
        // the grouped summaries merge a track's files into one row sized
        // by combined bytes, heaviest first with deterministic ties.
        let audio = StreamCache.parsed("BV1d6Et6WE8E-42.audio")
        precondition(audio?.bvid == "BV1d6Et6WE8E" && audio?.cid == 42 && audio?.kind == "audio", "the parser inverts the cache filename")
        precondition(StreamCache.parsed("notes.txt") == nil, "a foreign file parses to nothing")
        precondition(StreamCache.parsed("BV1d6Et6WE8E-abc.audio") == nil, "a non-numeric cid parses to nothing")
        precondition(StreamCache.parsed("-42.audio") == nil, "an empty bvid parses to nothing")
        func sized(_ name: String, _ size: Int) -> StreamCache.Entry {
            StreamCache.Entry(name: name, size: size, modified: .distantPast)
        }
        let grouped = StreamCache.groupedSummaries([
            sized("BV11113zgENH-7.audio", 100),
            sized("BV1d6Et6WE8E-42.audio", 300),
            sized("BV1d6Et6WE8E-42.video", 500),
            sized("BV1d6Et6WE8E-43.audio", 150),
            sized("notes.txt", 9_999),
        ])
        precondition(grouped.count == 3, "foreign files carry no row")
        precondition(grouped[0].id.cid == 42 && grouped[0].bytes == 800, "the heaviest part leads with merged bytes")
        precondition(grouped[1].id.bvid == grouped[0].id.bvid && grouped[1].id.cid == 43, "parts of the same video stay separate")
        precondition(grouped[2].id.bvid == "BV11113zgENH" && grouped[2].bytes == 100, "lighter tracks follow")
        precondition(StreamCache.groupedSummaries([]).isEmpty, "an empty cache lists nothing")

        // Precache network gate: an offline link always parks the pass,
        // an unmetered link always runs it, and the Wi-Fi-only policy
        // blocks exactly the metered spellings.
        precondition(StreamCache.precacheAllowed(isExpensive: false, isConstrained: false, isAvailable: false, wifiOnly: false) == false, "no network, no precache, ever")
        precondition(StreamCache.precacheAllowed(isExpensive: true, isConstrained: false, isAvailable: true, wifiOnly: false) == true, "with the policy off, even a metered link runs the pass")
        precondition(StreamCache.precacheAllowed(isExpensive: true, isConstrained: false, isAvailable: true, wifiOnly: true) == false, "an expensive link parks under Wi-Fi-only")
        precondition(StreamCache.precacheAllowed(isExpensive: false, isConstrained: true, isAvailable: true, wifiOnly: true) == false, "a constrained link parks under Wi-Fi-only")
        precondition(StreamCache.precacheAllowed(isExpensive: false, isConstrained: false, isAvailable: true, wifiOnly: true) == true, "a cheap satisfied link runs under Wi-Fi-only")

        // The policy round-trips through defaults and reads false fresh.
        let suite = "coretest.precache.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPrecacheStore.wifiOnly(defaults: defaults) == false, "the policy starts off")
        LocalPrecacheStore.save(wifiOnly: true, defaults: defaults)
        precondition(LocalPrecacheStore.wifiOnly(defaults: defaults) == true, "the policy round-trips")
    }

    /// Track release form (TrackVersion): raw spelling → pill label, the
    /// nil-for-unknown contract, the remote payload's version passthrough,
    /// and the queue cache reading pre-badge snapshots as no badge.
    static func trackVersionChecks() {
        precondition(TrackVersion(raw: "mv")?.label == "官方MV", "mv labels itself")
        precondition(TrackVersion(raw: "cover")?.label == "翻唱")
        precondition(TrackVersion(raw: "live")?.label == "现场")
        precondition(TrackVersion(raw: "remix")?.label == "DJ版")
        precondition(TrackVersion(raw: "") == nil, "empty renders no badge")
        precondition(TrackVersion(raw: "instrumental") == nil, "unknown spellings render no badge")
        precondition(TrackVersion(raw: nil) == nil)

        let data = try! JSONEncoder().encode(DemoTrack.bilibiliSample)
        let restored = try! JSONDecoder().decode(DemoTrack.self, from: data)
        precondition(restored.version == "remix", "the cache round-trips the release form")
    }

    /// Play history (LocalPlayHistory): re-recording a bvid bumps it back
    /// to the top without duplicating, ordering is most-recent-first, the
    /// store survives in the injected defaults suite, and legacy Int
    /// entries read through the defensive decode.
    static func playHistoryChecks() {
        let suite = "coretest.history.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlayHistory.recentBvids(defaults: defaults).isEmpty, "fresh history is empty")
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 100), defaults: defaults)
        LocalPlayHistory.record(bvid: "BV11113zgENH", at: Date(timeIntervalSince1970: 200), defaults: defaults)
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 300), defaults: defaults)
        let order = LocalPlayHistory.recentBvids(defaults: defaults)
        precondition(order == ["BV1d6Et6WE8E", "BV11113zgENH"], "the newest play leads and replays do not duplicate")
        LocalPlayHistory.record(bvid: "BV11113zgENH", at: Date(timeIntervalSince1970: 400), defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV11113zgENH", "BV1d6Et6WE8E"], "a newer play reorders")
        let legacy: [String: Any] = ["legacy": 5, "BV1d6Et6WE8E": 400.0]
        defaults.set(legacy, forKey: LocalPlayHistory.storageKey)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1d6Et6WE8E", "legacy"], "legacy integer entries decode too")
        LocalPlayHistory.clearAll(defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults).isEmpty, "clearing history empties the store")
        // Clearing leaves the storage sane: a fresh record starts over.
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 500), defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1d6Et6WE8E"], "history records again after a clear")
    }

    /// Single-entry history removal (YouTube Music's per-row 删除): the
    /// pure form drops only the named bvid and is a no-op on an absent
    /// key, the store form writes back through the same channel and skips
    /// the write entirely when the key is already gone, and the surviving
    /// entries' timestamps stay untouched so bucket boundaries hold.
    static func playHistoryRemoveChecks() {
        // Pure form: exact drop, absent-key no-op, and the surviving clock.
        let entries = ["BV1d6Et6WE8E": 300.0, "BV11113zgENH": 200.0, "BV1GtW7pLDs2": 100.0]
        let dropped = LocalPlayHistory.removing(["BV11113zgENH"], from: entries)
        precondition(dropped == ["BV1d6Et6WE8E": 300.0, "BV1GtW7pLDs2": 100.0], "the named entry leaves and the others keep their clock")
        precondition(LocalPlayHistory.removing(["BV1absent"], from: entries) == entries, "an absent key returns the map unchanged")
        precondition(dropped["BV11113zgENH"] == nil, "the dropped key is really gone")
        // Store form: remove one of three, order survives, absent key writes nothing.
        let suite = "coretest.historyremove.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 300), defaults: defaults)
        LocalPlayHistory.record(bvid: "BV11113zgENH", at: Date(timeIntervalSince1970: 200), defaults: defaults)
        LocalPlayHistory.record(bvid: "BV1GtW7pLDs2", at: Date(timeIntervalSince1970: 100), defaults: defaults)
        LocalPlayHistory.remove(bvids: ["BV11113zgENH"], defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1d6Et6WE8E", "BV1GtW7pLDs2"], "the store keeps most-recent-first after a single removal")
        LocalPlayHistory.remove(bvids: ["BV1d6Et6WE8E"], defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1GtW7pLDs2"], "removing the first entry keeps the remaining history")
        LocalPlayHistory.remove(bvids: ["BV1absent"], defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1GtW7pLDs2"], "removing an absent key changes nothing")
        // Batch form: two ids drop in one pass and the survivor keeps its clock.
        precondition(LocalPlayHistory.removing(["BV1d6Et6WE8E", "BV11113zgENH"], from: entries)
                     == ["BV1GtW7pLDs2": 100.0], "a batch removal takes both rows in one pass")
        precondition(LocalPlayHistory.removing([], from: entries) == entries, "an empty selection is a no-op")
        // Partial hit: only ids actually present in history may authorize
        // dropping their metadata snapshots; an absent companion must not.
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 300), title: "Tx", defaults: defaults)
        LocalPlayHistory.record(bvid: "BV1GtW7pLDs2", at: Date(timeIntervalSince1970: 100), title: "Tz", defaults: defaults)
        // An orphaned snapshot (title row with no history entry) may not be
        // authorized away by a removal that never matched history.
        defaults.set(["BV1absent": "Torphan", "BV1GtW7pLDs2": "Tz"], forKey: LocalPlayHistory.titlesKey)
        LocalPlayHistory.remove(bvids: ["BV1d6Et6WE8E", "BV1absent"], defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1GtW7pLDs2"], "a partial-hit selection drops only the real entry")
        let titles = defaults.object(forKey: LocalPlayHistory.titlesKey) as? [String: String] ?? [:]
        precondition(titles == ["BV1GtW7pLDs2": "Tz", "BV1absent": "Torphan"], "the absent companion cannot authorize unrelated metadata drops: \(titles)")
    }

    /// 播放历史删除撤销（feat 307, 251/303 歌单撤销族第三成员）：快照只
    /// 捕活行；纯合并按缺省键补写，窗口内重播过的新记录各列都不被旧快照
    /// 踩掉（门已把这类行挡在 pill 外，合并是店侧保险）；店态四表都补回；
    /// 门要求被删键全部缺席才亮，文案钉死。
    static func historyUndoChecks() {
        // Snapshot: only live rows produce entries, and all four tables ride along.
        let suite = "coretest.historyundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", cid: 7001, at: Date(timeIntervalSince1970: 300), title: "Tx", pic: "p1.jpg", defaults: defaults)
        LocalPlayHistory.record(bvid: "BV11113zgENH", at: Date(timeIntervalSince1970: 200), title: "Ty", defaults: defaults)
        let snaps = LocalPlayHistory.snapshots(for: ["BV1d6Et6WE8E", "BV11113zgENH", "BV1absent"], defaults: defaults)
        precondition(snaps.count == 2, "an absent key produces no snapshot")
        let snapA = snaps.first { $0.bvid == "BV1d6Et6WE8E" }
        precondition(snapA?.timestamp == 300.0 && snapA?.title == "Tx" && snapA?.pic == "p1.jpg" && snapA?.cid == 7001,
                     "a live row snapshots tally, title, cover and part id: \(String(describing: snapA))")
        precondition(snaps.contains { $0.bvid == "BV11113zgENH" && $0.timestamp == 200.0 && $0.title == "Ty" && $0.pic == nil && $0.cid == nil },
                     "a row recorded without extras snapshots nils, not invented values")
        // Pure merge: absent-only write-back. A replayed row keeps every
        // column of its newer record; an absent row restores its snapshot.
        let merged = LocalPlayHistory.restoring(snaps,
                                                into: ["BV1d6Et6WE8E": 900.0],
                                                titles: ["BV1d6Et6WE8E": "New"],
                                                pics: ["BV1d6Et6WE8E": "new.jpg"],
                                                parts: ["BV1d6Et6WE8E": 7002])
        precondition(merged.tally["BV1d6Et6WE8E"] == 900.0, "a replayed row keeps its newer clock")
        precondition(merged.titles["BV1d6Et6WE8E"] == "New", "a replayed row keeps its newer title")
        precondition(merged.pics["BV1d6Et6WE8E"] == "new.jpg", "a replayed row keeps its newer cover")
        precondition(merged.parts["BV1d6Et6WE8E"] == 7002, "a replayed row keeps its newer part id")
        precondition(merged.tally["BV11113zgENH"] == 200.0 && merged.titles["BV11113zgENH"] == "Ty",
                     "an absent row restores its snapshot clock and title")
        // Store form: capture, remove two rows plus an absent companion,
        // undo writes all four tables back with the survivor untouched.
        LocalPlayHistory.record(bvid: "BV1GtW7pLDs2", at: Date(timeIntervalSince1970: 100), defaults: defaults)
        let before = LocalPlayHistory.snapshots(for: ["BV1d6Et6WE8E", "BV11113zgENH", "BV1absent"], defaults: defaults)
        precondition(before.count == 2, "the capture still lists only live rows")
        LocalPlayHistory.remove(bvids: ["BV1d6Et6WE8E", "BV11113zgENH", "BV1absent"], defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1GtW7pLDs2"], "the removal empties two rows and skips the absent key")
        LocalPlayHistory.restore(before, defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1d6Et6WE8E", "BV11113zgENH", "BV1GtW7pLDs2"],
                     "the undo puts the deleted rows back most-recent-first")
        precondition(LocalPlayHistory.titleSnapshots(defaults: defaults)["BV1d6Et6WE8E"] == "Tx", "the undo restores the title")
        precondition(LocalPlayHistory.partSnapshots(defaults: defaults)["BV1d6Et6WE8E"] == 7001, "the undo restores the part id")
        precondition(LocalPlayHistory.partSnapshots(defaults: defaults)["BV11113zgENH"] == nil, "a row recorded without a cid restores no invented part")
        // The clear-all path arms the same undo: snapshot everything, wipe,
        // restore rebuilds the whole history.
        let whole = LocalPlayHistory.snapshots(for: Set(LocalPlayHistory.recentBvids(defaults: defaults)), defaults: defaults)
        LocalPlayHistory.clearAll(defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults).isEmpty, "the wipe empties the store")
        LocalPlayHistory.restore(whole, defaults: defaults)
        precondition(LocalPlayHistory.recentBvids(defaults: defaults) == ["BV1d6Et6WE8E", "BV11113zgENH", "BV1GtW7pLDs2"],
                     "the undo rebuilds the whole history from the clear")
        // Gate: the pill lights only once every removed key is absent from
        // the live tally; one still-live key keeps it dark.
        var live = LocalPlayHistory.all(defaults: defaults)
        precondition(PlaybackState.historyUndoOfferEligible(current: live, removed: ["BV1d6Et6WE8E", "BV11113zgENH"]) == false,
                     "a replayed key disarms the pill")
        LocalPlayHistory.remove(bvids: ["BV1d6Et6WE8E"], defaults: defaults)
        live = LocalPlayHistory.all(defaults: defaults)
        precondition(PlaybackState.historyUndoOfferEligible(current: live, removed: ["BV1d6Et6WE8E", "BV11113zgENH"]) == false,
                     "one still-live removed key keeps the pill dark")
        LocalPlayHistory.remove(bvids: ["BV11113zgENH"], defaults: defaults)
        live = LocalPlayHistory.all(defaults: defaults)
        precondition(PlaybackState.historyUndoOfferEligible(current: live, removed: ["BV1d6Et6WE8E", "BV11113zgENH"]) == true,
                     "the pill lights once every removed key is absent")
        precondition(PlaybackState.historyUndoOfferEligible(current: [:], removed: ["BV1d6Et6WE8E"]) == true, "an empty live table lights the pill")
        precondition(PlaybackState.historyUndoOfferEligible(current: live, removed: []) == true, "an empty selection vacuously lights the pill")
        precondition(PlaybackState.historyUndoMessage(count: 2) == "已删除 2 条播放记录", "the pill copy stays pinned")
    }

    /// 删除分组撤销（feat 310, 251/303/307/308/309 撤销族第六成员）：
    /// 折回语义——快照成员里活着的、当前未分组的才能归回被删分组（窗口
    /// 内被删的歌单没有行可绑, 窗口内被改归别组的留在新家, 最新事实优
    /// 先）; 门 = 被删组名仍缺席（窗口内重建同名分组即失效, 不亮条）;
    /// 文案钉死, 分组域说 个歌单。
    static func groupDeleteUndoChecks() {
        // Fold-back: deleted-in-window rows drop out, regrouped-in-window
        // rows keep their newer home, survivors return in snapshot order.
        let live: Set<String> = ["晴天", "七里香", "夜曲"]
        let current: [String: String] = ["七里香": "乙组"]
        let members = ["深海", "晴天", "七里香", "夜曲"]
        precondition(LocalPlaylistGroupStore.restorable(members, current: current, live: live) == ["晴天", "夜曲"],
                     "only the live and still-ungrouped members fold back, in snapshot order")
        precondition(LocalPlaylistGroupStore.restorable(members, current: [:], live: []) == [],
                     "no live rows means nothing folds back")
        precondition(LocalPlaylistGroupStore.restorable([], current: current, live: live) == [],
                     "an empty snapshot has nothing to restore")

        // Gate: a rebuilt same-name group is stale, an absent name lights.
        let groups: Set<String> = ["我的最爱"]
        precondition(PlaybackState.groupDeleteUndoOfferEligible(currentGroups: groups, deleted: "我的最爱") == false,
                     "a rebuilt same-name group disarms the restore")
        precondition(PlaybackState.groupDeleteUndoOfferEligible(currentGroups: groups, deleted: "旧分组") == true,
                     "the absent deleted name still lights the pill")

        // Store round trip on an isolated defaults suite: bind three
        // lists, capture the member snapshot, remove the group, then
        // window facts land (one regroup, one deletion) and the undo
        // folds the survivor back through the real store.
        let suite = "coretest.groupdeleteundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistGroupStore.names(defaults: defaults).isEmpty, "a fresh suite starts ungrouped")
        LocalPlaylistGroupStore.assign("晴天", to: "甲组", defaults: defaults)
        LocalPlaylistGroupStore.assign("七里香", to: "甲组", defaults: defaults)
        LocalPlaylistGroupStore.assign("夜曲", to: "甲组", defaults: defaults)
        let bindings = LocalPlaylistGroupStore.all(defaults: defaults)
        let snapshotMembers = bindings.filter { $0.value == "甲组" }.map(\.key).sorted()
        precondition(snapshotMembers == ["七里香", "夜曲", "晴天"], "the capture sees all three members")
        LocalPlaylistGroupStore.remove("甲组", defaults: defaults)
        precondition(LocalPlaylistGroupStore.names(defaults: defaults).isEmpty, "the remove unbinds every member")
        // Window facts: 七里香 regroups into 乙组, 夜曲 is deleted outright.
        LocalPlaylistGroupStore.assign("七里香", to: "乙组", defaults: defaults)
        let afterWindow = LocalPlaylistGroupStore.all(defaults: defaults)
        let liveNames: Set<String> = ["晴天", "七里香"]
        let restorable = LocalPlaylistGroupStore.restorable(snapshotMembers, current: afterWindow, live: liveNames)
        precondition(restorable == ["晴天"], "the regrouped and deleted rows stay out: \(restorable)")
        LocalPlaylistGroupStore.assign(restorable[0], to: "甲组", defaults: defaults)
        precondition(LocalPlaylistGroupStore.all(defaults: defaults) == ["晴天": "甲组", "七里香": "乙组"],
                     "the undo rebuilds the binding without stealing the regrouped row")
        precondition(snapshotMembers.count == 3, "the pill copy counts snapshot members")

        // Copy pinned.
        precondition(PlaybackState.groupDeleteUndoMessage(name: "甲组", count: 3) == "已删除分组「甲组」（3 个歌单）",
                     "the pill copy stays pinned")
    }

    /// 移出分组撤销（feat 346, 310 删除分组同域姊妹）：行动单行, 门 =
    /// 行的原分组仍现役（窗口内组被删/散 = 快照过期静默摘条）, 恢复走
    /// assignPlaylist 原路（行已在别组 = 新家保住不偷行）。文案钉死。
    static func groupUnassignUndoChecks() {
        // Gate: the pill lights only while the row's original group is
        // still live; a group deleted in the window silently disarms.
        let groups: Set<String> = ["甲组"]
        precondition(PlaybackState.groupUnassignUndoOfferEligible(currentGroups: groups, group: "甲组") == true,
                     "a still-live original group lights the pill")
        precondition(PlaybackState.groupUnassignUndoOfferEligible(currentGroups: groups, group: "旧组") == false,
                     "a group deleted in the window disarms the restore")

        // Store round trip on an isolated defaults suite: bind, unassign,
        // then undo folds the row back through the real store; a row that
        // regrouped in the window keeps its newer home.
        let suite = "coretest.groupunassignundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        LocalPlaylistGroupStore.assign("晴天", to: "甲组", defaults: defaults)
        LocalPlaylistGroupStore.unassign("晴天", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "晴天", defaults: defaults) == nil,
                     "the unassign drops the binding")
        LocalPlaylistGroupStore.assign("晴天", to: "甲组", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "晴天", defaults: defaults) == "甲组",
                     "the undo rebuilds the binding through the store")
        // Fold-back refusal: the row regrouped in the window keeps that home.
        LocalPlaylistGroupStore.assign("晴天", to: "乙组", defaults: defaults)
        let live = Set(["乙组"])
        precondition(LocalPlaylistGroupStore.group(for: "晴天", defaults: defaults) == "乙组" && live.contains("乙组"),
                     "the regrouped row keeps its newer home")

        // Copy pinned.
        precondition(PlaybackState.groupUnassignUndoMessage(name: "晴天", group: "甲组") == "已将「晴天」移出分组「甲组」",
                     "the pill copy stays pinned")
    }

    /// 清除搜索记录撤销（feat 309, 251/303/307/308 撤销族第五成员）：
    /// 合并语义——窗口内搜过的新词是最新事实站前排, 快照词只补当前缺席
    /// 的（窗口内重搜过的行已被当前表收编, 不重复不挪位）, 仍截 limit；
    /// 清的就是空表 = 无可撤销（调用侧 guard, 门退化为快照非空）, 文案钉死。
    static func searchClearUndoChecks() {
        // Merge onto an empty current table: the snapshot returns in order.
        precondition(LocalSearchHistory.restored(["旧一", "旧二"], onto: []) == ["旧一", "旧二"],
                     "the snapshot fills an empty table in its own order")
        // Window searches lead; snapshot terms fill what is absent.
        precondition(LocalSearchHistory.restored(["旧一", "旧二"], onto: ["新词"]) == ["新词", "旧一", "旧二"],
                     "window searches keep their newer standing, ahead of the snapshot")
        // A re-searched term stays where the window put it — no duplicate,
        // no reordering by the stale snapshot.
        precondition(LocalSearchHistory.restored(["旧一", "新词"], onto: ["新词", "旧二"]) == ["新词", "旧二", "旧一"],
                     "the re-searched term is owned by the current table, the snapshot only fills the gap")
        // The cap still binds: the merged list never exceeds the limit.
        let bigSnapshot = (1...10).map { "旧\($0)" }
        precondition(LocalSearchHistory.restored(bigSnapshot, onto: ["新词"]).count == LocalSearchHistory.limit,
                     "the merge respects the history cap")
        precondition(LocalSearchHistory.restored(bigSnapshot, onto: ["新词"]).last == "旧7",
                     "the cap drops the oldest snapshot tail first")

        // Store round trip on an isolated defaults suite: capture, clear,
        // window search, undo-save merges back through the real store.
        let suite = "coretest.searchclearundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalSearchHistory.all(defaults: defaults).isEmpty, "a fresh suite starts empty")
        var history = LocalSearchHistory.updated([], with: "晴天")
        LocalSearchHistory.save(history, defaults: defaults)
        history = LocalSearchHistory.updated(history, with: "七里香")
        LocalSearchHistory.save(history, defaults: defaults)
        precondition(history == ["七里香", "晴天"], "the seeded history is newest first")
        let snapshot = LocalSearchHistory.all(defaults: defaults)
        precondition(!snapshot.isEmpty, "the clear is about to take a real wipe")
        LocalSearchHistory.clearAll(defaults: defaults)
        precondition(LocalSearchHistory.all(defaults: defaults).isEmpty, "the clear empties the store")
        // A window search happens after the wipe.
        let windowed = LocalSearchHistory.updated(LocalSearchHistory.all(defaults: defaults), with: "新词")
        LocalSearchHistory.save(LocalSearchHistory.restored(snapshot, onto: windowed), defaults: defaults)
        let undone = LocalSearchHistory.all(defaults: defaults)
        precondition(undone == ["新词", "七里香", "晴天"], "the undo merges the snapshot back under the window search: \(undone)")
        // Clearing an already-empty table snapshots nothing — the offer gate.
        LocalSearchHistory.clearAll(defaults: defaults)
        precondition(LocalSearchHistory.all(defaults: defaults).isEmpty, "the second clear starts from empty")
        precondition(snapshot.count == 2, "the pill copy counts snapshot terms")

        // Copy pinned.
        precondition(PlaybackState.searchClearUndoMessage(count: 3) == "已清除 3 条搜索记录",
                     "the pill copy stays pinned")
    }

    /// 单条删除搜索记录撤销（feat 322, 撤销族第十五成员）：保位合并——词
    /// 未被窗口内重搜才插回且插回原位 (位次未被新事实推翻), 已收编的不动;
    /// 索引越界夹取端点, cap 仍截尾; store 往返钉「删一行→窗口新词→撤销
    /// 回原位」全链。文案钉死。
    static func searchRowDeleteUndoChecks() {
        // An absent term returns to its original slot, not the tail.
        precondition(LocalSearchHistory.restored("旧二", at: 1, onto: ["新词", "旧一", "旧三"]) == ["新词", "旧二", "旧一", "旧三"],
                     "the deleted term returns to its original recency slot")
        // A term re-searched inside the window is owned by the current
        // table — the undo is a no-op, no duplicate and no demotion.
        precondition(LocalSearchHistory.restored("旧一", at: 0, onto: ["旧一", "新词"]) == ["旧一", "新词"],
                     "the re-searched term keeps its newer standing")
        // Out-of-range indices clamp to the ends; count means append.
        precondition(LocalSearchHistory.restored("孤词", at: 99, onto: ["在位词"]) == ["在位词", "孤词"],
                     "an oversized index clamps to append")
        precondition(LocalSearchHistory.restored("孤词", at: -3, onto: ["在位词"]) == ["孤词", "在位词"],
                     "a negative index clamps to the front")
        // The cap still binds after a positional insert.
        let full = (1...LocalSearchHistory.limit).map { "词\($0)" }
        let bumped = LocalSearchHistory.restored("新词", at: 2, onto: full)
        precondition(bumped.count == LocalSearchHistory.limit, "the positional merge respects the history cap")
        precondition(bumped[2] == "新词" && !bumped.contains("词8"), "the insert lands and the oldest tail drops first")

        // Store round trip: delete one row, a window search arrives, the
        // undo restores the deleted term at its original slot under it.
        let suite = "coretest.searchrowdeleteundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        var history = LocalSearchHistory.updated([], with: "晴天")
        history = LocalSearchHistory.updated(history, with: "七里香")
        LocalSearchHistory.save(history, defaults: defaults)
        precondition(history == ["七里香", "晴天"], "the seeded history is newest first")
        let deletedIndex = history.firstIndex(of: "晴天") ?? 0
        let after = LocalSearchHistory.removing("晴天", from: history)
        LocalSearchHistory.save(after, defaults: defaults)
        precondition(after == ["七里香"], "the row delete drops exactly one term")
        let windowed = LocalSearchHistory.updated(LocalSearchHistory.all(defaults: defaults), with: "新词")
        LocalSearchHistory.save(LocalSearchHistory.restored("晴天", at: deletedIndex, onto: windowed), defaults: defaults)
        let undone = LocalSearchHistory.all(defaults: defaults)
        precondition(undone == ["新词", "晴天", "七里香"], "the undo restores the deleted term at its original slot under the window search: \(undone)")

        // Copy pinned.
        precondition(PlaybackState.searchRowDeleteUndoMessage(term: "晴天") == "已删除搜索记录「晴天」",
                     "the pill copy stays pinned")
    }

    /// feat 327 批量移出撤销（撤销族第十九成员）：318 批量移出挂闸的破坏
    /// 面补齐。钉 restoreTitles 映射的三级回退：队列摘除行优先, 曲库次之,
    /// 两头缺席回 nil；plan 驱动输出顺序。元组数组不可裸 ==, 逐字段钉。
    static func likedBatchUnlikeRestoreTitlesChecks() {
        let base = DemoTrack.bilibiliSample
        func row(_ bvid: String, _ title: String) -> DemoTrack {
            DemoTrack(title: title, artist: base.artist,
                      artworkURL: base.artworkURL, lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL, bvid: bvid, cid: 1,
                      duration: base.duration, version: "",
                      lyricsTranslation: base.lyricsTranslation)
        }
        let queueRow = row("BV1undoQ", "队列标题")
        let restored = PlaybackState.likedBatchUnlikeRestoreTitles(
            plan: [queueRow.bvid, "BV1undoL", "BV1undoGone"],
            queueRows: [queueRow],
            libraryTitles: [queueRow.bvid: "曲库被盖", "BV1undoL": "曲库标题"])
        precondition(restored.count == 3,
                     "the mapping keeps every planned row, in plan order")
        precondition(restored[0].bvid == queueRow.bvid && restored[0].title == "队列标题",
                     "a queue row outranks the library title for the same bvid")
        precondition(restored[1].bvid == "BV1undoL" && restored[1].title == "曲库标题",
                     "a library title fills rows the queue no longer holds")
        precondition(restored[2].bvid == "BV1undoGone" && restored[2].title == nil,
                     "a row absent from both sources restores to the original title")
        // Plan order drives the output, not the queue/library shapes.
        let reordered = PlaybackState.likedBatchUnlikeRestoreTitles(
            plan: ["BV1undoL", queueRow.bvid],
            queueRows: [queueRow],
            libraryTitles: ["BV1undoL": "曲库标题"])
        precondition(reordered[0].title == "曲库标题" && reordered[1].title == "队列标题",
                     "the plan order drives the restored titles, not the queue order")
    }

    /// 歌单自定义封面移除撤销（feat 325, 撤销族第十八成员）：双门 +
    /// store 往返。真摘除 (镜像原有、写后空) 才亮; 窗口内重设新
    /// 封面让镜像非空, offer 门静默。恢复走 set 原路——有效值直写。
    static func playlistCoverUndoChecks() {
        precondition(!PlaybackState.playlistCoverUndoEligible(existing: nil, updated: nil),
                     "removing a cover that never existed is a no-op, not a delete")
        precondition(!PlaybackState.playlistCoverUndoEligible(existing: nil, updated: "https://x/y.jpg"),
                     "a fresh cover write is a set, not a delete")
        precondition(!PlaybackState.playlistCoverUndoEligible(existing: "https://old/1.jpg", updated: "https://new/2.jpg"),
                     "a cover overwrite keeps a custom cover, so the pill stays dark")
        precondition(PlaybackState.playlistCoverUndoEligible(existing: "https://old/1.jpg", updated: nil),
                     "only a real removal arms the undo pill")

        // Delete + restore round trip mirrors the runtime: the removal
        // drops the row, the undo writes the snapshot back through the
        // same set path.
        let suite = "PlaylistCoverUndoChecks" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistCoverStore.set("https://old/1.jpg ", for: "收藏", defaults: defaults) == "https://old/1.jpg",
                     "the set path trims the URL and stores the effective value")
        precondition(LocalPlaylistCoverStore.all(defaults: defaults) == ["收藏": "https://old/1.jpg"],
                     "the store keeps the effective cover row")

        LocalPlaylistCoverStore.remove(for: "收藏", defaults: defaults)
        precondition(LocalPlaylistCoverStore.cover(for: "收藏", defaults: defaults) == nil,
                     "the removal drops the custom cover")
        precondition(LocalPlaylistCoverStore.all(defaults: defaults) == [:],
                     "the removal leaves no rows behind")

        // Undo: the snapshot string goes back through the same set path.
        precondition(LocalPlaylistCoverStore.set("https://old/1.jpg", for: "收藏", defaults: defaults) == "https://old/1.jpg",
                     "the undo write lands the snapshot verbatim")
        precondition(LocalPlaylistCoverStore.cover(for: "收藏", defaults: defaults)?.absoluteString == "https://old/1.jpg",
                     "the restored cover reads back as the same URL")

        // Copy pinned.
        precondition(PlaybackState.playlistCoverUndoMessage(name: "收藏") == "已移除歌单「收藏」的自定义封面",
                     "the pill copy stays pinned")
    }

    /// feat 331 封面更换撤销资格与文案钉：资格四面 (无旧值/移除形/同值
    /// 复写均不亮，真更换才亮) + 恢复路 store 往返 (新值落行、快照旧值
    /// 原样回写)。
    static func playlistCoverReplaceUndoChecks() {
        precondition(!PlaybackState.playlistCoverReplaceEligible(existing: nil, updated: "https://new/2.jpg"),
                     "a fresh write with no prior custom cover arms nothing")
        precondition(!PlaybackState.playlistCoverReplaceEligible(existing: "https://old/1.jpg", updated: nil),
                     "a removal-shaped write belongs to the 325 menu pill")
        precondition(!PlaybackState.playlistCoverReplaceEligible(existing: "https://old/1.jpg", updated: "https://old/1.jpg"),
                     "rewriting the same cover destroys nothing, so the pill stays dark")
        precondition(PlaybackState.playlistCoverReplaceEligible(existing: "https://old/1.jpg", updated: "https://new/2.jpg"),
                     "a real overwrite arms the replace pill")

        // Replace + restore round trip: the new value lands, the undo
        // writes the snapshot (old value) back through the same set path.
        let suite = "PlaylistCoverReplaceUndoChecks" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistCoverStore.set("https://old/1.jpg", for: "收藏", defaults: defaults) == "https://old/1.jpg",
                     "the seed write lands the old cover")
        precondition(LocalPlaylistCoverStore.set("https://new/2.jpg", for: "收藏", defaults: defaults) == "https://new/2.jpg",
                     "the replace write lands the new cover")
        precondition(LocalPlaylistCoverStore.all(defaults: defaults) == ["收藏": "https://new/2.jpg"],
                     "the store keeps exactly one row after the replace")

        // Undo: the replace snapshot string goes back through the same
        // set path.
        precondition(LocalPlaylistCoverStore.set("https://old/1.jpg", for: "收藏", defaults: defaults) == "https://old/1.jpg",
                     "the replace undo lands the old cover verbatim")

        // Copy pinned.
        precondition(PlaybackState.playlistCoverReplaceMessage(name: "收藏") == "已更换歌单「收藏」的自定义封面",
                     "the replace pill copy stays pinned")
    }

    /// feat 326 孤儿封面文件名单：纯函数四面钉——现役 file:// 行豁免、
    /// 目录外/嵌套路径行不参与判生死、无行则全扫、目录尾斜杠容忍
    /// （返回按名字序，确定性供扫除日志）。
    static func orphanCoverFileNameChecks() {
        let dir = "/C/playlist-covers"
        precondition(PlaybackState.orphanCoverFileNames(
            fileNames: ["a.png", "b.png", "c.png"],
            coverValues: ["file:///C/playlist-covers/b.png"],
            directoryPath: dir) == ["a.png", "c.png"],
                     "the living cover is exempt, the rest are orphans in name order")
        precondition(PlaybackState.orphanCoverFileNames(
            fileNames: ["z.png", "y.png"],
            coverValues: [],
            directoryPath: dir) == ["y.png", "z.png"],
                     "an empty cover table sweeps the whole directory sorted")
        precondition(PlaybackState.orphanCoverFileNames(
            fileNames: ["a.png", "b.png"],
            coverValues: ["file:///C/other/b.png", "file:///C/playlist-covers/sub/x.png"],
            directoryPath: dir) == ["a.png", "b.png"],
                     "foreign and nested rows grant no exemption")
        precondition(PlaybackState.orphanCoverFileNames(
            fileNames: ["a.png", "b.png"],
            coverValues: ["file:///C/playlist-covers/a.png"],
            directoryPath: dir + "/") == ["b.png"],
                     "a trailing-slash directory still exempts the living file")
    }

    /// 清除识曲记录撤销（feat 311, 251/303/307/308/309/310 撤销族第七
    /// 成员）：309 同构——整段清空无缺口可言, 门退化为快照非空; 合并
    /// 语义窗口识别的新行站前排, 快照行只补缺席; 无稳定 ID 的表用整行
    /// Hashable 判同。
    static func shazamClearUndoChecks() {
        func entry(_ title: String?, _ artist: String?, _ ts: Double) -> SongMatchHistoryEntry {
            SongMatchHistoryEntry(title: title, artist: artist, verdict: title == nil ? "ok" : nil, timestamp: ts)
        }
        // Merge onto an empty current table: the snapshot returns in order.
        precondition(SongMatchHistoryStore.restored([entry("旧一", nil, 10), entry("旧二", nil, 5)], onto: []).map(\.title) == ["旧一", "旧二"],
                     "the snapshot fills an empty table in its own order")
        // Window matches lead; snapshot rows fill what is absent.
        precondition(SongMatchHistoryStore.restored([entry("旧一", nil, 10)], onto: [entry("新词", nil, 99)]).map(\.title) == ["新词", "旧一"],
                     "window matches keep their newer standing, ahead of the snapshot")
        // An identical window re-match is owned by the current table —
        // whole-row Hashable identity, no duplicate, no reorder.
        let rematch = entry("旧一", nil, 10)
        precondition(SongMatchHistoryStore.restored([rematch, entry("旧二", nil, 5)], onto: [rematch]).map(\.title) == ["旧一", "旧二"],
                     "the re-matched row is owned by the current table, the snapshot only fills the gap")
        // A timestamp-only drift is a different row and still fills the gap
        // (no stable ID means whole-row equality is the identity).
        let drifted = SongMatchHistoryEntry(title: "旧一", artist: nil, verdict: nil, timestamp: 12)
        precondition(SongMatchHistoryStore.restored([drifted], onto: [rematch]).count == 2,
                     "a drifted snapshot row is a distinct row by whole-row identity")

        // Store round trip on an isolated defaults suite: capture, clear,
        // window match, undo-rewrite merges back through the real store.
        let suite = "coretest.shazamclearundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).isEmpty, "a fresh suite starts empty")
        SongMatchHistoryStore.record(entry("晴天", nil, 30), defaults: defaults)
        SongMatchHistoryStore.record(entry("七里香", nil, 40), defaults: defaults)
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).map(\.title) == ["七里香", "晴天"],
                     "the seeded history is newest first")
        let snapshot = SongMatchHistoryStore.ordered(defaults: defaults)
        precondition(!snapshot.isEmpty, "the clear is about to take a real wipe")
        SongMatchHistoryStore.clearAll(defaults: defaults)
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).isEmpty, "the clear empties the store")
        // A window match happens after the wipe.
        SongMatchHistoryStore.record(entry("新词", nil, 50), defaults: defaults)
        SongMatchHistoryStore.rewrite(SongMatchHistoryStore.restored(snapshot, onto: SongMatchHistoryStore.ordered(defaults: defaults)), defaults: defaults)
        let undone = SongMatchHistoryStore.ordered(defaults: defaults)
        precondition(undone.map(\.title) == ["新词", "七里香", "晴天"],
                     "the undo merges the snapshot back under the window match: \(undone.map(\.title))")
        precondition(snapshot.count == 2, "the pill copy counts snapshot rows")

        // Copy pinned.
        precondition(PlaybackState.shazamClearUndoMessage(count: 3) == "已清除 3 条识曲记录",
                     "the pill copy stays pinned")
    }

    /// 单条删除识曲记录撤销（feat 323, 撤销族第十六成员）：识曲历史左滑/
    /// 多选删除原先裸删, 同域清空有 302 确认 + 311 撤销——梯度倒挂。保位
    /// 合并同 322 家族：行未被窗口内重识别才插回且插回原位, 越界夹取,
    /// cap 截尾; 多行升序逐对插回复原原始排布。
    static func shazamRowDeleteUndoChecks() {
        func entry(_ title: String?, _ ts: Double) -> SongMatchHistoryEntry {
            SongMatchHistoryEntry(title: title, artist: nil, verdict: title == nil ? "ok" : nil, timestamp: ts)
        }
        let qingtian = entry("晴天", 30)
        precondition(SongMatchHistoryStore.restored(qingtian, at: 1, onto: [entry("新词", 50), entry("七里香", 40)]).map(\.title) == ["新词", "晴天", "七里香"],
                     "the deleted row returns to its original slot")
        precondition(SongMatchHistoryStore.restored(qingtian, at: 1, onto: [entry("新词", 50), qingtian]).map(\.title) == ["新词", "晴天"],
                     "the re-identified row is owned by the current table")
        precondition(SongMatchHistoryStore.restored(entry("甲", 1), at: -3, onto: [entry("乙", 2)]).map(\.title) == ["甲", "乙"],
                     "a negative index clamps to the front")
        precondition(SongMatchHistoryStore.restored(entry("甲", 1), at: 9, onto: [entry("乙", 2)]).map(\.title) == ["乙", "甲"],
                     "an oversized index clamps to the append")
        // Multi-row restore walks pairs in ascending index order and
        // reproduces the original arrangement exactly.
        let full = [entry("a", 1), entry("b", 2), entry("c", 3), entry("d", 4)]
        var rebuilt = [full[1], full[3]]
        for (row, index) in zip([full[0], full[2]], [0, 2]) {
            rebuilt = SongMatchHistoryStore.restored(row, at: index, onto: rebuilt)
        }
        precondition(rebuilt.map(\.title) == ["a", "b", "c", "d"],
                     "multi-row restore in ascending index order reproduces the original arrangement")
        // The cap still binds after a positional insert.
        var fullTable: [SongMatchHistoryEntry] = []
        for i in 0..<50 { fullTable.append(entry("词\(i)", Double(i))) }
        let capped = SongMatchHistoryStore.restored(entry("词50", 100), at: 0, onto: fullTable)
        precondition(capped.count == 50, "the cap still binds after a positional insert")
        precondition(capped.first?.title == "词50" && capped.last?.title == "词48",
                     "the oldest tail drops, not the restored row")
        // Store round trip on an isolated defaults suite: delete a row,
        // window match, undo puts the row back at its original standing.
        let suite = "coretest.shazamrowdeleteundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        SongMatchHistoryStore.record(entry("晴天", 30), defaults: defaults)
        SongMatchHistoryStore.record(entry("七里香", 40), defaults: defaults)
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).map(\.title) == ["七里香", "晴天"],
                     "the seeded history is newest first")
        // Row delete at index 1 (the swipe face): rewrite without the row.
        let afterDelete = SongMatchHistoryStore.ordered(defaults: defaults).filter { $0 != qingtian }
        SongMatchHistoryStore.rewrite(afterDelete, defaults: defaults)
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).map(\.title) == ["七里香"],
                     "the row delete empties just the deleted row")
        // A window match happens after the delete, then undo restores the
        // deleted row at its original index.
        SongMatchHistoryStore.record(entry("新词", 50), defaults: defaults)
        let undone = SongMatchHistoryStore.restored(qingtian, at: 1, onto: SongMatchHistoryStore.ordered(defaults: defaults))
        SongMatchHistoryStore.rewrite(undone, defaults: defaults)
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).map(\.title) == ["新词", "晴天", "七里香"],
                     "the undo puts the deleted row back at its original standing")
        // Copy pinned: title row echoes the title, verdict row echoes the
        // verdict, blank title falls to the neutral name, multi-row falls
        // back to the count shape.
        precondition(PlaybackState.shazamRowDeleteUndoMessage(count: 1, title: "晴天", verdict: nil) == "已删除识曲记录「晴天」",
                     "a titled row echoes the title")
        precondition(PlaybackState.shazamRowDeleteUndoMessage(count: 1, title: nil, verdict: "没听出这首歌") == "已删除识曲记录「没听出这首歌」",
                     "a verdict row echoes the verdict")
        precondition(PlaybackState.shazamRowDeleteUndoMessage(count: 1, title: "  ", verdict: nil) == "已删除识曲记录「识曲记录」",
                     "a blank title falls back to the neutral name")
        precondition(PlaybackState.shazamRowDeleteUndoMessage(count: 3, title: "晴天", verdict: nil) == "已删除 3 条识曲记录",
                     "multi-row delete falls back to the count shape")
    }

    /// 清空下载队列撤销（feat 312, 251/303/307/308/309/310/311 撤销族第八
    /// 成员）：队列是会话级单份, 整段清空无缺口可言, 门退化为快照非空;
    /// 合并语义窗口重新排进的条目站前排, 快照行只补缺席, mediaID 判同
    /// (bvid+cid 结构, 标题漂移不换身份), 仍守 20 容量上限。
    static func downloadQueueClearUndoChecks() {
        let base = DemoTrack.bilibiliSample
        func row(_ bvid: String, _ cid: UInt64) -> DemoTrack {
            DemoTrack(title: "t\(cid)", artist: base.artist,
                      artworkURL: base.artworkURL, lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL, bvid: bvid, cid: cid,
                      duration: base.duration, version: "",
                      lyricsTranslation: base.lyricsTranslation)
        }
        let snapA = row("BV1FT30QSrhA", 1)
        let snapC = row("BV1FT30QSrhC", 3)
        // Merge onto an empty queue: the snapshot returns in its own order.
        precondition(PlaybackState.downloadQueueRestorePlan(snapshot: [snapA, snapC], current: []).map(\.bvid) == ["BV1FT30QSrhA", "BV1FT30QSrhC"],
                     "the snapshot fills an empty queue in its own order")
        // Window re-queues lead; snapshot rows fill what is absent.
        let window = row("BV1FT30QSrhW", 9)
        precondition(PlaybackState.downloadQueueRestorePlan(snapshot: [snapA], current: [window]).map(\.bvid) == ["BV1FT30QSrhW", "BV1FT30QSrhA"],
                     "window re-queues keep their newer standing, ahead of the snapshot")
        // mediaID is the identity: the same bvid+cid re-queued in the window
        // is owned by the current queue even when the title drifted.
        let rematch = row("BV1FT30QSrhA", 1)
        let driftedTitle = DemoTrack(title: "标题漂移", artist: base.artist,
                                     artworkURL: base.artworkURL, lyrics: base.lyrics,
                                     bilibiliURL: base.bilibiliURL, bvid: "BV1FT30QSrhA", cid: 1,
                                     duration: base.duration, version: "",
                                     lyricsTranslation: base.lyricsTranslation)
        precondition(PlaybackState.downloadQueueRestorePlan(snapshot: [driftedTitle, snapC], current: [rematch]).map(\.bvid) == ["BV1FT30QSrhA", "BV1FT30QSrhC"],
                     "a mediaID rematch is owned by the current queue, the snapshot only fills the gap")
        // Cap: 智能队列 20 容量照旧, 快照长尾只保前 20, 序不乱。
        let many = (0..<25).map { row("BV1FT30QSrhX\($0)", UInt64($0) + 100) }
        let capped = PlaybackState.downloadQueueRestorePlan(snapshot: many, current: [])
        precondition(capped.count == 20 && capped[0].bvid == "BV1FT30QSrhX0" && capped[19].bvid == "BV1FT30QSrhX19",
                     "a long snapshot tail caps at 20 rows, keeping snapshot order")
        precondition(PlaybackState.downloadQueueRestorePlan(snapshot: [], current: [snapA]).map(\.bvid) == ["BV1FT30QSrhA"],
                     "an empty snapshot leaves the live queue untouched")

        // Copy pinned.
        precondition(PlaybackState.downloadQueueClearUndoMessage(count: 3) == "已清空 3 条排队下载",
                     "the pill copy stays pinned")
    }

    /// 单行取消下载撤销（feat 317, 撤销族第十一成员）：与 312 清空共用同
    /// 一快照槽与 pill (307 单槽双写同构, 后写覆盖先写), 本钉只守措辞——
    /// 单行回显曲目名; 空名/多行兜底走计数形。恢复语义 (合并计划/20 上限/
    /// 排水腿补踢) 由 downloadQueueClearUndoChecks 与 cancelQueuedDownload
    /// 复用 312 全套, 不另起钉。
    static func downloadQueueCancelUndoChecks() {
        precondition(PlaybackState.downloadQueueCancelUndoMessage(count: 1, title: "晴天") == "已取消「晴天」的排队下载",
                     "a single cancelled row echoes the track title")
        precondition(PlaybackState.downloadQueueCancelUndoMessage(count: 1, title: "") == "已取消 1 条排队下载",
                     "an empty title falls back to the count form")
        precondition(PlaybackState.downloadQueueCancelUndoMessage(count: 3, title: "晴天") == "已取消 3 条排队下载",
                     "a multi-row cancel falls back to the count form, title ignored")
    }

    /// 失败记录移出撤销（feat 328, 撤销族第二十成员）：293 两腿 (单条摘出/
    /// 整段清空) 与 312/317/319/320/321 共用同一快照槽与 pill (307 单槽多
    /// 写同构), 本钉只守措辞——单行回显曲目名, 整段清空走计数形 (317 同
    /// 构)。恢复语义复用 312 的 downloadQueueRestorePlan 全套 (补缺合并+
    /// 20 上限), 由 downloadQueueClearUndoChecks 钉住, 不另起钉。
    static func downloadFailureUndoChecks() {
        precondition(PlaybackState.downloadFailureUndoMessage(count: 1, title: "晴天") == "已移出「晴天」的失败记录",
                     "a single dismissed failure row echoes the track title")
        precondition(PlaybackState.downloadFailureUndoMessage(count: 1, title: "") == "已移出 1 条失败记录",
                     "an empty title falls back to the count form")
        precondition(PlaybackState.downloadFailureUndoMessage(count: 4, title: "晴天") == "已移出 4 条失败记录",
                     "a whole-ledger clear falls back to the count form, title ignored")
    }

    /// 单行缓存删除撤销（feat 319, 撤销族第十二成员）：与 312/317 共用同
    /// 一快照槽与 pill (307 单槽多写同构), 本钉只守措辞——回显曲目名。
    /// 恢复语义复用 312 全套 (!contains 过滤对已删文件放行→回种重下载)。
    static func cacheRowDeleteUndoChecks() {
        precondition(PlaybackState.cacheRowDeleteUndoMessage(title: "晴天") == "已删除「晴天」的缓存",
                     "a deleted cache row echoes the track title")
        precondition(PlaybackState.cacheRowDeleteUndoMessage(title: "金玉良缘 DJ 降调版") == "已删除「金玉良缘 DJ 降调版」的缓存",
                     "CJK + ASCII mixed titles survive the interpolation unstripped")
    }

    /// 批量删除缓存撤销（feat 320, 撤销族第十三成员）：与 312/317/319 共
    /// 用同一快照槽与 pill (307 单槽多写同构), 批量面走计数形, 回显讲真
    /// 实销毁面 (plan 后删除数)。恢复语义复用 312 全套。
    static func cacheBatchDeleteUndoChecks() {
        precondition(PlaybackState.cacheBatchDeleteUndoMessage(count: 1) == "已删除 1 首的缓存",
                     "a single-row batch echoes the singular count form")
        precondition(PlaybackState.cacheBatchDeleteUndoMessage(count: 5) == "已删除 5 首的缓存",
                     "a batch echoes the deletion count, not the snapshot size")
    }

    /// 清除全部缓存撤销（feat 321, 撤销族第十四成员）：与 312/317/319/320
    /// 共用同一快照槽与 pill (307 单槽多写同构)。全清面无计数可言 (快照只
    /// 含库源行, 孤儿终局), 静态字面沿用原 toast 措辞。恢复语义复用 312
    /// 全套——清后 cache 全空, !contains 全放行整批回种重下载。
    static func cacheWipeUndoChecks() {
        precondition(PlaybackState.cacheWipeUndoMessage() == "已清除全部缓存",
                     "the wipe-all echo keeps the original toast wording verbatim")
    }

    /// 配额调整撤销（feat 330, 307 单槽多写撤销族第二十一成员）：文案计数形
    /// (320 同构)——快照只认库源行，可少于弹窗计数 (孤儿文件俱灭是终局)，
    /// 计数取快照数。330 无 328 的单数特形：单行也走计数形，措辞不回显曲
    /// 目名 (配额面没有单行触发语境)。
    static func cacheQuotaChangeUndoChecks() {
        precondition(PlaybackState.cacheQuotaChangeUndoMessage(count: 2) == "已按新配额移出 2 首缓存",
                     "the quota-change echo keeps the plural count shape verbatim")
        precondition(PlaybackState.cacheQuotaChangeUndoMessage(count: 1) == "已按新配额移出 1 首缓存",
                     "the single-count echo keeps the count shape without a title form")
    }

    /// 收藏夹退订撤销（feat 313, 251/303/307/308/309/310/311/312 撤销族第
    /// 九成员）：退订是单绑定级联 (fid→歌单名), 门退化为绑定快照非空——退
    /// 订了空表 = 无可撤销。恢复 = record 重绑原语义: fid+歌单名原样写回并
    /// 盖 now 戳, 下轮按正常间隔重拉。绑定缺席的 confirm 无物可撤销。
    static func favUnsubscribeUndoChecks() {
        let suite = "coretest.favunsubscribeundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        // The gate snapshot: confirm consumes the pending gate, then the
        // undo model captures the live binding before removing it.
        LocalFavSubStore.record(fid: "fidA", playlistName: "慶歌單", defaults: defaults)
        let before = Date().timeIntervalSince1970
        precondition(LocalFavSubStore.all(defaults: defaults) == [LocalFavSubStore.Binding(fid: "fidA", playlistName: "慶歌單", syncedAt: LocalFavSubStore.all(defaults: defaults).first!.syncedAt)],
                     "the seeded binding reads back whole")
        let binding = LocalFavSubStore.all(defaults: defaults).first { $0.fid == "fidA" }
        precondition(binding != nil, "a live binding offers an undo snapshot")

        // Unsubscribe removes the row; the snapshot outlives it.
        LocalFavSubStore.remove("fidA", defaults: defaults)
        precondition(LocalFavSubStore.all(defaults: defaults).isEmpty,
                     "the unsubscribe leaves no live binding")
        precondition(binding != nil, "the snapshot outlives the removed row")

        // Undo = rebind via record's own semantics: fid + name come back
        // whole with a fresh now stamp (sync cadence restarts).
        LocalFavSubStore.record(fid: binding!.fid, playlistName: binding!.playlistName, defaults: defaults)
        let restored = LocalFavSubStore.all(defaults: defaults)
        precondition(restored.count == 1 && restored[0].fid == "fidA" && restored[0].playlistName == "慶歌單",
                     "the undo restores the binding whole")
        precondition(restored[0].syncedAt.timeIntervalSince1970 >= before,
                     "the restored binding carries a fresh sync stamp")

        // A blank fid rebind stays inert (record's guard holds for undo too).
        LocalFavSubStore.remove("fidA", defaults: defaults)
        LocalFavSubStore.record(fid: "", playlistName: "慶歌單", defaults: defaults)
        precondition(LocalFavSubStore.all(defaults: defaults).isEmpty,
                     "an empty-fid rebind is inert, no zombie binding")

        // Copy pinned.
        precondition(PlaybackState.favUnsubscribeUndoMessage(name: "夜跑歌单") == "已取消订阅「夜跑歌单」的收藏夹同步",
                     "the pill copy stays pinned")
    }

    /// 歌单删除撤销（feat 308, 251/303/307 撤销族第四成员）：快照五面
    /// 全捕（行/钉/收藏订阅绑定/分组/描述）外加页序座次；重建守卫把窗口
    /// 内同名新建的歌单挡在旧快照外；空歌单也值得撤销（名字本身是数据）。
    static func playlistDeleteUndoChecks() {
        let suite = "coretest.playlistdeleteundo.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        // Seed one live playlist plus every side table it touches.
        LocalPlaylistStore.create("慶歌單", defaults: defaults)
        precondition(LocalPlaylistStore.append(bvids: ["b0", "b1", "b2"], name: "慶歌單", defaults: defaults) == 3,
                     "the seeded list takes all three rows")
        precondition(PinnedPlaylistStore.toggle("慶歌單", defaults: defaults) == true, "the seed pins the list")
        LocalFavSubStore.record(fid: "fid123", playlistName: "慶歌單", defaults: defaults)
        LocalPlaylistGroupStore.assign("慶歌單", to: "夜聽", defaults: defaults)
        LocalPlaylistDescriptionStore.record("我的夜聽清單", for: "慶歌單", defaults: defaults)

        // Unknown-name capture is nil; the live capture pins every face
        // plus the page-order seat.
        precondition(LocalPlaylistStore.deleteSnapshot("不曾存在", pageOrder: [], defaults: defaults) == nil,
                     "an unknown list snapshots to nothing")
        let snap = LocalPlaylistStore.deleteSnapshot("慶歌單", pageOrder: ["A", "慶歌單", "B"], defaults: defaults)
        precondition(snap?.name == "慶歌單" && snap?.rows == ["b0", "b1", "b2"] && snap?.pinned == true
                     && snap?.favSubFid == "fid123" && snap?.group == "夜聽" && snap?.description == "我的夜聽清單"
                     && snap?.pageOrderIndex == 1,
                     "the capture pins every face of the doomed list: \(String(describing: snap))")

        // Delete through the store, then restore rebuilds all five faces.
        LocalPlaylistStore.delete("慶歌單", defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).isEmpty, "the delete empties the list table")
        precondition(PinnedPlaylistStore.isPinned("慶歌單", defaults: defaults) == false, "the delete unpins")
        precondition(LocalFavSubStore.binding(for: "慶歌單", defaults: defaults) == nil, "the delete drops the binding")
        precondition(LocalPlaylistGroupStore.group(for: "慶歌單", defaults: defaults) == nil, "the delete unassigns the group")
        precondition(LocalPlaylistDescriptionStore.text(for: "慶歌單", defaults: defaults).isEmpty, "the delete drops the description")
        precondition(LocalPlaylistStore.restore(snapshot: snap!, defaults: defaults) == true, "the undo restores a deleted list")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["b0", "b1", "b2"],
                     "the undo puts the rows back in order")
        precondition(PinnedPlaylistStore.isPinned("慶歌單", defaults: defaults) == true, "the undo re-pins")
        precondition(LocalFavSubStore.all(defaults: defaults).first?.fid == "fid123", "the undo re-points the binding")
        precondition(LocalPlaylistGroupStore.group(for: "慶歌單", defaults: defaults) == "夜聽", "the undo re-assigns the group")
        precondition(LocalPlaylistDescriptionStore.text(for: "慶歌單", defaults: defaults) == "我的夜聽清單", "the undo restores the description")

        // Rebuild guard: a same-name list rebuilt inside the window keeps
        // its own rows; the stale restore is refused with zero writes.
        let snapB = LocalPlaylistStore.deleteSnapshot("慶歌單", pageOrder: [], defaults: defaults)
        precondition(snapB != nil, "the restored list snapshots again")
        LocalPlaylistStore.delete("慶歌單", defaults: defaults)
        LocalPlaylistStore.create("慶歌單", defaults: defaults)
        precondition(LocalPlaylistStore.append(bvids: ["new1"], name: "慶歌單", defaults: defaults) == 1,
                     "the rebuilt list takes its new row")
        precondition(LocalPlaylistStore.restore(snapshot: snapB!, defaults: defaults) == false,
                     "a rebuilt same-name list refuses the stale restore")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["new1"],
                     "the rebuilt list keeps its own rows")

        // An empty list is undoable too: the name itself is the data.
        LocalPlaylistStore.create("空歌單", defaults: defaults)
        let snapEmpty = LocalPlaylistStore.deleteSnapshot("空歌單", pageOrder: [], defaults: defaults)
        precondition(snapEmpty?.rows == [] && snapEmpty?.pinned == false && snapEmpty?.favSubFid == nil
                     && snapEmpty?.group == nil && snapEmpty?.description == nil,
                     "an empty list snapshots nil faces: \(String(describing: snapEmpty))")
        LocalPlaylistStore.delete("空歌單", defaults: defaults)
        precondition(LocalPlaylistStore.restore(snapshot: snapEmpty!, defaults: defaults) == true,
                     "an empty list is restorable")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).contains { $0.name == "空歌單" && $0.bvids.isEmpty },
                     "the empty list comes back empty")

        // Gate: the pill lights only while the deleted name is absent.
        precondition(PlaybackState.playlistDeleteUndoOfferEligible(currentNames: ["慶歌單"], deleted: "慶歌單") == false,
                     "a rebuilt same-name list keeps the pill dark")
        precondition(PlaybackState.playlistDeleteUndoOfferEligible(currentNames: [], deleted: "慶歌單") == true,
                     "an absent deleted name lights the pill")
        precondition(PlaybackState.playlistDeleteUndoMessage(name: "慶歌單", count: 3) == "已删除「慶歌單」（3 首）",
                     "the pill copy stays pinned")

        // feat 314 合并删源撤销: 撤销族第十成员, 复用 308 的快照/恢复机器,
        // 新面只有文案。数的是并入目标的落表行数, 撤销只恢复源歌单本体。
        precondition(PlaybackState.mergeDeleteUndoMessage(source: "舊歌單", target: "慶歌單", count: 5)
                     == "已合并「舊歌單」进「慶歌單」（并入 5 首），源歌单已删除",
                     "the merge-delete pill copy stays pinned")
    }

    /// 播放失败的自动跳过（YTM's auto-skip on playback failure）：失败曲
    /// 不重播直接下一首，到队尾停；连续失败达熔断线不再跳——横幅接管。
    /// 熔断线本身也是被钉住的契约，改数值必须有意为之。
    static func failureAdvanceChecks() {
        precondition(PlaybackState.failureBailoutLimit == 3, "the bailout limit stays at three")
        precondition(PlaybackState.failureAdvance(index: 0, count: 5, consecutiveFailures: 0) == 1, "a fresh failure skips to the next row")
        precondition(PlaybackState.failureAdvance(index: 2, count: 5, consecutiveFailures: 1) == 3, "one prior failure still skips")
        precondition(PlaybackState.failureAdvance(index: 2, count: 5, consecutiveFailures: 2) == 3, "two prior failures still skip")
        precondition(PlaybackState.failureAdvance(index: 2, count: 5, consecutiveFailures: 3) == nil, "the third consecutive failure trips the bailout")
        precondition(PlaybackState.failureAdvance(index: 4, count: 5, consecutiveFailures: 0) == nil, "the queue tail stops instead of wrapping")
        precondition(PlaybackState.failureAdvance(index: 0, count: 1, consecutiveFailures: 0) == nil, "a one-row queue has nowhere to skip")
        precondition(PlaybackState.failureAdvance(index: 0, count: 0, consecutiveFailures: 0) == nil, "an empty queue never advances")
    }

    /// The History page's bucketing (YouTube Music's 今天/昨天/weekday/
    /// date): pinned in a fixed UTC calendar with a pinned zh_CN locale so
    /// the CI runner's timezone and language cannot sway the boundaries or
    /// the 周X labels, each bucket most recent first, empty buckets dropped.
    static func playHistoryGroupChecks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        // shortWeekdaySymbols is locale-dependent (周六 vs Sat); pin zh_CN
        // so the weekday label itself is part of the pinned contract.
        calendar.locale = Locale(identifier: "zh_CN")
        // A fixed noon anchor: every offset below stays inside one day.
        let now = Date(timeIntervalSince1970: 1_700_000_000) // 2023-11-14 22:13 UTC
        func played(_ secondsAgo: TimeInterval) -> Date {
            now.addingTimeInterval(-secondsAgo)
        }
        func epoch(_ secondsAgo: TimeInterval) -> Double {
            played(secondsAgo).timeIntervalSince1970
        }
        // 1h ago = today; 30h ago = yesterday; 3d ago (Sat, inside the
        // 7-day window) = 周六; 30d ago (Oct 15) = its date label.
        let tally: [String: Double] = [
            "BVtoday": epoch(3600),
            "BVyesterday": epoch(30 * 3600),
            "BVweek": epoch(3 * 86400),
            "BVearylater": epoch(30 * 86400),
        ]
        let groups = LocalPlayHistory.groups(from: tally, now: now, calendar: calendar)
        precondition(groups.map(\.label) == ["今天", "昨天", "周六", "10月15日"], "every non-empty bucket renders in order")
        precondition(groups.first?.bvids == ["BVtoday"], "today leads")
        precondition(groups[1].bvids == ["BVyesterday"], "yesterday follows today")
        precondition(groups[2].bvids == ["BVweek"], "the weekday label covers the 7-day window")
        precondition(groups[3].bvids == ["BVearylater"], "older than a week lands on its date label")

        // Recency inside one bucket: the most recent play leads, so a
        // replay of an older track jumps it to the bucket's front.
        let replay: [String: Double] = ["BVo1": epoch(7200), "BVo2": epoch(3600)]
        let bucket = LocalPlayHistory.groups(from: replay, now: now, calendar: calendar)
        precondition(bucket.count == 1 && bucket[0].label == "今天" && bucket[0].bvids == ["BVo2", "BVo1"], "bucket entries lead with the newest play")

        // Empty days fold away, and an older day shows its date label:
        // only what has content renders.
        let solo: [String: Double] = ["BVonly": epoch(30 * 86400)]
        let folded = LocalPlayHistory.groups(from: solo, now: now, calendar: calendar)
        precondition(folded.count == 1 && folded[0].label == "10月15日" && folded[0].bvids == ["BVonly"], "empty buckets drop out")

        // Two plays on the same older day fold into one dated section,
        // newest first — the weekday slots never collide there (days in a
        // 7-day window are 7 distinct weekdays), so the date label is what
        // keeps same-day history from splitting into duplicate headers.
        let pair: [String: Double] = ["BVo1": epoch(8 * 86400 + 7200), "BVo2": epoch(8 * 86400 + 3600)]
        let pairGroups = LocalPlayHistory.groups(from: pair, now: now, calendar: calendar)
        precondition(pairGroups.count == 1 && pairGroups[0].label == "11月6日" && pairGroups[0].bvids == ["BVo2", "BVo1"], "same older day folds into one dated section, newest first")

        // Feature 110's week mode: the same tally collapses onto calendar
        // week starts. Pin firstWeekday to Monday so the boundary is
        // deterministic instead of trusting the locale's first day. now is
        // Tue 2023-11-14; 26d ago is Thu Oct 19 (week starting Mon Oct 16)
        // and 400d ago is Mon Oct 10 2022 — the label comes from the
        // period start, not the play date (10月16日 vs 10月19日 pins that).
        calendar.firstWeekday = 2
        let weekTally: [String: Double] = [
            "BVw1": epoch(3600),
            "BVw2": epoch(26 * 86400),
            "BVw3": epoch(400 * 86400),
        ]
        let weekGroups = LocalPlayHistory.groups(from: weekTally, now: now, calendar: calendar, granularity: .week)
        precondition(weekGroups.map(\.label) == ["本周", "10月16日", "10月10日"], "week mode: relative names for this/last week, period-start date labels beyond")
        precondition(weekGroups.map(\.bvids) == [["BVw1"], ["BVw2"], ["BVw3"]], "week mode keeps one section per distinct week")

        // Month mode: 26d ago is October (上个月), 400d ago crosses a year
        // so its fallback carries the year.
        let monthTally: [String: Double] = [
            "BVm1": epoch(3600),
            "BVm2": epoch(26 * 86400),
            "BVm3": epoch(400 * 86400),
        ]
        let monthGroups = LocalPlayHistory.groups(from: monthTally, now: now, calendar: calendar, granularity: .month)
        precondition(monthGroups.map(\.label) == ["本月", "上个月", "2022年10月"], "month mode: relative names, year+month fallback beyond last month")

        // Two November plays fold into one 本月 section, newest first —
        // the same fold rule as the day path.
        let monthPair: [String: Double] = ["BVp1": epoch(2 * 86400), "BVp2": epoch(86400)]
        let monthPairGroups = LocalPlayHistory.groups(from: monthPair, now: now, calendar: calendar, granularity: .month)
        precondition(monthPairGroups.count == 1 && monthPairGroups[0].label == "本月" && monthPairGroups[0].bvids == ["BVp2", "BVp1"], "month mode folds same-month plays into one section, newest first")
    }

    /// The record-time title snapshot (the radio seeds' 标题落存储
    /// pattern): record() saves the title alongside the tally entry, the
    /// single-entry removal strips it with the entry, a removal of an
    /// absent tally key leaves an orphaned snapshot alone (defensive —
    /// the early return runs before the title strip), and clearing
    /// history takes the whole snapshot table with it.
    static func playHistoryTitleChecks() {
        let suite = "coretest.historytitle.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlayHistory.title(for: "BV1d6Et6WE8E", defaults: defaults) == nil, "an absent snapshot reads nil")
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 100), title: "周深 大鱼", defaults: defaults)
        precondition(LocalPlayHistory.title(for: "BV1d6Et6WE8E", defaults: defaults) == "周深 大鱼", "record saves the snapshot beside the tally entry")
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 200), title: "重播", defaults: defaults)
        precondition(LocalPlayHistory.title(for: "BV1d6Et6WE8E", defaults: defaults) == "重播", "a replay overwrites the snapshot")
        LocalPlayHistory.remove(bvids: ["BV1d6Et6WE8E"], defaults: defaults)
        precondition(LocalPlayHistory.title(for: "BV1d6Et6WE8E", defaults: defaults) == nil, "the removal strips the snapshot with the tally entry")
        LocalPlayHistory.saveTitle("孤儿快照", for: "BV11113zgENH", defaults: defaults)
        LocalPlayHistory.remove(bvids: ["BV11113zgENH"], defaults: defaults)
        precondition(LocalPlayHistory.title(for: "BV11113zgENH", defaults: defaults) == "孤儿快照", "removing an absent tally key skips the title strip")
        LocalPlayHistory.record(bvid: "BV1GtW7pLDs2", at: Date(timeIntervalSince1970: 300), defaults: defaults)
        precondition(LocalPlayHistory.title(for: "BV1GtW7pLDs2", defaults: defaults) == nil, "a record without a title saves no snapshot")
        LocalPlayHistory.clearAll(defaults: defaults)
        precondition(LocalPlayHistory.title(for: "BV11113zgENH", defaults: defaults) == nil, "clearing history takes the snapshot table too")
    }

    /// The record-time cover snapshot rides the same channel as the title
    /// one (feature 30): record() saves the pic string beside the tally
    /// entry, the single-entry removal strips both tables independently
    /// (a record without a title still loses its pic), and clearing
    /// history takes the pic table too. The pic is stored as a raw URL
    /// string — plist-native, no hand-decode.
    static func playHistoryPicChecks() {
        let suite = "coretest.historypic.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlayHistory.pic(for: "BV1d6Et6WE8E", defaults: defaults) == nil, "an absent pic reads nil")
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 100), title: "周深 大鱼", pic: "https://i0.hdslb.com/bfs/archive/cover.jpg", defaults: defaults)
        precondition(LocalPlayHistory.pic(for: "BV1d6Et6WE8E", defaults: defaults) == "https://i0.hdslb.com/bfs/archive/cover.jpg", "record saves the pic beside the tally entry")
        precondition(LocalPlayHistory.title(for: "BV1d6Et6WE8E", defaults: defaults) == "周深 大鱼", "the pic path leaves the title untouched")
        LocalPlayHistory.record(bvid: "BV1d6Et6WE8E", at: Date(timeIntervalSince1970: 200), title: "重播", pic: "https://i0.hdslb.com/bfs/archive/new.jpg", defaults: defaults)
        precondition(LocalPlayHistory.pic(for: "BV1d6Et6WE8E", defaults: defaults) == "https://i0.hdslb.com/bfs/archive/new.jpg", "a replay overwrites the pic")
        LocalPlayHistory.remove(bvids: ["BV1d6Et6WE8E"], defaults: defaults)
        precondition(LocalPlayHistory.pic(for: "BV1d6Et6WE8E", defaults: defaults) == nil, "the removal strips the pic with the tally entry")
        LocalPlayHistory.record(bvid: "BV1xkAyfLwwv", at: Date(timeIntervalSince1970: 300), pic: "https://i0.hdslb.com/bfs/archive/orphan.jpg", defaults: defaults)
        precondition(LocalPlayHistory.pic(for: "BV1xkAyfLwwv", defaults: defaults) == "https://i0.hdslb.com/bfs/archive/orphan.jpg", "a pic-only record saves the snapshot")
        precondition(LocalPlayHistory.title(for: "BV1xkAyfLwwv", defaults: defaults) == nil, "a pic-only record saves no title")
        LocalPlayHistory.remove(bvids: ["BV1xkAyfLwwv"], defaults: defaults)
        precondition(LocalPlayHistory.pic(for: "BV1xkAyfLwwv", defaults: defaults) == nil, "removing strips the pic even without a title")
        LocalPlayHistory.savePic("孤儿封面", for: "BV11113zgENH", defaults: defaults)
        LocalPlayHistory.remove(bvids: ["BV11113zgENH"], defaults: defaults)
        precondition(LocalPlayHistory.pic(for: "BV11113zgENH", defaults: defaults) == "孤儿封面", "removing an absent tally key skips the pic strip")
        LocalPlayHistory.record(bvid: "BV1GtW7pLDs2", at: Date(timeIntervalSince1970: 400), defaults: defaults)
        precondition(LocalPlayHistory.pic(for: "BV1GtW7pLDs2", defaults: defaults) == nil, "a record without a pic saves no snapshot")
        LocalPlayHistory.clearAll(defaults: defaults)
        precondition(LocalPlayHistory.pic(for: "BV11113zgENH", defaults: defaults) == nil, "clearing history takes the pic table too")
    }

    /// Search history (LocalSearchHistory): a repeat term moves to the
    /// front, the list caps at its limit, blank terms record nothing, and
    /// the round-trip through UserDefaults plus the clear keeps the store
    /// sane.
    static func searchHistoryChecks() {
        var history = LocalSearchHistory.updated([], with: "  ")
        precondition(history.isEmpty, "blank terms record nothing")
        history = LocalSearchHistory.updated(history, with: "周深")
        history = LocalSearchHistory.updated(history, with: "lofi")
        history = LocalSearchHistory.updated(history, with: "周深")
        precondition(history == ["周深", "lofi"], "a repeat term moves to the front without duplicating")
        for index in 0..<12 { history = LocalSearchHistory.updated(history, with: "term\(index)") }
        precondition(history.count == LocalSearchHistory.limit, "the history caps at the limit")
        precondition(history.first == "term11", "the newest term leads the capped list")
        precondition(!history.contains("周深"), "the cap evicts the oldest terms")
        let suite = "coretest.searchhistory.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalSearchHistory.all(defaults: defaults).isEmpty, "fresh search history is empty")
        LocalSearchHistory.save(history, defaults: defaults)
        precondition(LocalSearchHistory.all(defaults: defaults) == history, "the history round-trips through defaults")
        LocalSearchHistory.clearAll(defaults: defaults)
        precondition(LocalSearchHistory.all(defaults: defaults).isEmpty, "clearing search history empties the store")
    }

    /// Per-row ✕ on recent searches (LocalSearchHistory.removing): one
    /// term drops while the rest keep their order, an absent term is a
    /// no-op the caller can skip, the last term empties the list, and a
    /// removed term can come back at the front through the record path.
    static func playSearchHistoryRemoveChecks() {
        let history = ["周深", "lofi", "陈奕迅"]
        precondition(LocalSearchHistory.removing("lofi", from: history) == ["周深", "陈奕迅"], "removing a middle term keeps the survivors in order")
        precondition(LocalSearchHistory.removing("缺席词", from: history) == history, "removing an absent term returns the list unchanged")
        precondition(LocalSearchHistory.removing("周深", from: ["周深"]) == [], "removing the last term empties the list")
        var updated = LocalSearchHistory.removing("陈奕迅", from: history)
        updated = LocalSearchHistory.updated(updated, with: "陈奕迅")
        precondition(updated == ["陈奕迅", "周深", "lofi"], "a removed term re-records at the front")
    }

    /// The History page's search field (LocalPlayHistory.filtering): a
    /// CJK substring matches the rendered title, ASCII folds case, a
    /// bvid query matches the raw id, a blank query hands back the
    /// caller's recency order untouched, and nothing matches to empty.
    static func playHistorySearchChecks() {
        let bvids = ["BV1aa", "BV1bb", "BV1cc"]
        let titles = [
            "BV1aa": "周杰伦 晴天",
            "BV1bb": "Lofi Beats",
            "BV1cc": "历史快照样例",
        ]
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, query: "晴天") == ["BV1aa"], "a CJK substring matches the rendered title")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, query: "LOFI") == ["BV1bb"], "an ASCII query folds case against the title")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, query: "bv1cc") == ["BV1cc"], "a bvid query matches the raw id case-folded")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, query: "   ") == bvids, "a blank query hands back the recency order untouched")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, query: "缺席词") == [], "no match filters to empty")
        precondition(LocalPlayHistory.filtering(bvids: ["BV1dd"], titles: [:], query: "任意") == [], "a row without a title never matches a text query")
    }

    /// The artist arm of the History search (feat 33: 搜歌手名翻出听过的
    /// 歌): a queue-resolved artist maps its row in, the match folds case
    /// like the title arm, a row without an artist entry stays title-only,
    /// and the legacy two-argument call keeps the artist arm inert.
    static func playHistoryArtistChecks() {
        let bvids = ["BV1aa", "BV1bb", "BV1cc"]
        let titles = ["BV1aa": "晴天", "BV1bb": "Lofi Beats", "BV1cc": "历史快照样例"]
        let artists = ["BV1aa": "周杰伦", "BV1bb": "Lofi Girl"]
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, artists: artists, query: "周杰伦") == ["BV1aa"], "a CJK artist query matches the queue-resolved row")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, artists: artists, query: "lofi girl") == ["BV1bb"], "an ASCII artist query folds case")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, artists: artists, query: "lofi") == ["BV1bb"], "a query matching both a title and an artist keeps the single row")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, artists: artists, query: "历史快照") == ["BV1cc"], "an orphan row without an artist entry still matches its title")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, artists: artists, query: "缺席歌手") == [], "an artist-only miss filters to empty")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, artists: ["BV1aa": "周杰伦"], query: "lofi girl") == [], "a row outside the artist map never matches")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, query: "周杰伦") == [], "the legacy call keeps the artist arm inert")
        precondition(LocalPlayHistory.filtering(bvids: bvids, titles: titles, artists: artists, query: "  ") == bvids, "a blank query still hands back the recency order untouched")
    }

    static func catalogRefreshChecks() {
        let current = DemoTrack.bilibiliSample
        func copy(_ title: String, bvid: String, cid: UInt64) -> DemoTrack {
            DemoTrack(title: title, artist: current.artist, artworkURL: current.artworkURL,
                      lyrics: current.lyrics, bilibiliURL: current.bilibiliURL, bvid: bvid, cid: cid,
                      duration: current.duration, version: current.version, lyricsTranslation: current.lyricsTranslation)
        }
        let other = copy("Other", bvid: "BVother", cid: 0)
        let newer = copy("Updated", bvid: current.bvid, cid: current.cid)
        let secondPage = copy("Page two", bvid: current.bvid, cid: current.cid + 1)
        let existing = [current, other, current]
        let updated = DemoTrack.mergingCatalog([newer, secondPage, secondPage], into: existing, addingNewTracks: true)
        precondition(updated.map(\.mediaID) == existing.map(\.mediaID) + [secondPage.mediaID])
        precondition(updated.map(\.title) == ["Updated", other.title, "Updated", "Page two"])
        precondition(updated[0].lyricsTranslation.count == current.lyricsTranslation.count)
        // false 分支: 只刷 mediaID 命中行的元数据, 不匹配的新行不得追加
        let metaOnly = copy("MetaOnly", bvid: current.bvid, cid: current.cid)
        let refreshed = DemoTrack.mergingCatalog([metaOnly, copy("Fresh", bvid: "BVnew", cid: 9)], into: existing, addingNewTracks: false)
        precondition(refreshed.map(\.mediaID) == existing.map(\.mediaID), "refresh-only keeps the queue order and length")
        precondition(refreshed.map(\.title) == ["MetaOnly", other.title, "MetaOnly"], "matched rows refresh, unmatched rows append nothing")
    }

    /// 自动连播 (BiliRelated + the radio/buvid stores): the related rail's
    /// real shape (bvid/title/duration/pic/owner.name), bvid-less rows drop
    /// out, the view payload's cid accepts both spellings, and the persisted
    /// source title and device cookie round-trip on an isolated defaults suite.
    static func relatedRadioChecks() async {
        let related = """
        {"code":0,"data":[
          {"bvid":"BV12eA8znEqj","title":"金玉良缘 完整版","cid":"38935396652","duration":214,"pic":"http://i0.hdslb.com/bfs/archive/14ae3046064b1d7bdc654b2f0a02045ed909c56d.jpg","owner":{"mid":1387087474,"name":"养一只狸猫"}},
          {"bvid":"","title":"缺 bvid 的行","duration":10,"pic":"","owner":{"mid":1,"name":"x"}}
        ]}
        """
        let archives = BiliRelated.decodeArchives(Data(related.utf8)) ?? []
        let candidates = archives.compactMap(\.item)
        precondition(candidates.count == 1, "bvid-less rows must drop out")
        precondition(candidates[0].bvid == "BV12eA8znEqj", "the row's bvid must survive")
        precondition(candidates[0].author == "养一只狸猫", "owner.name is the artist")
        precondition(candidates[0].durationSeconds == 214, "duration is seconds")
        precondition(candidates[0].pic?.host?.hasSuffix("hdslb.com") == true, "the rail's pic is the cover")
        precondition(BiliRelated.decodeArchives(Data("{\"code\":-503}".utf8)) == nil, "a rejected payload fails decoding")
        precondition(BiliRelated.decodeArchives(Data("{\"data\":[{\"bvid\":\"BV1\"}]}".utf8)) == nil, "code is required even with rows")

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [RadioCIDFixture.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let client = BiliDirectClient(session: session)
        let recommendations = try? await client.radioRows(bvid: "BVSeed")
        precondition(recommendations?.map(\.item.bvid) == ["BVReady"], "skip the seed, multi-part and unavailable entries")
        let direct = await client.radioCID(for: archives[0])
        precondition(direct == 38935396652, "a related row with a cid needs no view lookup")
        let missing = Data(#"{"code":0,"data":[{"bvid":"BVFallback","title":"fallback","cid":0}]}"#.utf8)
        let fallbackArchives = BiliRelated.decodeArchives(missing) ?? []
        precondition(fallbackArchives.first?.item?.bvid == "BVFallback", "missing cid keeps a radio candidate")
        let fallback = await client.radioCID(for: fallbackArchives[0])
        precondition(fallback == 123, "missing cid resolves via the view API")

        // The view payload's cid: this API spells numbers, Postgres int8
        // spells quoted strings — both must decode.
        precondition(BiliRelated.parseViewCid(Data("{\"code\":0,\"data\":{\"cid\":38935396652}}".utf8)) == 38935396652, "numeric cid decodes")
        precondition(BiliRelated.parseViewCid(Data("{\"code\":0,\"data\":{\"cid\":\"38935396652\"}}".utf8)) == 38935396652, "quoted cid decodes")
        precondition(BiliRelated.parseViewCid(Data("{\"code\":0}".utf8)) == nil, "a missing cid stays nil")
        precondition(BiliRelated.parseViewCid(Data("{\"code\":-503}".utf8)) == nil, "a rejected view payload stays nil")

        let relatedURL = BiliRelated.requestURL(bvid: "BV1d6Et6WE8E", limit: 8)?.absoluteString ?? ""
        precondition(relatedURL.contains("archive/related") && relatedURL.contains("bvid=BV1d6Et6WE8E") && relatedURL.contains("ps=8"), "related URL shape")
        let viewURL = BiliRelated.viewRequestURL(bvid: "BV1d6Et6WE8E")?.absoluteString ?? ""
        precondition(viewURL.contains("x/web-interface/view") && viewURL.contains("bvid=BV1d6Et6WE8E"), "view URL shape")

        let suite = "coretest.radio.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        LocalRadioStore.saveSeedTitle("示例", defaults: defaults)
        precondition(LocalRadioStore.seedTitle(defaults: defaults) == "示例")
        LocalRadioStore.saveSeedTitle(nil, defaults: defaults)
        precondition(LocalRadioStore.seedTitle(defaults: defaults) == nil)

        precondition(LocalBuvidStore.buvid(defaults: defaults) == nil, "no cookie minted yet")
        let minted = LocalBuvidStore.ensure(defaults: defaults)
        precondition(!minted.isEmpty && minted.hasSuffix("infoc"), "the minted cookie carries the site suffix")
        precondition(LocalBuvidStore.ensure(defaults: defaults) == minted, "the cookie is stable for the install's lifetime")

        let relatedBvids = ["BVR1", "BVQ", "BVR2", "BVD", "BVR3"]
        let admissions = PlaybackState.recommendations(relatedBvids, excluding: ["BVQ"], limit: 5, bvid: \.self)
        precondition(admissions == ["BVR1", "BVR2", "BVD", "BVR3"], "queued candidates never queue, order survives")
        precondition(PlaybackState.recommendations(relatedBvids, excluding: [], limit: 5, bvid: \.self).count == 5, "nothing excluded, everything admits")
        precondition(PlaybackState.recommendations(["BVD"], excluding: ["BVD"], limit: 5, bvid: \.self) == [], "a queued bvid still drops out")
    }

    static func playlistSuggestionAdmissionsChecks() {
        let candidates = ["BVS1", "BVS2", "BVS1", "BVS3", "BVS2", "BVS4", "BVS5", "BVS6", "BVS7", "BVS8", "BVS9"]
        let admissions = PlaybackState.recommendations(
            candidates, excluding: ["BVS3", "BVS4"], limit: 8, bvid: \.self)
        precondition(admissions == ["BVS1", "BVS2", "BVS5", "BVS6", "BVS7", "BVS8", "BVS9"], "excluded and duplicate candidates drop, admitted order survives")
        precondition(PlaybackState.recommendations(candidates, excluding: [], limit: 3, bvid: \.self) == ["BVS1", "BVS2", "BVS3"], "the shelf truncates to the limit after dedupe")
        precondition(PlaybackState.recommendations(candidates, excluding: [], limit: 0, bvid: \.self) == [], "a zero limit shelves nothing")
        precondition(PlaybackState.recommendations([], excluding: [], limit: 8, bvid: \.self) == [], "no candidates shelves nothing")
    }

    /// feat 136 合集存为歌单 (LocalPlaylistStore.uniqueName)：空闲名原样
    /// 返回；重名从 " (2)" 起找第一个空位，跳过被占的后缀；前后空白收敛
    /// 成 trimmed 再比对；空白名原样返回（落表侧的空名守卫自处理）。
    static func uniquePlaylistNameChecks() {
        precondition(LocalPlaylistStore.uniqueName(for: "夜跑", existing: []) == "夜跑", "a free name passes through untouched")
        precondition(LocalPlaylistStore.uniqueName(for: "夜跑", existing: ["晨跑"]) == "夜跑", "a name colliding with nothing passes through")
        precondition(LocalPlaylistStore.uniqueName(for: "夜跑", existing: ["夜跑"]) == "夜跑 (2)", "a taken name moves to the (2) suffix")
        precondition(LocalPlaylistStore.uniqueName(for: "夜跑", existing: ["夜跑", "夜跑 (2)"]) == "夜跑 (3)", "the suffix walk skips occupied seats")
        precondition(LocalPlaylistStore.uniqueName(for: "夜跑", existing: ["夜跑", "夜跑 (2)", "夜跑 (3)", "夜跑 (5)"]) == "夜跑 (4)", "the first free suffix wins over the highest")
        precondition(LocalPlaylistStore.uniqueName(for: "  夜跑  ", existing: ["夜跑"]) == "夜跑 (2)", "surrounding whitespace trims before the collision check")
        precondition(LocalPlaylistStore.uniqueName(for: "  夜跑  ", existing: []) == "夜跑", "whitespace-only surroundings trim on a free name too")
        precondition(LocalPlaylistStore.uniqueName(for: "   ", existing: ["晨跑"]) == "", "a blank name stays blank for the caller's guard")
    }

    /// Playback-mode persistence (LocalPlaybackModeStore): the repeat mode
    /// and shuffle flag survive a round trip, and a corrupted repeat entry
    /// falls back to automatic recommendations like a fresh install.
    static func playbackModeChecks() {
        let suite = "coretest.mode.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaybackModeStore.repeatMode(defaults: defaults) == .off, "a fresh install continues with related songs")
        precondition(!LocalPlaybackModeStore.isShuffleOn(defaults: defaults), "a fresh install starts unshuffled")

        defaults.set(false, forKey: "local_radio_on")
        precondition(LocalPlaybackModeStore.repeatMode(defaults: defaults) == .off, "legacy radio toggle is ignored")
        LocalPlaybackModeStore.save(repeat: .all, defaults: defaults)
        precondition(LocalPlaybackModeStore.repeatMode(defaults: defaults) == .all, "explicit list repeat persists")
        LocalPlaybackModeStore.save(repeat: .one, defaults: defaults)
        LocalPlaybackModeStore.save(shuffle: true, defaults: defaults)
        precondition(LocalPlaybackModeStore.repeatMode(defaults: defaults) == .one, "repeat-one persists")
        precondition(LocalPlaybackModeStore.isShuffleOn(defaults: defaults), "shuffle persists")

        defaults.set("corrupt", forKey: LocalPlaybackModeStore.repeatKey)
        precondition(LocalPlaybackModeStore.repeatMode(defaults: defaults) == .off, "a corrupted entry uses the default")

        LocalPlaybackModeStore.save(repeat: .off, defaults: defaults)
        precondition(LocalPlaybackModeStore.repeatMode(defaults: defaults) == .off, "repeat-off persists")
        LocalPlaybackModeStore.save(shuffle: false, defaults: defaults)
        precondition(!LocalPlaybackModeStore.isShuffleOn(defaults: defaults), "shuffle clears")
    }

    /// Volume persistence (LocalVolumeStore): the saved loudness round-trips,
    /// and absent or out-of-range entries read as nil so the model keeps 1.0.
    static func volumeChecks() {
        let suite = "coretest.volume.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalVolumeStore.volume(defaults: defaults) == nil, "no volume stored yet")
        LocalVolumeStore.save(0.6, defaults: defaults)
        precondition(LocalVolumeStore.volume(defaults: defaults) == 0.6, "the saved volume round-trips")
        LocalVolumeStore.save(2.0, defaults: defaults)
        precondition(LocalVolumeStore.volume(defaults: defaults) == nil, "an out-of-range entry reads as unstored")
        LocalVolumeStore.save(0.0, defaults: defaults)
        precondition(LocalVolumeStore.volume(defaults: defaults) == 0.0, "zero is a valid volume")
    }

    /// Lyrics font scale (LyricScale + LocalLyricScaleStore): the three-step
    /// cycle and the point sizes the LyricsView multiplies, and the persisted
    /// step round-trips while off-grid entries read as unstored.
    static func lyricScaleChecks() {
        precondition(LyricScale.steps == [1.0, 1.25, 1.5], "three fixed steps")
        precondition(LyricScale.steps.map { LyricScale.label(for: $0) } == ["标准", "大", "特大"])
        precondition(LyricScale.fontSize(for: 1.0) == 27)
        precondition(LyricScale.fontSize(for: 1.25) == 33.75)
        precondition(LyricScale.translationSize(for: 1.5) == 24)
        precondition(LyricScale.opacity(distance: 0) == 1.0)
        precondition(LyricScale.opacity(distance: 1) == 0.58)
        precondition(LyricScale.opacity(distance: 2) == 0.46)
        precondition(LyricScale.opacity(distance: 9) == 0.38)

        let cue = LyricLine(time: "00:02.50", text: "  ♪ ♫️ 示例♪文字！ ♬🎵 ")
        precondition(LyricLine.displayText(cue.text) == "示例♪文字！")
        precondition(cue.seconds == 2.5 && cue.text.hasPrefix("  ♪"), "preserve the source and seek time")
        precondition(LyricLine.displayText("🎵第一行🎶\n♩\n🎼 第二行 ♫") == "第一行\n第二行")
        precondition(LyricLine.displayText(" ♪️ 🎶 ") == "")
        precondition(LyricLine.displayText("《示例》…") == "《示例》…")

        precondition(PlaybackState.keepsScreenAwake(foreground: true, lyricsVisible: true, videoPlaying: false),
                     "reading paused lyrics keeps the display awake")
        precondition(!PlaybackState.keepsScreenAwake(foreground: true, lyricsVisible: false, videoPlaying: false),
                     "leaving lyrics restores normal audio auto-lock")
        precondition(PlaybackState.keepsScreenAwake(foreground: true, lyricsVisible: false, videoPlaying: true))
        precondition(!PlaybackState.keepsScreenAwake(foreground: false, lyricsVisible: true, videoPlaying: true))
        precondition(!PlaybackState.keepsScreenAwake(foreground: false, lyricsVisible: true, videoPlaying: false))

        let suite = "coretest.lyricscale.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalLyricScaleStore.scale(defaults: defaults) == nil, "no scale stored yet")
        LocalLyricScaleStore.save(1.5, defaults: defaults)
        precondition(LocalLyricScaleStore.scale(defaults: defaults) == 1.5, "the step persists")
        defaults.set(1.7, forKey: LocalLyricScaleStore.storageKey)
        precondition(LocalLyricScaleStore.scale(defaults: defaults) == nil, "an off-grid entry reads as unstored")

        // The plain clock: the active line is the last one at or before the
        // playhead, picked by binary search over exact seconds.
        var state = PlaybackState(duration: 60, lyricTimes: [5, 15, 25])
        state.seek(progress: 0.25) // exactly 15.0s: binary-exact, no FP drift
        precondition(state.lyricIndex == 1, "the plain clock picks the current line")
    }

    /// Lyrics translation (YTM's lyrics translation): the sample's
    /// translated lines align with the original lines by shared seconds,
    /// a pre-translation cache without the key still decodes, and the
    /// on/off preference defaults to on and persists.
    static func lyricsTranslationChecks() {
        let sample = DemoTrack.bilibiliSample
        precondition(!sample.lyricsTranslation.isEmpty, "the sample ships translation data")
        precondition(sample.lyricsTranslation.count == sample.lyrics.count, "the sample translates every line")
        let originalSeconds = sample.lyrics.map(\.seconds)
        for translated in sample.lyricsTranslation {
            precondition(originalSeconds.contains(translated.seconds),
                         "each translated line lands on an original timestamp")
        }
        // The rendered lookup (LyricsView builds the same dictionary): a
        // seconds key resolves to exactly one translated text.
        let bySeconds = Dictionary(sample.lyricsTranslation.map { ($0.seconds, $0.text) },
                                   uniquingKeysWith: { first, _ in first })
        precondition(bySeconds[0] == "Even a match made in heaven", "the first line translates")
        precondition(bySeconds.count == sample.lyricsTranslation.count, "no timestamp collides")

        let roundTrip = try! JSONDecoder().decode(DemoTrack.self, from: try! JSONEncoder().encode(sample))
        precondition(roundTrip.lyricsTranslation.map(\.text) == sample.lyricsTranslation.map(\.text),
                     "translation lines survive the queue round-trip")

        let suite = "coretest.lyricstranslation.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LyricsTranslationPreference.isOn(defaults: defaults), "an untouched install reads on")
        LyricsTranslationPreference.set(false, defaults: defaults)
        precondition(!LyricsTranslationPreference.isOn(defaults: defaults), "an explicit off persists")
        LyricsTranslationPreference.set(true, defaults: defaults)
        precondition(LyricsTranslationPreference.isOn(defaults: defaults), "switching back on persists")
    }

    /// Share-link time stamps (TrackLink.timeStamped): the ?t= query
    /// item lands on queryless URLs, merges into existing queries, replaces
    /// a stale stamp instead of stacking, and zero/negative or unparseable
    /// inputs return the URL untouched.
    static func bilibiliLinkChecks() {
        let plain = TrackLink.url(for: "BV1abc")
        let stamped = TrackLink.timeStamped(plain, at: 204.7)
        precondition(stamped.absoluteString == "https://www.bilibili.com/video/BV1abc?t=204", "a queryless link gains ?t=")
        let withQuery = TrackLink.url(for: "BV1abc", page: 2)
        let merged = TrackLink.timeStamped(withQuery, at: 60)
        precondition(merged.query?.contains("p=2") == true && merged.query?.contains("t=60") == true, "an existing query keeps its items")
        precondition(TrackLink.page(in: merged) == 2, "a timestamped part retains its page")
        let restamped = TrackLink.timeStamped(URL(string: "https://www.bilibili.com/video/BV1abc?t=10")!, at: 90)
        precondition(restamped.query == "t=90", "a stale stamp is replaced, not stacked")
        let invalidTimes: [Double?] = [nil, 0.5, 0, -3, .nan, .infinity, .greatestFiniteMagnitude]
        for time in invalidTimes {
            precondition(TrackLink.timeStamped(withQuery, at: time) == withQuery, "an invalid timestamp preserves the part link")
        }
        let readback = URLComponents(url: stamped, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "t" })?.value
        precondition(readback == "204", "the stamp parses back as plain seconds")
    }

    /// Listening stats (ListenStats): top tracks rank heaviest first with
    /// bvid-ascending ties and honor the cap, totals sum the tally, and the
    /// activity window counts distinct calendar days inside the trailing
    /// window on an injectable UTC calendar.
    /// 组合层钉测: ListeningReport init 把 19 个统计面从 ListenStats 纯函数
    /// 组装进一个快照, 串位 bug (title/artist 串位、minutes 漏映射 duration、
    /// 组合常量写死) 只有组合层能抓。
    static func listeningReportChecks() {
        // 三条收听: x 播 2 次 90s, y 播 1 次 30s, z 播 1 次 0s(零时长不进 minutes)
        let counts = ["x": 2, "y": 1, "z": 1]
        let dayA = Date(timeIntervalSince1970: 1_796_115_600) // 2026-12-01 09:00 UTC
        let dayB = Date(timeIntervalSince1970: 1_796_248_800) // 2026-12-02 22:00 UTC
        let dayC = Date(timeIntervalSince1970: 1_796_284_800) // 2026-12-03 08:00 UTC
        let history: [String: Double] = ["x": 1_796_115_600, "y": 1_796_248_800, "z": 1_796_284_800]
        let base = DemoTrack.bilibiliSample
        func track(_ title: String, _ artist: String, _ bvid: String, _ duration: Double) -> DemoTrack {
            DemoTrack(title: title, artist: artist, artworkURL: base.artworkURL,
                      lyrics: base.lyrics, bilibiliURL: base.bilibiliURL, bvid: bvid, cid: base.cid,
                      duration: duration, version: base.version, lyricsTranslation: base.lyricsTranslation)
        }
        let tracks = [
            "x": track("Tx", "AR", "x", 90.0),
            "y": track("Ty", "BY", "y", 30.0),
            "z": track("", "CZ", "zB0000000000EXT", 0.0),
        ]
        let now = Date(timeIntervalSince1970: 1_796_299_200) // 2026-12-03 12:00 UTC
        let r = ListeningReport(counts: counts, history: history, tracks: tracks, now: now)
        precondition(r.total == 4, "组合层 total 应为 4: \(r.total)")
        precondition(r.minutes == 3, "组合层 minutes 应为 210s/60=3: \(r.minutes)")
        precondition(r.activeDays == 3, "7 天窗三条收听都在: \(r.activeDays)")
        precondition(r.hourBins[8] == 1 && r.hourBins[9] == 1 && r.hourBins[22] == 1,
                     "小时桶应各有 1: \(r.hourBins)")
        precondition(r.weekdayBins.reduce(0, +) == 3, "星期桶总数 3: \(r.weekdayBins)")
        precondition(r.dayTrend.count == 14 && r.dayTrend.reduce(0, +) == 3, "14 天趋势 3: \(r.dayTrend)")
        precondition(r.monthBins.count == 12 && r.monthBins[11] == 3, "12 月趋势末格 3: \(r.monthBins)")
        precondition(r.streakDays == 3 && r.longestStreak == 3, "连续 3 天: \(r.streakDays)/\(r.longestStreak)")
        precondition(r.longestGap == 0, "收听日相邻无空档: \(String(describing: r.longestGap))")
        precondition(r.listeningDays == 3 && r.dailyAverage == 1, "跨度 3 天日均 1: \(String(describing: r.listeningDays))/\(r.dailyAverage)")
        precondition(r.firstListen == Date(timeIntervalSince1970: 1_796_083_200),
                     "firstListen 取 startOfDay: \(String(describing: r.firstListen))")
        precondition(r.lastListen == Date(timeIntervalSince1970: 1_796_256_000),
                     "lastListen 取 startOfDay: \(String(describing: r.lastListen))")
        precondition(r.allRows.map(\.bvid) == ["x", "y", "z"], "排行序 x>y>z: \(r.allRows.map(\.bvid))")
        precondition(r.allRows[0].title == "Tx" && r.allRows[0].artist == "AR",
                     "row0 映射不串位: \(r.allRows[0])")
        precondition(r.allRows[0].duration == 90 && r.allRows[1].duration == 30,
                     "duration 逐行落位: \(r.allRows.map(\.duration))")
        precondition(r.allRows[2].title == "" && r.allRows[2].artist == "CZ",
                     "空标题原样传递不走 fallback: \(r.allRows[2])")
        // 元组数组不 Equatable, 降级成 "name:count" 拼串逐项对齐
        precondition(r.artists.map { "\($0.name):\($0.count)" } == ["AR:2", "BY:1", "CZ:1"],
                     "艺人榜: \(r.artists)")
        precondition(r.countBuckets == [2, 1, 0, 0], "播放数桶: \(r.countBuckets)")
        precondition(r.uniqueTracks == 3, "去重曲目 3: \(r.uniqueTracks)")
        precondition(r.csv.hasPrefix("标题,艺人,播放次数,BV号") && r.csv.contains("Tx,AR,2,x")
                     && r.csv.contains("Ty,BY,1,y"), "CSV 导出面: \(r.csv.prefix(60))")
        // fallback 钉: track 缺席时标题用 bvid 前 12 位, 艺人空串
        let fb = ListeningReport.row(("wB0000000000XXXX", 1), track: nil)
        precondition(fb.title == "wB0000000000" && fb.artist == "", "缺 track fallback: \(fb)")
    }


    static func listenStatsChecks() {
        let tally = ["a": 1, "b": 3, "c": 3, "d": 1]
        precondition(ListenStats.topTracks(tally, limit: 3).map(\.bvid) == ["b", "c", "a"], "the cap keeps the heaviest with deterministic ties")
        precondition(ListenStats.topTracks(tally, limit: 10).count == 4, "an oversized cap returns every track")
        precondition(ListenStats.topTracks(tally, limit: 0).isEmpty, "a zero cap lists nothing")
        precondition(ListenStats.topTracks([:], limit: 5).isEmpty, "an empty tally lists nothing")
        precondition(ListenStats.totalPlays(tally) == 8, "the total sums every tally entry")
        precondition(ListenStats.totalPlays([:]) == 0, "an empty tally totals zero")

        // The recap's listening-minutes estimate: only known durations
        // contribute, zero/negative/missing durations are skipped, and the
        // total floors to whole minutes at the end.
        let durations = ["a": 180.0, "b": 30.0, "c": 0.0, "d": -5.0]
        precondition(ListenStats.totalMinutes(tally, durations: durations) == 4, "known durations sum and floor to minutes (a 180s + b 3×30s = 270s)")
        precondition(ListenStats.totalMinutes(tally, durations: [:]) == 0, "no durations means no minutes")
        precondition(ListenStats.totalMinutes([:], durations: durations) == 0, "no plays means no minutes")
        precondition(ListenStats.totalMinutes(tally, durations: ["z": 60.0]) == 0, "unknown tracks contribute nothing")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 12))!
        let history = [
            "a": calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 9))!.timeIntervalSince1970,
            "b": calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 23))!.timeIntervalSince1970,
            "c": calendar.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 8))!.timeIntervalSince1970
        ]
        precondition(ListenStats.activeDays(history: history, now: now, window: 7, calendar: calendar) == 2, "only days inside the window count, once each")
        precondition(ListenStats.activeDays(history: history, now: now, window: 365, calendar: calendar) == 3, "a wide window counts every day")
        precondition(ListenStats.activeDays(history: [:], now: now, window: 7, calendar: calendar) == 0, "no history means no active days")
        precondition(ListenStats.activeDays(history: history, now: now, window: 0, calendar: calendar) == 0, "a zero window lists nothing")

        // The stats page's top-artists aggregation: tally weights resolve
        // through the bvid→artist map and sum per artist, unresolved bvids
        // and zero counts contribute nothing, and ties break by name
        // ascending.
        let artistMap = ["a": "One", "b": "One", "c": "Two", "d": "Three"]
        precondition(ListenStats.topArtists(tally, artists: artistMap).map(\.name) == ["One", "Two", "Three"], "tally weights sum per resolved artist, heaviest first")
        precondition(ListenStats.topArtists(tally, artists: artistMap).map(\.count) == [4, 3, 1], "the artist sums match the tally weights")
        precondition(ListenStats.topArtists(["x": 2, "y": 2], artists: ["x": "Ann", "y": "Bob"]).map(\.name) == ["Ann", "Bob"], "equal counts break ties by name ascending")
        precondition(ListenStats.topArtists(["x": 5], artists: [:]).isEmpty, "an unresolved bvid forms no unknown bucket")
        precondition(ListenStats.topArtists(["x": 0], artists: ["x": "One"]).isEmpty, "a zero-count entry contributes nothing")
        precondition(ListenStats.topArtists([:], artists: artistMap).isEmpty, "an empty tally lists no artists")
    }

    /// feat 235 收听次数分布: 四桶计数——恰 1 / 恰 2 / 3–5 / 6+ 各几首
    /// 曲子 (0 计数键不算种, 边界 2 与 3、5 与 6 各归各桶)。
    static func countBucketsChecks() {
        let mixedTally = ["a": 1, "b": 2, "c": 3, "d": 3, "e": 6]
        precondition(ListenStats.countBuckets(mixedTally) == [1, 1, 2, 1], "each bucket counts its own tracks, 3-5 folds c and d together")
        precondition(ListenStats.countBuckets([:]) == [0, 0, 0, 0], "an empty tally fills every bucket with zero")
        precondition(ListenStats.countBuckets(["x": 0]) == [0, 0, 0, 0], "a zero-count key is no seed at all")
        precondition(ListenStats.countBuckets(["x": 2]) == [0, 1, 0, 0], "exactly 2 lands in its own bucket")
        precondition(ListenStats.countBuckets(["x": 3]) == [0, 0, 1, 0], "exactly 3 crosses the 2/3 gate into 3-5")
        precondition(ListenStats.countBuckets(["x": 5, "y": 6]) == [0, 0, 1, 1], "exactly 5 stays in 3-5 and 6 crosses into 6+")
        precondition(ListenStats.countBuckets(["x": 6, "y": 7]) == [0, 0, 0, 2], "the high tail folds into one bucket")
        precondition(ListenStats.countBuckets(["x": 999]) == [0, 0, 0, 1], "a huge count is still one track in 6+")
    }

    /// Loading a local playlist (PlaybackState.playlistOrder): catalog
    /// indices come back in the playlist's own order, dropped rows are the
    /// ones the catalog no longer carries, duplicates collapse to their
    /// first mention, and a repeated catalog bvid keeps its first slot.
    static func playlistOrderChecks() {
        let catalog = ["A", "B", "C", "D"]
        precondition(PlaybackState.playlistOrder(catalogBvids: catalog, wanted: ["C", "A"]) == [2, 0], "the playlist's own order wins over catalog order")
        precondition(PlaybackState.playlistOrder(catalogBvids: catalog, wanted: []) == [], "an empty playlist maps to nothing")
        precondition(PlaybackState.playlistOrder(catalogBvids: catalog, wanted: ["X"]) == [], "a row the catalog dropped folds out")
        precondition(PlaybackState.playlistOrder(catalogBvids: catalog, wanted: ["B", "X", "D"]) == [1, 3], "dropped rows fold out between kept ones")
        precondition(PlaybackState.playlistOrder(catalogBvids: catalog, wanted: ["A", "A", "C", "A"]) == [0, 2], "duplicate mentions keep one row each")
        precondition(PlaybackState.playlistOrder(catalogBvids: ["A", "B", "A", "C"], wanted: ["A"]) == [0], "a repeated catalog bvid keeps its first position")
        precondition(PlaybackState.playlistOrder(catalogBvids: [], wanted: ["A"]) == [], "an empty catalog maps nothing")
    }

    /// The queue sheet's duration summary (feat 165): the total rides the
    /// playback order, the remaining side starts at the current row and
    /// keeps its full length, out-of-range cursors and empty queues stay
    /// safe, and the label formats through the app clock (h:mm:ss past
    /// one hour).
    static func queueDurationSummaryChecks() {
        let durations: [Double] = [90, 120, 45]
        precondition(PlaybackState.queueDurationSummary(order: [0, 1, 2], durations: durations, currentIndex: 0).total == 255, "the total sums every row in the playback order")
        precondition(PlaybackState.queueDurationSummary(order: [0, 1, 2], durations: durations, currentIndex: 0).remaining == 255, "the remaining side from the first row keeps every row")
        precondition(PlaybackState.queueDurationSummary(order: [0, 1, 2], durations: durations, currentIndex: 1).remaining == 165, "the remaining side from a mid row keeps it plus the tail")
        precondition(PlaybackState.queueDurationSummary(order: [0, 1, 2], durations: durations, currentIndex: 2).remaining == 45, "the remaining side from the last row is that row alone")
        precondition(PlaybackState.queueDurationSummary(order: [0, 1, 2], durations: durations, currentIndex: 9).remaining == 0, "an out-of-range current index leaves nothing remaining")
        precondition(PlaybackState.queueDurationSummary(order: [0, 1, 2], durations: durations, currentIndex: 1).total == 255, "a mid-row cursor leaves the total whole")
        precondition(PlaybackState.queueDurationSummary(order: [], durations: [], currentIndex: 0).total == 0, "an empty queue sums to zero")
        precondition(PlaybackState.queueDurationSummary(order: [1, 0], durations: [10, 20], currentIndex: 0).total == 30, "a shuffled order still covers every row")
        precondition(PlaybackState.queueDurationSummary(order: [0, 1, 2], durations: [.nan, 60, .infinity], currentIndex: 0).total == 60, "non-finite durations contribute nothing to the total")
        precondition(PlaybackState.queueDurationSummary(order: [0, 1, 2], durations: [.nan, 60, .infinity], currentIndex: 0).remaining == 60, "non-finite durations contribute nothing to the remaining side")
        precondition(PlaybackState.queueDurationLabel(count: 3, total: 255, remaining: 165) == "共 3 首 · 总时长 4:15 · 剩余 2:45", "the label speaks count, total and remaining through the app clock")
        precondition(PlaybackState.queueDurationLabel(count: 2, total: 3780, remaining: 120).contains("1:03:00"), "a total past an hour rolls into h:mm:ss")
        precondition(PlaybackState.queueDurationLabel(count: 0, total: 0, remaining: 0).isEmpty, "an empty count speaks nothing")
        precondition(PlaybackState.queueDurationLabel(count: 3, total: 255, remaining: 165, isShuffle: true) == "共 3 首 · 总时长 4:15 · 剩余 2:45 · 随机播放中", "a shuffled queue tags the label with the shuffle badge")
        precondition(!PlaybackState.queueDurationLabel(count: 2, total: 3780, remaining: 120, isShuffle: false).contains("随机播放中"), "an unshuffled queue keeps the plain label")
        precondition(PlaybackState.queueDurationLabel(count: 0, total: 0, remaining: 0, isShuffle: true).isEmpty, "an empty count still speaks nothing even when shuffling")
    }

    /// feat 246 进度条右标剩余/总时长切换: remainingClockText 的 "-m:ss"
    /// 形态 (小时滚动沿 clockText, 向零取整), elapsed 越界钳 "-0:00",
    /// duration ≤ 0 与非 finite elapsed 回退 nil; scrubTailLabel 钉总开关
    /// 的 nil 回退总时长。
    static func remainingClockChecks() {
        precondition(PlaybackState.remainingClockText(elapsed: 0, duration: 200) == "-3:20", "no elapsed yet reads the whole duration as remaining")
        precondition(PlaybackState.remainingClockText(elapsed: 83, duration: 200) == "-1:57", "a mid-song elapsed reads the leftover tail")
        precondition(PlaybackState.remainingClockText(elapsed: 250, duration: 200) == "-0:00", "an elapsed past the end clamps to zero")
        precondition(PlaybackState.remainingClockText(elapsed: 200, duration: 200) == "-0:00", "the exact-end boundary clamps to zero too")
        precondition(PlaybackState.remainingClockText(elapsed: 0, duration: 3600) == "-1:00:00", "an hour of remaining rolls into h:mm:ss")
        precondition(PlaybackState.remainingClockText(elapsed: 0, duration: 0) == nil, "a zero duration hides the remaining form")
        precondition(PlaybackState.remainingClockText(elapsed: 0, duration: -5) == nil, "a negative duration hides the remaining form")
        precondition(PlaybackState.remainingClockText(elapsed: .infinity, duration: 200) == nil, "a non-finite elapsed hides the remaining form")
        precondition(PlaybackState.scrubTailLabel(showsRemaining: false, elapsed: 83, duration: 200) == "3:20", "the total form keeps the plain clock")
        precondition(PlaybackState.scrubTailLabel(showsRemaining: true, elapsed: 83, duration: 200) == "-1:57", "the remaining form flips the tail to negative")
        precondition(PlaybackState.scrubTailLabel(showsRemaining: true, elapsed: 0, duration: 0) == "0:00", "an unusable duration falls back to the plain clock")
    }

    /// Local playlist storage (LocalPlaylistStore): the CRUD round-trips
    /// through an isolated defaults suite — blank and duplicate creates are
    /// inert, toggle flips membership, reorder permutes the stored order,
    /// reorder of an unknown list is inert, rename carries the tracks with
    /// taken/blank/unknown/self targets inert, and delete removes the list.
    static func localPlaylistStoreChecks() {
        let suite = "coretest.playlist.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistStore.playlists(defaults: defaults).isEmpty, "no playlists stored yet")

        LocalPlaylistStore.create("", defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).isEmpty, "a blank name creates nothing")
        LocalPlaylistStore.create("夜跑", defaults: defaults)
        LocalPlaylistStore.create("夜跑", defaults: defaults)
        let afterCreate = LocalPlaylistStore.playlists(defaults: defaults)
        precondition(afterCreate.count == 1 && afterCreate[0].name == "夜跑" && afterCreate[0].bvids.isEmpty, "duplicate create is inert and the list starts empty")

        precondition(LocalPlaylistStore.toggle(bvid: "A", name: "夜跑", defaults: defaults), "toggle reports the add")
        LocalPlaylistStore.toggle(bvid: "B", name: "夜跑", defaults: defaults)
        LocalPlaylistStore.toggle(bvid: "C", name: "夜跑", defaults: defaults)
        precondition(LocalPlaylistStore.contains(bvid: "A", name: "夜跑", defaults: defaults), "contains sees membership")
        precondition(LocalPlaylistStore.toggle(bvid: "A", name: "夜跑", defaults: defaults) == false, "toggle reports the removal")
        LocalPlaylistStore.toggle(bvid: "A", name: "夜跑", defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["B", "C", "A"], "membership order is append order")

        LocalPlaylistStore.reorder(name: "夜跑", visibleBvids: ["A", "B", "C"], from: IndexSet(integer: 2), to: 0, defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["A", "B", "C"], "reorder permutes the stored order")
        LocalPlaylistStore.reorder(name: "夜跑", visibleBvids: ["A", "B", "C"], from: IndexSet(integersIn: 0...1), to: 3, defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["C", "A", "B"], "a block move lands past the tail")
        LocalPlaylistStore.reorder(name: "夜跑", visibleBvids: ["B", "C"], from: [1], to: 0, defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["B", "A", "C"], "the hidden song keeps its slot")
        LocalPlaylistStore.reorder(name: "夜跑", visibleBvids: ["B", "C"], from: [0], to: 2, defaults: defaults)

        LocalPlaylistStore.reorder(name: "不存在", visibleBvids: ["A"], from: IndexSet(integer: 0), to: 1, defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).count == 1, "reorder of an unknown list is inert")

        precondition(LocalPlaylistStore.append(bvids: ["D", "E", "D", ""], name: "夜跑", defaults: defaults) == 2, "bulk append reports only the newcomers")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["C", "A", "B", "D", "E"], "bulk append keeps the given order and skips repeats and blanks")
        precondition(LocalPlaylistStore.append(bvids: ["B", "F"], name: "夜跑", defaults: defaults) == 1, "a re-save reports only the tracks the list lacked")
        precondition(LocalPlaylistStore.append(bvids: ["G"], name: "不存在", defaults: defaults) == 0, "bulk append into an unknown list is inert")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["C", "A", "B", "D", "E", "F"], "the list holds every joined track exactly once")

        // Renames (YTM's playlist edit): the tracks ride along; taken,
        // blank, unknown and same-name targets stay inert.
        LocalPlaylistStore.create("晨骑", defaults: defaults)
        LocalPlaylistStore.rename(from: "不存在", to: "改名", defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).count == 2, "renaming an unknown list is inert")
        LocalPlaylistStore.rename(from: "夜跑", to: "晨骑", defaults: defaults)
        // 夜跑 (U+591C) sorts before 晨骑 (U+6668), so intact tracks under
        // 夜跑 prove the taken-target rename never ran.
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["C", "A", "B", "D", "E", "F"], "a rename onto a taken target is inert")
        LocalPlaylistStore.rename(from: "夜跑", to: "  ", defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["C", "A", "B", "D", "E", "F"], "a whitespace target is inert — the list is never stranded under a blank name")
        LocalPlaylistStore.rename(from: "夜跑", to: "夜跑", defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["C", "A", "B", "D", "E", "F"], "renaming onto itself leaves the list untouched")
        LocalPlaylistStore.rename(from: "夜跑", to: "通勤", defaults: defaults)
        let renamed = LocalPlaylistStore.playlists(defaults: defaults)
        precondition(renamed.map { $0.name } == ["晨骑", "通勤"], "the rename lands under the new name")
        precondition(renamed[1].bvids == ["C", "A", "B", "D", "E", "F"], "the renamed list keeps every track")

        LocalPlaylistStore.delete("通勤", defaults: defaults)
        LocalPlaylistStore.delete("晨骑", defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).isEmpty, "delete removes the lists")
    }

    /// Playlist merge (the 歌单合并 flow): the source's tracks join the
    /// target in source order with duplicates and blanks skipped, the
    /// source survives unless the caller drops it in the same write
    /// (an empty source drops too), and blank, unknown or self
    /// endpoints are inert. Codepoint order: 夜 (U+591C) < 晨 (U+6668)
    /// < 目 (U+76EE) < 源 (U+6E90).
    static func playlistMergeChecks() {
        let suite = "coretest.playlistmerge.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistStore.playlists(defaults: defaults).isEmpty, "no playlists stored yet")

        LocalPlaylistStore.create("目标", defaults: defaults)
        precondition(LocalPlaylistStore.merge(from: "源", into: "目标", deleteSource: false, defaults: defaults) == 0, "merging from an unknown source is inert")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).count == 1, "the failed merge created nothing")
        precondition(LocalPlaylistStore.merge(from: "目标", into: "目标", deleteSource: true, defaults: defaults) == 0, "a self-merge is inert")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).count == 1, "the self-merge did not drop the list")
        precondition(LocalPlaylistStore.merge(from: "", into: "目标", deleteSource: false, defaults: defaults) == 0, "a blank source is inert")
        precondition(LocalPlaylistStore.merge(from: "目标", into: "", deleteSource: false, defaults: defaults) == 0, "a blank target is inert")
        precondition(LocalPlaylistStore.merge(from: "目标", into: "不存在", deleteSource: false, defaults: defaults) == 0, "merging into an unknown target is inert")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).count == 1, "the unknown-target merge created nothing and kept the source")

        // The source order rides along; duplicates and blank tracks
        // stay out, and a re-merge of the same source changes nothing.
        LocalPlaylistStore.append(bvids: ["Y", "Z"], name: "目标", defaults: defaults)
        LocalPlaylistStore.create("源", defaults: defaults)
        LocalPlaylistStore.append(bvids: ["X", "", "Y", "X"], name: "源", defaults: defaults)
        precondition(LocalPlaylistStore.merge(from: "源", into: "目标", deleteSource: false, defaults: defaults) == 1, "only the newcomer actually joins")
        let merged = LocalPlaylistStore.playlists(defaults: defaults)
        // 源 (U+6E90) sorts before 目 (U+76EE) — name-ascending puts the
        // source list first even though the target was created earlier.
        precondition(merged.map { $0.name } == ["源", "目标"], "both lists survive a keep-source merge")
        precondition(merged[0].bvids == ["X", "Y"], "the source survives when deleteSource is false")
        precondition(merged[1].bvids == ["Y", "Z", "X"], "the merged tracks keep source order after the target's own")
        precondition(LocalPlaylistStore.merge(from: "源", into: "目标", deleteSource: false, defaults: defaults) == 0, "re-merging the same source is idempotent")
        precondition(LocalPlaylistStore.playlists(defaults: defaults)[1].bvids == ["Y", "Z", "X"], "the idempotent re-merge changed nothing")

        // Dropping the source happens in the same write as the join.
        LocalPlaylistStore.create("晨跑", defaults: defaults)
        LocalPlaylistStore.create("夜跑", defaults: defaults)
        LocalPlaylistStore.append(bvids: ["Z", "W", "V"], name: "夜跑", defaults: defaults)
        precondition(LocalPlaylistStore.merge(from: "晨跑", into: "目标", deleteSource: true, defaults: defaults) == 0, "an empty source joins nothing")
        let afterEmpty = LocalPlaylistStore.playlists(defaults: defaults)
        // 夜跑 (U+591C) < 源 (U+6E90) < 目标 (U+76EE); the keep-source
        // merge above still leaves 源 on the device.
        precondition(afterEmpty.map { $0.name } == ["夜跑", "源", "目标"], "dropping the source still removes an empty one")
        precondition(afterEmpty[2].bvids == ["Y", "Z", "X"], "the empty merge left the target untouched")
        precondition(LocalPlaylistStore.merge(from: "夜跑", into: "目标", deleteSource: true, defaults: defaults) == 2, "only the newcomers join the drop-source merge")
        let final = LocalPlaylistStore.playlists(defaults: defaults)
        precondition(final.map { $0.name } == ["源", "目标"], "the dropped source is gone in the same write")
        precondition(final[1].bvids == ["Y", "Z", "X", "W", "V"], "the dropped source's order rides after the existing ones")
    }

    /// Playlist deduplication (feat 98's 歌单去重, store domain): the
    /// wrapper returns the removed count, keeps the first occurrence of
    /// every track in stored order, is inert for blank names, unknown
    /// lists and duplicate-free lists (an empty plan writes nothing),
    /// and the identity closure normalizes before the match. The seed
    /// writes repeats straight into the storage key because append and
    /// toggle dedupe on the way in. Store-wrapper domain — the plan pure
    /// function itself is pinned by feat 98's playlistDeduplicationChecks.
    static func storeDeduplicateChecks() {
        let suite = "coretest.playlistdedup.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistStore.playlists(defaults: defaults).isEmpty, "no playlists stored yet")

        precondition(LocalPlaylistStore.deduplicate("", defaults: defaults) == nil, "a blank name is inert")
        precondition(LocalPlaylistStore.deduplicate("不存在", defaults: defaults) == nil, "deduplicating an unknown list is inert")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).isEmpty, "the inert dedups created nothing")

        LocalPlaylistStore.create("独奏", defaults: defaults)
        LocalPlaylistStore.append(bvids: ["A", "B"], name: "独奏", defaults: defaults)
        precondition(LocalPlaylistStore.deduplicate("独奏", defaults: defaults) == nil, "a duplicate-free list reports zero")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first?.bvids == ["A", "B"], "the empty plan wrote nothing")

        defaults.set(["混奏": ["A", "B", "A", "C", "B", "A"]], forKey: LocalPlaylistStore.storageKey)
        precondition(LocalPlaylistStore.deduplicate("混奏", defaults: defaults)?.removedCount == 3, "the count is the removed repeats")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first(where: { $0.name == "混奏" })?.bvids == ["A", "B", "C"], "first occurrences survive in order")

        defaults.set(["小写": ["A", "a", "A", "b"]], forKey: LocalPlaylistStore.storageKey)
        precondition(LocalPlaylistStore.deduplicate("小写", identity: { $0.lowercased() }, defaults: defaults)?.removedCount == 2, "the identity closure drives the match")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first(where: { $0.name == "小写" })?.bvids == ["A", "b"], "the first stored spelling survives normalization")
    }

    /// feat 185's remote merge and title upgrade, store side: both write
    /// only when the merged result actually differs (a no-op returns
    /// false and touches nothing), local-only rows lead the merged order,
    /// the remote timeline rides after with repeats and blanks dropped,
    /// and a non-blank title overwrites the snapshot while blank titles
    /// and blank bvids never land.
    static func localLikeRemoteMergeChecks() {
        let suite = "coretest.likeremote.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalLikeStore.mergeRemote([], defaults: defaults) == false, "merging nothing into an empty store changes nothing")
        precondition(LocalLikeStore.ordered(defaults: defaults).isEmpty, "the no-op merge wrote nothing")

        defaults.set(["B"], forKey: LocalLikeStore.storageKey)
        precondition(LocalLikeStore.mergeRemote(["A", "C"], defaults: defaults) == true, "newcomers report a write")
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["B", "A", "C"], "local-only rows lead, the remote timeline rides after")
        precondition(LocalLikeStore.mergeRemote(["A", "C"], defaults: defaults) == false, "re-merging the same rows is a no-op")

        defaults.set(["B"], forKey: LocalLikeStore.storageKey)
        precondition(LocalLikeStore.mergeRemote(["", "A", "", "A"], defaults: defaults) == true, "blank and repeated remote rows still leave something to write")
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["B", "A"], "blanks and repeats drop before the merge lands")
        precondition(LocalLikeStore.mergeRemote(["B"], defaults: defaults) == true, "a held row arriving from the remote side is a relocate, not a no-op")
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["A", "B"], "the remote timeline re-sorts its rows after the local-only lead")

        precondition(LocalLikeStore.upgradeTitles([], defaults: defaults) == false, "no rows means no write")
        defaults.set(["A": ""], forKey: LocalLikeStore.titlesKey)
        precondition(LocalLikeStore.upgradeTitles([("", "ignored"), ("A", "")], defaults: defaults) == false, "blank bvids and blank titles never land")
        precondition(LocalLikeStore.upgradeTitles([("A", "标题"), ("A", "标题")], defaults: defaults) == true, "a non-blank title upgrades the snapshot")
        precondition((defaults.object(forKey: LocalLikeStore.titlesKey) as? [String: String])?["A"] == "标题", "the snapshot landed under the bvid")
        precondition(LocalLikeStore.upgradeTitles([("A", "标题二")], defaults: defaults) == true, "a non-blank title overwrites even a filled snapshot")
        precondition((defaults.object(forKey: LocalLikeStore.titlesKey) as? [String: String])?["A"] == "标题二", "the overwrite replaced the old snapshot")
    }

    /// SongMatchHistoryStore.rewrite is the history page's single-row
    /// delete: whatever array is handed in lands verbatim — no appending,
    /// no reordering, and an emptied array clears the key outright.
    /// record's append-on-write shape is pinned separately.
    static func historyRewriteChecks() {
        let suite = "coretest.historyrewrite.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        let a = SongMatchHistoryEntry(title: "A", artist: nil, verdict: nil, timestamp: 1)
        let b = SongMatchHistoryEntry(title: "B", artist: nil, verdict: nil, timestamp: 2)
        SongMatchHistoryStore.rewrite([a, b], defaults: defaults)
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).map(\.title) == ["A", "B"], "the handed-in order is what lands")

        SongMatchHistoryStore.rewrite([b], defaults: defaults)
        let rows = SongMatchHistoryStore.ordered(defaults: defaults)
        precondition(rows.count == 1 && rows[0].title == "B", "the deleted row is gone and the survivor keeps its slot")

        SongMatchHistoryStore.rewrite([], defaults: defaults)
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).isEmpty, "an emptied table clears the storage key")
    }

    /// feat 170's baked-credential seeding gate: the self-test process
    /// itself runs with -autoTest, so the exemption branch is the one
    /// surface CI can pin — seeding must never fire here, whatever the
    /// baked value is. The positive path only runs in a plain launch.
    static func seedIfEmptyChecks() {
        let suite = "coretest.seedifempty.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(BiliBakedCredentials.seedIfEmpty(storageKey: "coretest.seed.a", baked: "real-baked-value", defaults: defaults) == false,
                     "the -autoTest process must never seed credentials")
        precondition(defaults.string(forKey: "coretest.seed.a") == nil, "the exempted seeding wrote nothing")
        precondition(BiliBakedCredentials.seedIfEmpty(storageKey: "coretest.seed.b", baked: "", defaults: defaults) == false,
                     "a blank baked value is inert even before the argument gate")
        precondition(defaults.string(forKey: "coretest.seed.b") == nil, "the blank seeding wrote nothing")
    }

    /// feat 252's sign-out round trip: perform clears both keys and sets
    /// the flag in one shot (hadAny reports what existed), a non-blank
    /// save on either key clears the flag again (re-holding credentials
    /// unblocks the baked seed), and a blank save leaves the flag alone.
    /// The seedIfEmpty flag-gate branch itself is unreachable in this
    /// -autoTest process (the argument gate returns first), so the gate
    /// is pinned through isSignedOut/save wiring instead.
    static func signOutChecks() {
        let suite = "coretest.signout.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(!BiliCredentialsSignOut.isSignedOut(defaults: defaults), "a fresh store is not signed out")

        precondition(BiliCredentialsSignOut.perform(defaults: defaults) == false, "signing out an empty store reports no held credentials")
        precondition(BiliCredentialsSignOut.isSignedOut(defaults: defaults), "signing out plants the flag even from empty")
        precondition(defaults.string(forKey: BiliSessdataKey.storageKey) == nil && defaults.string(forKey: BiliJctKey.storageKey) == nil, "signing out removed nothing but still reported clean")

        defaults.set("sess-a", forKey: BiliSessdataKey.storageKey)
        defaults.set("jct-b", forKey: BiliJctKey.storageKey)
        precondition(BiliCredentialsSignOut.perform(defaults: defaults) == true, "signing out a populated store reports held credentials")
        precondition(defaults.string(forKey: BiliSessdataKey.storageKey) == nil && defaults.string(forKey: BiliJctKey.storageKey) == nil, "signing out clears both credential keys")
        precondition(BiliCredentialsSignOut.isSignedOut(defaults: defaults), "the flag survives the populated sign-out")

        BiliSessdataKey.save("", defaults: defaults)
        precondition(BiliCredentialsSignOut.isSignedOut(defaults: defaults), "a blank save keeps the flag planted")
        BiliJctKey.save("", defaults: defaults)
        precondition(BiliCredentialsSignOut.isSignedOut(defaults: defaults), "a blank jct save keeps the flag planted")

        BiliJctKey.save("jct-c", defaults: defaults)
        precondition(!BiliCredentialsSignOut.isSignedOut(defaults: defaults), "a non-blank jct save clears the flag")
        precondition(defaults.string(forKey: BiliJctKey.storageKey) == "jct-c", "the non-blank save landed its value")
        BiliSessdataKey.save("sessdata= d", defaults: defaults)
        precondition(!BiliCredentialsSignOut.isSignedOut(defaults: defaults), "a non-blank sessdata save clears the flag again")
        precondition(defaults.string(forKey: BiliSessdataKey.storageKey) == "d", "the prefixed paste normalizes before landing")

        BiliCredentialsSignOut.clearFlag(defaults: defaults)
        precondition(!BiliCredentialsSignOut.isSignedOut(defaults: defaults), "clearing the flag on a flagless store is a no-op")
    }

    /// LocalLikeStore.add is the batch like entry: additions land in
    /// reversed row order (the last picked row leads), blank rows and
    /// in-batch repeats drop before the write, and a nil title never
    /// touches an existing snapshot because upgradeTitles blanks are
    /// filtered. Re-adding stored keys is a no-op write.
    static func likeAddChecks() {
        let suite = "coretest.likeadd.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalLikeStore.ordered(defaults: defaults).isEmpty, "a fresh like store is empty")

        LocalLikeStore.add([("C", "三"), ("B", "二")], defaults: defaults)
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["B", "C"], "the last picked row leads the batch")
        let titles = defaults.object(forKey: LocalLikeStore.titlesKey) as? [String: String] ?? [:]
        precondition(titles["B"] == "二" && titles["C"] == "三", "batch titles ride along with the write")

        defaults.set(["X"], forKey: LocalLikeStore.storageKey)
        LocalLikeStore.add([("", "空"), ("A", nil), ("A", "重")], defaults: defaults)
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["A", "X"], "a blank row drops and only one A survives the in-batch repeat")
        let titles2 = defaults.object(forKey: LocalLikeStore.titlesKey) as? [String: String] ?? [:]
        precondition(titles2["A"] == nil, "a nil title never plants a blank snapshot")

        let before = LocalLikeStore.ordered(defaults: defaults)
        LocalLikeStore.add([("A", "新"), ("X", "新")], defaults: defaults)
        precondition(LocalLikeStore.ordered(defaults: defaults) == before, "re-adding stored keys changes nothing")
    }

    /// Playlist pinning (feat 70's 置顶): pinned lists lead the read with
    /// the pinned group staying name-ascending regardless of pin order,
    /// unpinning restores the plain order, blank names are inert, rename
    /// carries the pin, delete and a drop-source merge consume it, and a
    /// stale pin name that outlives its list never invents a row.
    static func playlistPinChecks() {
        let suite = "coretest.playlistpin.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(PinnedPlaylistStore.pinnedNames(defaults: defaults).isEmpty, "a fresh pin set is empty")
        precondition(!PinnedPlaylistStore.toggle("", defaults: defaults), "a blank name never pins")
        precondition(PinnedPlaylistStore.pinnedNames(defaults: defaults).isEmpty, "the blank toggle wrote nothing")
        precondition(!PinnedPlaylistStore.isPinned("夜跑", defaults: defaults), "nothing is pinned yet")

        // Codepoint order: 夜 (U+591C) < 晨 (U+6668) < 通 (U+901A), so the
        // fresh store reads [夜跑, 晨骑, 通勤] and pinning the last-sorted
        // list proves the reorder.
        for name in ["夜跑", "晨骑", "通勤"] { LocalPlaylistStore.create(name, defaults: defaults) }
        precondition(LocalPlaylistStore.playlists(defaults: defaults).map { $0.name } == ["夜跑", "晨骑", "通勤"], "the unpinned store stays name-ascending")
        precondition(PinnedPlaylistStore.toggle("通勤", defaults: defaults), "pinning a live list reports true")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).map { $0.name } == ["通勤", "夜跑", "晨骑"], "the pinned list leads the read")
        precondition(PinnedPlaylistStore.toggle("夜跑", defaults: defaults), "a second pin joins the set")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).map { $0.name } == ["夜跑", "通勤", "晨骑"], "the pinned group stays name-ascending despite the pin order")
        precondition(!PinnedPlaylistStore.toggle("通勤", defaults: defaults), "unpinning reports false")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).map { $0.name } == ["夜跑", "晨骑", "通勤"], "unpinning restores the plain order")

        // Rename carries the pin; delete consumes it.
        PinnedPlaylistStore.toggle("晨骑", defaults: defaults)
        LocalPlaylistStore.rename(from: "晨骑", to: "午间", defaults: defaults)
        precondition(PinnedPlaylistStore.isPinned("午间", defaults: defaults) && !PinnedPlaylistStore.isPinned("晨骑", defaults: defaults), "the rename moves the pin to the new name")
        // 午 (U+5348) < 夜 (U+591C), so the renamed seat leads the pinned
        // group, not the second row.
        precondition(LocalPlaylistStore.playlists(defaults: defaults).map { $0.name } == ["午间", "夜跑", "通勤"], "the renamed list keeps its pinned seat")
        LocalPlaylistStore.delete("午间", defaults: defaults)
        precondition(!PinnedPlaylistStore.isPinned("午间", defaults: defaults), "deleting a list drops its pin")
        precondition(PinnedPlaylistStore.pinnedNames(defaults: defaults) == ["夜跑"], "only the surviving pin remains")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).map { $0.name } == ["夜跑", "通勤"], "the deleted list leaves the read")

        // A drop-source merge consumes the source's pin; the target keeps
        // its own.
        LocalPlaylistStore.create("源B", defaults: defaults)
        LocalPlaylistStore.append(bvids: ["X"], name: "源B", defaults: defaults)
        LocalPlaylistStore.create("目标B", defaults: defaults)
        LocalPlaylistStore.append(bvids: ["Y"], name: "目标B", defaults: defaults)
        PinnedPlaylistStore.toggle("源B", defaults: defaults)
        PinnedPlaylistStore.toggle("目标B", defaults: defaults)
        precondition(LocalPlaylistStore.merge(from: "源B", into: "目标B", deleteSource: true, defaults: defaults) == 1, "the merge joins the newcomer track")
        precondition(!PinnedPlaylistStore.isPinned("源B", defaults: defaults), "the consumed source loses its pin")
        precondition(PinnedPlaylistStore.isPinned("目标B", defaults: defaults), "the target keeps its own pin")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).map { $0.name } == ["夜跑", "目标B", "通勤"], "the merge survivor keeps its pinned seat")

        // A stale pin name with no list behind it is ignored by the read:
        // it neither invents a row nor shifts the surviving order. The
        // raw write also drops 目标B's pin, so the tail returns to plain
        // name order.
        defaults.set(["夜跑", "幽灵"], forKey: PinnedPlaylistStore.storageKey)
        // 目 (U+76EE) sorts before 通 (U+901A), so the unpinned tail is
        // codepoint order, not the lists' creation order.
        precondition(LocalPlaylistStore.playlists(defaults: defaults).map { $0.name } == ["夜跑", "目标B", "通勤"], "a stale pin name never invents a row")
    }

    /// Queue multi-select's 点赞 pill (PlaybackState.batchLikePlan): the
    /// only-add plan names just the checked tracks that are not liked yet,
    /// in queue order, deduped; liked rows and out-of-range indices drop
    /// instead of flipping or crashing. feat 185: the toast copy speaks
    /// 点赞 (收藏 is 178's fav folder).
    static func batchLikeChecks() {
        let bvids = ["A", "B", "A", "C", "D"]
        let emptySelection = PlaybackState.batchLikePlan(bvids: bvids, selected: [], liked: [])
        precondition(emptySelection.isEmpty, "an empty selection plans nothing")

        let allFresh = PlaybackState.batchLikePlan(bvids: bvids, selected: [0, 1, 2, 3, 4], liked: [])
        precondition(allFresh == ["A", "B", "C", "D"], "a full selection over a fresh queue likes every distinct bvid in queue order, deduped")

        let allLiked = PlaybackState.batchLikePlan(bvids: bvids, selected: [1, 3], liked: ["B", "C"])
        precondition(allLiked.isEmpty, "a selection over already-liked rows plans nothing — only-add, never flip")

        let mixed = PlaybackState.batchLikePlan(bvids: bvids, selected: [0, 1, 4], liked: ["A"])
        precondition(mixed == ["B", "D"], "the mixed batch plans just the fresh checked tracks in queue order, the liked one drops")

        let stale = PlaybackState.batchLikePlan(bvids: bvids, selected: [1, 9], liked: [])
        precondition(stale == ["B"], "an out-of-range index drops silently instead of crashing")

        let emptyToast = PlaybackState.batchLikeToast(count: 0)
        precondition(emptyToast == "已点赞 0 首", "the batch-like toast names the size even at zero")
        precondition(PlaybackState.batchLikeToast(count: 3) == "已点赞 3 首", "the batch-like toast counts the fresh likes")
    }

    /// feat 294 喜欢页多选的批量移出 (PlaybackState.batchUnlikePlan):
    /// the only-remove plan names just the already-liked keys, in the
    /// caller's order, deduped; unliked keys drop instead of being
    /// counted (a batch unlike over fresh rows is a no-op, never a flip).
    static func unlikePlanChecks() {
        let empty = PlaybackState.batchUnlikePlan(bvids: [], liked: [])
        precondition(empty.isEmpty, "an empty candidate list plans nothing")

        let allLiked = PlaybackState.batchUnlikePlan(bvids: ["A", "B", "C"], liked: ["A", "B", "C"])
        precondition(allLiked == ["A", "B", "C"], "a full liked set plans every key in caller order")

        let mixed = PlaybackState.batchUnlikePlan(bvids: ["A", "B", "A", "C"], liked: ["A", "C"])
        precondition(mixed == ["A", "C"], "the mixed batch keeps caller order, deduped; the unliked B drops silently")

        let freshOnly = PlaybackState.batchUnlikePlan(bvids: ["A", "B"], liked: [])
        precondition(freshOnly.isEmpty, "a batch over fresh rows plans nothing — only-remove, never an accidental flip")

        let duplicateLike = PlaybackState.batchUnlikePlan(bvids: ["A", "A", "A"], liked: ["A"])
        precondition(duplicateLike == ["A"], "repeated liked keys plan once")
    }

    /// feat 295 缓存页多选的批量删除计划 (batchCacheRemovePlan): the
    /// only-cached plan names just the on-disk keys, in the caller's
    /// order, deduped; stale keys (cleared or evicted after selection)
    /// drop instead of inflating the confirmation count.
    static func cacheRemovePlanChecks() {
        let first = StreamCache.TrackID(bvid: "BV1", cid: 1)
        let second = StreamCache.TrackID(bvid: "BV2", cid: 2)
        let third = StreamCache.TrackID(bvid: "BV3", cid: 3)

        let empty = PlaybackState.batchCacheRemovePlan([], cached: [])
        precondition(empty.isEmpty, "an empty candidate list plans nothing")

        let allCached = PlaybackState.batchCacheRemovePlan([first, second, third], cached: [first, second, third])
        precondition(allCached == [first, second, third], "a full cached set plans every key in caller order")

        let mixed = PlaybackState.batchCacheRemovePlan(
            [first, second, first, third], cached: [first, third])
        precondition(mixed == [first, third], "the mixed batch keeps caller order, deduped; the stale second drops silently")

        let staleOnly = PlaybackState.batchCacheRemovePlan([second], cached: [])
        precondition(staleOnly.isEmpty, "a batch over evicted rows plans nothing — only-cached, never a phantom deletion")

        let duplicateCached = PlaybackState.batchCacheRemovePlan([first, first, first], cached: [first])
        precondition(duplicateCached == [first], "repeated cached keys plan once")
    }

    /// feat 295 批量删除弹窗文案 (CacheSelectionDeletePrompt, mergeDeletePromptChecks
    /// 同族): 标题回显所选数让用户确认删多少, 说明讲清落盘缓存不可恢复的
    /// 真实销毁面, 确认键与行左滑菜单同词。
    static func cacheDeletePromptChecks() {
        precondition(PlaybackState.CacheSelectionDeletePrompt.confirmTitle(count: 3) == "删除 3 首所选缓存？", "the title echoes the batch size")
        precondition(PlaybackState.CacheSelectionDeletePrompt.confirmMessage(count: 3) == "将删除所选 3 首已下载缓存，不可恢复。", "the message states the real destruction surface")
        precondition(PlaybackState.CacheSelectionDeletePrompt.actionLabel() == "删除缓存", "the confirm key matches the row-swipe menu wording")
    }

    /// feat 318 喜欢页批量移出弹窗文案 (LikedBatchUnlikePrompt,
    /// cacheDeletePromptChecks 同族): 标题回显所选数让用户确认移出多少,
    /// 说明讲清本地镜像+B 站点赞一起取消、恢复要逐首重新点赞的真实
    /// 销毁面, 确认键与多选条移出按钮同词。
    static func likedBatchUnlikePromptChecks() {
        precondition(PlaybackState.LikedBatchUnlikePrompt.confirmTitle(count: 5) == "移出 5 首喜欢的歌曲？", "the title echoes the batch size")
        precondition(PlaybackState.LikedBatchUnlikePrompt.confirmMessage() == "将移出选中的全部歌曲并取消对应 B 站点赞，恢复需逐首重新点赞，不可恢复。", "the message states the real destruction surface: local mirror and Bilibili likes both go")
        precondition(PlaybackState.LikedBatchUnlikePrompt.actionLabel() == "移出", "the confirm key matches the multi-select bar button wording")
    }

    /// feat 296 缓存页清单投影 (cacheListPlan, LibrarySort 同族): 查询只收
    /// 标题命中 (大小写不敏感, 空白剥净后空串不过滤), size 档保持输入序
    /// (groupedSummaries 已按字节降序, 投影不再重排), title 档标题升序且
    /// 平局沿输入序稳定。title 档随家族走 localizedCaseInsensitiveCompare
    /// (50509457413 判例: 显式 zh_CN compare 是汉字先于拉丁的 ICU 脚本重排,
    /// [七里香, 同曲, Apple, banana], 与绿钉的拉丁前排两面相反, 已废除)。
    static func cacheListPlanChecks() {
        let apple = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BV1", cid: 1), title: "Apple", bytes: 100)
        let banana = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BV2", cid: 2), title: "banana", bytes: 200)
        let qilixiang = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BV3", cid: 3), title: "七里香", bytes: 300)
        let twin = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BV4", cid: 4), title: "同曲", bytes: 400)
        let rows = [qilixiang, apple, banana, twin]

        let identity = PlaybackState.cacheListPlan(rows, query: "", sort: .size)
        precondition(identity == rows, "an empty query at the size tier leaves the byte-descending input order alone")

        let blank = PlaybackState.cacheListPlan(rows, query: "   ", sort: .size)
        precondition(blank == rows, "a whitespace-only query trims to empty and filters nothing")

        let hit = PlaybackState.cacheListPlan(rows, query: "app", sort: .size)
        precondition(hit == [apple], "a case-insensitive query keeps only the title hit")

        let byTitle = PlaybackState.cacheListPlan(rows, query: "", sort: .title)
        precondition(byTitle == [apple, banana, qilixiang, twin], "the title tier fronts Latin (family localizedCaseInsensitiveCompare, runner collation), CJK trailing 七 qī < 同 tóng")

        let twinB = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BV5", cid: 5), title: "同曲", bytes: 500)
        let tie = PlaybackState.cacheListPlan([twin, twinB, apple], query: "", sort: .title)
        precondition(tie == [apple, twin, twinB], "Latin fronts, and the equal-title pair keeps input order (BV4 before BV5)")

        let noHit = PlaybackState.cacheListPlan(rows, query: "不存在", sort: .title)
        precondition(noHit.isEmpty, "a query matching nothing projects the empty shape")
    }

    /// feat 297 缓存页播放全部的成队计划 (cachePlaybackPlan,
    /// batchCacheRemovePlan 同族 only-cached 纪律): 只收曲库可解析的行,
    /// 孤儿/库中已删的键静默掉 (绝不入队假身份), 顺序沿传入序保序
    /// (播放全部吃当前搜索+排序投影, 投影已定序), 空集空出。
    static func cachePlaybackPlanChecks() {
        let first = StreamCache.TrackID(bvid: "BV1", cid: 1)
        let second = StreamCache.TrackID(bvid: "BV2", cid: 2)
        let orphan = StreamCache.TrackID(bvid: "BVo", cid: 3)
        let rows = [
            PlaybackState.CacheListRow(id: first, title: "01", bytes: 100),
            PlaybackState.CacheListRow(id: orphan, title: "BVo", bytes: 300),
            PlaybackState.CacheListRow(id: second, title: "02", bytes: 200),
        ]

        precondition(PlaybackState.cachePlaybackPlan([], playable: [first]).isEmpty, "an empty cache seeds the empty queue")

        let all = PlaybackState.cachePlaybackPlan([rows[0], rows[2]], playable: [first, second])
        precondition(all == [first, second], "fully playable rows queue in projection order exactly")

        let mixed = PlaybackState.cachePlaybackPlan(rows, playable: [first, second])
        precondition(mixed == [first, second], "the unresolvable row drops silently and the playable pair keeps its relative order")

        // all-orphan 面 = 三行全孤儿 = playable 集为空 (首拍误传 [orphan] 把孤儿
        // 宣告为可播, 计划按契约吐 [orphan] 恰证 filter 镜像无恙——错在钉与钉名
        // 自相矛盾, 不在实现)。
        precondition(PlaybackState.cachePlaybackPlan(rows, playable: []).isEmpty, "an all-orphan cache never seeds a phantom queue")

        // 重复行透传: CacheListRow 由 groupedSummaries 按 TrackID 分组产出, 结构上
        // 不会出现重复身份; 计划对重复形状保持透明, 去重所有权在 groupedSummaries。
        precondition(PlaybackState.cachePlaybackPlan([rows[0], rows[0]], playable: [first]) == [first, first], "duplicate rows pass through: dedupe ownership lives in groupedSummaries, not the plan")
    }

    /// feat 298 缓存时间档 (recent, 缓存时间新者前排) + 296 既有两档回归:
    /// query 先过滤后排序的合成序、平局沿输入序 (296 档平局同判)。
    static func cacheRecentSortChecks() {
        let t1 = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BV1", cid: 1), title: "01", bytes: 100, modified: Date(timeIntervalSince1970: 100))
        let t3 = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BV2", cid: 2), title: "02", bytes: 300, modified: Date(timeIntervalSince1970: 300))
        let t2 = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BV3", cid: 3), title: "03", bytes: 200, modified: Date(timeIntervalSince1970: 200))
        let rows = [t1, t3, t2]

        precondition(PlaybackState.cacheListPlan(rows, query: "", sort: .recent).map(\.id.cid) == [2, 3, 1], "recent sorts newest-first regardless of the size-descending input order")

        let tieA = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BVA", cid: 4), title: "aa", bytes: 100, modified: Date(timeIntervalSince1970: 500))
        let tieB = PlaybackState.CacheListRow(id: StreamCache.TrackID(bvid: "BVB", cid: 5), title: "bb", bytes: 200, modified: Date(timeIntervalSince1970: 500))
        precondition(PlaybackState.cacheListPlan([tieA, tieB], query: "", sort: .recent).map(\.id.cid) == [4, 5], "equal modified stamps keep the input order (296 tie idiom)")

        precondition(PlaybackState.cacheListPlan(rows + [tieA], query: "0", sort: .recent).map(\.id.cid) == [2, 3, 1], "query composes with recent: filter first, then newest-first over the survivors")

        precondition(PlaybackState.cacheListPlan(rows, query: "", sort: .size).map(\.id.cid) == [1, 2, 3], "size stays the groupedSummaries passthrough under the three-case switch")

        precondition(PlaybackState.CacheListRow(id: rows[0].id, title: "x", bytes: 9).modified == .distantPast, "memberwise default keeps legacy constructors reading .distantPast")
    }

    /// feat 298 查询面持久化 (LocalCacheListStore, 257 隔离套件同族):
    /// 缺席回落、往返保真、脏 rawValue 过滤。
    static func cacheListStoreChecks() {
        let name = "local-cache-list-store-checks"
        let suite = UserDefaults(suiteName: name)!
        suite.removePersistentDomain(forName: name)

        precondition(LocalCacheListStore.query(defaults: suite).isEmpty, "absent query reads empty")
        precondition(LocalCacheListStore.sort(defaults: suite) == .size, "absent sort falls back to size")

        LocalCacheListStore.save(.title, defaults: suite)
        LocalCacheListStore.save(query: "abc", defaults: suite)
        precondition(LocalCacheListStore.sort(defaults: suite) == .title, "round trip keeps the chosen tier")
        precondition(LocalCacheListStore.query(defaults: suite) == "abc", "round trip keeps the query text")

        suite.set("nonsense", forKey: LocalCacheListStore.sortStorageKey)
        precondition(LocalCacheListStore.sort(defaults: suite) == .size, "unknown rawValue reads as size, never a crash")

        suite.removePersistentDomain(forName: name)
    }

    /// feat 350 搜索查询面持久化 (LocalSearchFaceStore, 298 隔离套件
    /// 同族): 缺席回落、往返保真、脏 rawValue 过滤。kind 的宽容规则
    /// 单独钉——"users" 之外一切字符串都读回 .videos,字面量拼写漂移
    /// 不让查询面落到 UP主。
    static func searchFaceStoreChecks() {
        let name = "local-search-face-store-checks"
        let suite = UserDefaults(suiteName: name)!
        suite.removePersistentDomain(forName: name)

        precondition(LocalSearchFaceStore.term(defaults: suite).isEmpty, "absent term reads empty")
        precondition(LocalSearchFaceStore.duration(defaults: suite) == .all, "absent duration falls back to all")
        precondition(LocalSearchFaceStore.kind(defaults: suite) == .videos, "absent kind falls back to videos")

        LocalSearchFaceStore.save(term: "周杰伦", defaults: suite)
        LocalSearchFaceStore.save(duration: .mid10to30, defaults: suite)
        LocalSearchFaceStore.save(kind: .users, defaults: suite)
        precondition(LocalSearchFaceStore.term(defaults: suite) == "周杰伦", "round trip keeps the term text")
        precondition(LocalSearchFaceStore.duration(defaults: suite) == .mid10to30, "round trip keeps the duration tier")
        precondition(LocalSearchFaceStore.kind(defaults: suite) == .users, "round trip keeps the kind chip")

        suite.set("nonsense", forKey: LocalSearchFaceStore.durationStorageKey)
        suite.set("UpZhu", forKey: LocalSearchFaceStore.kindStorageKey)
        precondition(LocalSearchFaceStore.duration(defaults: suite) == .all, "unknown duration rawValue reads as all, never a crash")
        precondition(LocalSearchFaceStore.kind(defaults: suite) == .videos, "unknown kind string reads as videos, never UP主")

        LocalSearchFaceStore.save(duration: .all, defaults: suite)
        precondition(LocalSearchFaceStore.duration(defaults: suite) == .all, "saving the zero tier persists 0, not a key delete")

        suite.removePersistentDomain(forName: name)
    }

    /// feat 185: B站点赞列表合入本地序 (LocalLikeStore.merging): the
    /// remote rows are the authoritative like timeline, local-only rows
    /// (not pushed yet) front them, both sides dedupe and empty entries
    /// drop instead of occupying a row.
    static func likedMergeChecks() {
        let localOnly = LocalLikeStore.merging(remote: [], into: ["A", "B"])
        precondition(localOnly == ["A", "B"], "no remote rows leaves the local order alone")

        let remoteLeads = LocalLikeStore.merging(remote: ["R1", "R2"], into: ["A"])
        precondition(remoteLeads == ["A", "R1", "R2"], "local-only rows front, remote rows keep the API order behind them")

        let overlap = LocalLikeStore.merging(remote: ["R1", "A", "R2"], into: ["A", "B", "R1"])
        precondition(overlap == ["B", "R1", "A", "R2"], "rows known to both sides appear once at the remote position")

        let dirty = LocalLikeStore.merging(remote: ["R1", "", "R1"], into: ["", "A", "A"])
        precondition(dirty == ["A", "R1"], "empty and duplicate entries drop on both sides")
    }

    /// ①指令回删 (LocalLikeStore.reconciling): rows absent from the
    /// remote fetch but present in the sync journal come off the list —
    /// an unlike on B站 must not linger in the app. Local-only rows that
    /// were never confirmed (pending-push leg) stay put: no journal entry,
    /// no prune. Remote rows never get pruned and keep their API order.
    static func likedReconcileChecks() {
        let pruned = LocalLikeStore.reconciling(remote: ["A"], into: ["A", "B", "C"], synced: ["B", "C"])
        precondition(pruned.rows == ["A"], "journal-confirmed rows missing remotely come off")
        precondition(pruned.removed == ["B", "C"], "the removed list names exactly the pruned rows")

        let pending = LocalLikeStore.reconciling(remote: ["A"], into: ["A", "P"], synced: [])
        precondition(pending.rows == ["A", "P"], "unconfirmed local-only rows survive (pending push)")
        precondition(pending.removed.isEmpty, "nothing is pruned without a journal entry")

        let journalOnly = LocalLikeStore.reconciling(remote: ["R1", "R2"], into: ["A", "J", "R1", "R2"], synced: ["J", "X"])
        precondition(journalOnly.rows == ["A", "R1", "R2"], "a journal row the remote dropped is pruned even after a merge")
        precondition(journalOnly.removed == ["J"], "the removed list keeps to journal-confirmed rows")

        let dirty = LocalLikeStore.reconciling(remote: ["R1", ""], into: ["", "R1", "S"], synced: ["S"])
        precondition(dirty.rows == ["R1"], "empty entries drop on the reconcile side too")
        precondition(dirty.removed == ["S"], "non-empty journal rows prune normally around dirty input")

        let suite = "coretest.likedreconcile.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        LocalLikeStore.toggle("A", title: "甲", defaults: defaults)
        LocalLikeStore.toggle("B", title: "乙", defaults: defaults)
        LocalLikeStore.markSynced(["B"], defaults: defaults)
        let removed = LocalLikeStore.reconcileRemote(["A", "R1"], defaults: defaults)
        precondition(removed == ["B"], "the persisted reconcile prunes the confirmed-then-missing row")
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["A", "R1"], "remote rows keep the API order behind the survivors")
        precondition(LocalLikeStore.synced(defaults: defaults) == Set(["A", "R1"]), "the journal closes onto the surviving rows only")
        let again = LocalLikeStore.reconcileRemote(["A", "R1"], defaults: defaults)
        precondition(again.isEmpty, "a re-run with the same remote is a no-op")
        precondition(LocalLikeStore.ordered(defaults: defaults) == ["A", "R1"], "idempotent reconcile leaves the order untouched")

        let fresh = "coretest.likedreconcile2.\(UUID().uuidString)"
        guard let freshDefaults = UserDefaults(suiteName: fresh) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { freshDefaults.removePersistentDomain(forName: fresh) }
        LocalLikeStore.markSynced(["X"], defaults: freshDefaults)
        precondition(!LocalLikeStore.dropSynced("Y", defaults: freshDefaults), "dropping an unjournaled bvid is inert")
        precondition(LocalLikeStore.dropSynced("X", defaults: freshDefaults), "dropping a journaled bvid reports the change")
        precondition(LocalLikeStore.synced(defaults: freshDefaults).isEmpty, "the journal is empty after the drop")
    }

    /// feat 185: 点赞页逐页早停 (PlaybackState.likedPageDone): an empty
    /// page is the only hard stop; a missing count defers to the empty-
    /// page rule instead of treating zero as the whole volume; reaching
    /// (or overshooting) the declared count stops.
    static func likedPageChecks() {
        precondition(PlaybackState.likedPageDone(accumulated: 20, total: 45, pageRows: 20) == false, "mid-stream keeps paging")
        precondition(PlaybackState.likedPageDone(accumulated: 40, total: 40, pageRows: 20) == true, "reaching the declared count stops")
        precondition(PlaybackState.likedPageDone(accumulated: 45, total: 40, pageRows: 5) == true, "overshooting the count also stops")
        precondition(PlaybackState.likedPageDone(accumulated: 20, total: 0, pageRows: 20) == false, "a missing count defers to the empty-page rule")
        precondition(PlaybackState.likedPageDone(accumulated: 0, total: 0, pageRows: 0) == true, "an empty page stops regardless")
    }

    /// feat 186: 识曲历史 (SongMatchHistoryStore + historyEntry): the
    /// newest attempt lands on top, the tail trims at the cap, a corrupted
    /// blob row skips itself instead of dragging the table, searchable
    /// matches keep the title/artist snapshot with no verdict while
    /// unsearchable outcomes carry the verdict text instead, and a real
    /// (isolated) defaults suite round-trips record/ordered/clearAll.
    static func songMatchHistoryChecks() {
        let newest = SongMatchHistoryEntry(title: "A", artist: nil, verdict: nil, timestamp: 1)
        let mid = SongMatchHistoryEntry(title: "B", artist: "x", verdict: nil, timestamp: 2)
        let older = SongMatchHistoryEntry(title: "C", artist: nil, verdict: "没听出这是什么歌", timestamp: 3)
        let oldest = SongMatchHistoryEntry(title: nil, artist: nil, verdict: "识别失败:无网", timestamp: 4)

        let seeded = SongMatchHistoryStore.appending(mid, into: SongMatchHistoryStore.appending(older, into: SongMatchHistoryStore.appending(oldest, into: []), limit: 3))
        precondition(seeded.map(\.title) == ["B", "C", nil], "each insert fronts the row, newest first")
        let trimmed = SongMatchHistoryStore.appending(newest, into: seeded, limit: 3)
        precondition(trimmed.map(\.title) == ["A", "B", "C"], "the cap trims the oldest tail, not the front")
        precondition(SongMatchHistoryStore.appending(newest, into: seeded, limit: 50).count == 4, "below the cap nothing is dropped")

        let goodData = (try? JSONEncoder().encode(mid)) ?? Data()
        precondition(!goodData.isEmpty, "the fixture row encodes")
        let decoded = SongMatchHistoryStore.decoding([goodData, Data("not json".utf8), goodData])
        precondition(decoded.count == 2 && decoded[0].title == "B" && decoded[1].title == "B",
                     "a corrupted blob row skips itself without dragging its neighbors")

        let searchable = SongMatchHistoryEntry(title: "  晴天  ", artist: "周杰伦 ", verdict: nil, timestamp: 0)
        precondition(searchable.searchText == "晴天 周杰伦", "the search ladder trims both halves and joins them")
        precondition(SongMatchHistoryEntry(title: "晴天", artist: "", verdict: nil, timestamp: 0).searchText == "晴天",
                     "a blank artist drops out of the ladder")
        precondition(SongMatchHistoryEntry(title: "  ", artist: "x", verdict: "v", timestamp: 0).searchText == nil,
                     "a whitespace-only title stays unsearchable")

        let matchOutcome = SongMatchPlan.Outcome(title: "晴天", artist: "周杰伦", errorMessage: nil)
        let matchEntry = SongMatchPlan.historyEntry(matchOutcome, timestamp: 7)
        precondition(matchEntry.title == "晴天" && matchEntry.artist == "周杰伦" && matchEntry.verdict == nil && matchEntry.timestamp == 7,
                     "a searchable outcome keeps the snapshot and no verdict")
        let errorEntry = SongMatchPlan.historyEntry(SongMatchPlan.Outcome(title: nil, artist: nil, errorMessage: "无网络"), timestamp: 8)
        precondition(errorEntry.title == nil && errorEntry.verdict == "识别失败：无网络",
                     "an error outcome carries the verdict text instead of a title")
        let nomatchEntry = SongMatchPlan.historyEntry(SongMatchPlan.Outcome(title: nil, artist: nil, errorMessage: nil), timestamp: 9)
        precondition(nomatchEntry.verdict == "没听出这是什么歌" && nomatchEntry.searchText == nil,
                     "the no-match verdict lands as an unsearchable row")

        let suite = "coretest.songmatch.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("cannot open the isolated test suite")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        SongMatchHistoryStore.record(matchEntry, defaults: defaults)
        SongMatchHistoryStore.record(SongMatchHistoryEntry(title: "second", artist: nil, verdict: nil, timestamp: 20), defaults: defaults)
        let rows = SongMatchHistoryStore.ordered(defaults: defaults)
        precondition(rows.map(\.title) == ["second", "晴天"], "record lands newest on top through the real store")

        SongMatchHistoryStore.clearAll(defaults: defaults)
        precondition(SongMatchHistoryStore.ordered(defaults: defaults).isEmpty, "clearAll empties the table")
    }

    /// 86's brightness drag (Bilibili's 左半纵向滑动): the gate needs the
    /// stage's left half with vertical dominance — the right half belongs
    /// to seek taps, a horizontal-dominant stroke belongs to the skip
    /// gesture, and a degenerate stage width never qualifies. The level
    /// spans 80% per full-height swipe with upward brightening and hard
    /// clamps at both ends; a degenerate container height returns the
    /// anchor untouched (identity, not a guess).
    static func brightnessDragChecks() {
        precondition(PlaybackState.brightnessDragQualifies(startX: 100, width: 400, translationX: 10, translationY: -60), "the left half with a vertical-dominant stroke qualifies")
        precondition(!PlaybackState.brightnessDragQualifies(startX: 300, width: 400, translationX: 10, translationY: -60), "the right half never qualifies")
        precondition(!PlaybackState.brightnessDragQualifies(startX: 100, width: 400, translationX: 80, translationY: -60), "a horizontal-dominant stroke belongs to the skip gesture")
        precondition(!PlaybackState.brightnessDragQualifies(startX: 100, width: 0, translationX: 0, translationY: -60), "a degenerate stage width never qualifies")
        precondition(PlaybackState.brightnessDragTarget(anchor: 0.5, translationY: -500, containerHeight: 500) == 1, "a full-height upward swipe maxes out")
        precondition(PlaybackState.brightnessDragTarget(anchor: 0.5, translationY: 500, containerHeight: 500) == 0, "a full-height downward swipe bottoms out")
        let half = PlaybackState.brightnessDragTarget(anchor: 0.5, translationY: -250, containerHeight: 500)
        precondition(half > 0.89 && half < 0.91, "a half-height swipe spans 40% (the 80% sensitivity)")
        precondition(PlaybackState.brightnessDragTarget(anchor: 0.9, translationY: -250, containerHeight: 500) == 1, "the level clamps at the top")
        precondition(PlaybackState.brightnessDragTarget(anchor: 0.1, translationY: 250, containerHeight: 500) == 0, "the level clamps at the bottom")
        precondition(PlaybackState.brightnessDragTarget(anchor: 0.5, translationY: -250, containerHeight: 0) == 0.5, "a degenerate container height returns the anchor untouched")
    }

    /// 87's volume drag: the right-half mirror of 86's brightness pins —
    /// the gate partitions the stage (midline to volume, no dead zone),
    /// horizontal dominance still belongs to the skip, and the target
    /// curve is the same 80%-span with clamps and the degenerate identity.
    static func volumeDragChecks() {
        precondition(!PlaybackState.volumeDragQualifies(startX: 100, width: 400, translationX: 10, translationY: -60), "the left half never qualifies")
        precondition(PlaybackState.volumeDragQualifies(startX: 300, width: 400, translationX: 10, translationY: -60), "the right half with a vertical-dominant stroke qualifies")
        precondition(PlaybackState.volumeDragQualifies(startX: 200, width: 400, translationX: 10, translationY: -60), "the exact midline answers the right half")
        precondition(!PlaybackState.volumeDragQualifies(startX: 300, width: 400, translationX: 80, translationY: -60), "a horizontal-dominant stroke belongs to the skip gesture")
        precondition(!PlaybackState.volumeDragQualifies(startX: 300, width: 0, translationX: 0, translationY: -60), "a degenerate stage width never qualifies")
        precondition(PlaybackState.volumeDragTarget(anchor: 0.5, translationY: -500, containerHeight: 500) == 1, "a full-height upward swipe maxes out")
        precondition(PlaybackState.volumeDragTarget(anchor: 0.5, translationY: 500, containerHeight: 500) == 0, "a full-height downward swipe bottoms out")
        let half = PlaybackState.volumeDragTarget(anchor: 0.5, translationY: -250, containerHeight: 500)
        precondition(half > 0.89 && half < 0.91, "a half-height swipe spans 40% (the 80% sensitivity)")
        precondition(PlaybackState.volumeDragTarget(anchor: 0.9, translationY: -250, containerHeight: 500) == 1, "the level clamps at the top")
        precondition(PlaybackState.volumeDragTarget(anchor: 0.1, translationY: 250, containerHeight: 500) == 0, "the level clamps at the bottom")
        precondition(PlaybackState.volumeDragTarget(anchor: 0.5, translationY: -250, containerHeight: 0) == 0.5, "a degenerate container height returns the anchor untouched")
    }

    /// 88's pinch zoom: the anchor-times-magnification scale clamps to
    /// [1, 3] — a rest pinch is identity, a pinch out compounds on the
    /// anchor, both clamps bite, and a zeroed magnification collapses to
    /// the natural size instead of vanishing.
    static func videoZoomChecks() {
        precondition(PlaybackState.videoZoomClamped(anchor: 1, magnification: 1) == 1, "a rest pinch holds the natural size")
        precondition(PlaybackState.videoZoomClamped(anchor: 1, magnification: 1.5) == 1.5, "a pinch out from the natural size scales up")
        precondition(PlaybackState.videoZoomClamped(anchor: 1.5, magnification: 1.5) == 2.25, "a pinch out compounds on the current anchor")
        precondition(PlaybackState.videoZoomClamped(anchor: 2.5, magnification: 2) == 3, "the scale clamps at three times")
        precondition(PlaybackState.videoZoomClamped(anchor: 1.4, magnification: 0.5) == 1, "the scale never shrinks below the natural size")
        precondition(PlaybackState.videoZoomClamped(anchor: 2, magnification: 0) == 1, "a zeroed magnification collapses to the natural size")
    }

    /// 92's fullscreen scrub: the drag maps screen distance to seconds
    /// (one full width = the whole video, anchored at the touch-down x),
    /// the landing time clamps to [0, duration] both ways, and the bubble
    /// reads "elapsed → target" through the shared clock format.
    static func seekScrubChecks() {
        precondition(PlaybackState.dragSeconds(anchorX: 100, currentX: 250, width: 400, duration: 300) == 112.5, "a quarter-screen drag covers a quarter of the duration")
        precondition(PlaybackState.dragSeconds(anchorX: 250, currentX: 100, width: 400, duration: 300) == -112.5, "a leftward drag rewinds")
        precondition(PlaybackState.dragSeconds(anchorX: 0, currentX: 100, width: 0, duration: 300) == 0, "a zero width degenerates to no offset")
        precondition(PlaybackState.dragSeconds(anchorX: 0, currentX: 100, width: 400, duration: 0) == 0, "a zero duration degenerates to no offset")
        precondition(PlaybackState.scrubTarget(elapsed: 60, offset: 30, duration: 300) == 90, "a forward drag lands ahead")
        precondition(PlaybackState.scrubTarget(elapsed: 10, offset: -60, duration: 300) == 0, "an overshoot before the head clamps to zero")
        precondition(PlaybackState.scrubTarget(elapsed: 290, offset: 60, duration: 300) == 300, "an overshoot past the tail clamps to the end")
        precondition(PlaybackState.scrubTarget(elapsed: 60, offset: 30, duration: 0) == 0, "a zero duration always lands at zero")
        precondition(PlaybackState.scrubBubble(elapsed: 12, offset: 13, duration: 300) == "0:12 → 0:25", "the bubble reads the shared clock format")
        precondition(PlaybackState.scrubBubble(elapsed: 3600, offset: 60, duration: 3660) == "1:00:00 → 1:01:00", "an hour-long bubble rolls into h:mm:ss")
    }

    /// Playlist backup (PlaylistBackup): the export→wipe→import round
    /// trip restores every list in store order, a merge-import unions
    /// missing tracks without touching newer local ones, malformed or
    /// wrong-version text is nil, empty stores export nil, and blank
    /// names or empty lists are skipped on both sides.
    static func playlistBackupChecks() {
        let suite = "coretest.playlistbackup.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        precondition(PlaylistBackup.exportJSON(defaults: defaults) == nil, "an empty store has nothing to back up")

        LocalPlaylistStore.create("夜跑", defaults: defaults)
        LocalPlaylistStore.append(bvids: ["A", "B"], name: "夜跑", defaults: defaults)
        LocalPlaylistStore.create("晨骑", defaults: defaults)
        LocalPlaylistStore.append(bvids: ["C"], name: "晨骑", defaults: defaults)
        LocalPlaylistStore.create("空壳", defaults: defaults)

        let backup = PlaylistBackup.exportJSON(defaults: defaults)
        precondition(backup != nil, "a filled store exports text")
        precondition(backup!.contains("夜跑") && backup!.contains("晨骑"), "the backup carries both list names")
        precondition(!backup!.contains("空壳"), "an empty list is skipped — no shells in the backup")
        precondition(backup!.contains("\"version\":1"), "the backup is version-stamped")

        // Round trip: wipe, import, expect the store order and tracks back.
        LocalPlaylistStore.delete("夜跑", defaults: defaults)
        LocalPlaylistStore.delete("晨骑", defaults: defaults)
        LocalPlaylistStore.delete("空壳", defaults: defaults)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).isEmpty, "the wipe cleared the store")
        let restored = PlaylistBackup.importJSON(backup!, defaults: defaults)
        precondition(restored != nil, "the export text imports back")
        precondition(restored == .init(listsCreated: 2, listsMerged: 0, tracksAdded: 3), "the import reports both creations and every track")
        let back = LocalPlaylistStore.playlists(defaults: defaults)
        precondition(back.map { $0.name } == ["夜跑", "晨骑"], "the restore lands in store order (夜 U+591C sorts before 晨 U+6668)")
        precondition(back[0].bvids == ["A", "B"] && back[1].bvids == ["C"], "the restore keeps every track in export order")

        // Merge import: an existing list gains only what it lacks, and a
        // stale backup never removes newer local tracks. A backup list
        // whose tracks are all already present is inert.
        LocalPlaylistStore.append(bvids: ["D"], name: "晨骑", defaults: defaults)
        let mergeText = "{\"version\":1,\"playlists\":[{\"name\":\"夜跑\",\"bvids\":[\"A\",\"B\",\"Z\"]},{\"name\":\"晨骑\",\"bvids\":[\"C\"]}]}"
        let secondImport = PlaylistBackup.importJSON(mergeText, defaults: defaults)
        precondition(secondImport == .init(listsCreated: 0, listsMerged: 1, tracksAdded: 1), "the merge counts the one list that gained a newcomer")
        let merged = LocalPlaylistStore.playlists(defaults: defaults)
        precondition(merged[0].bvids == ["A", "B", "Z"], "the list with a newcomer unions it after its own tracks")
        precondition(merged[1].bvids == ["C", "D"], "the fully present list is inert — the newer local track stays")

        precondition(PlaylistBackup.importJSON("", defaults: defaults) == nil, "blank text is nil")
        precondition(PlaylistBackup.importJSON("not json", defaults: defaults) == nil, "garbage text is nil")
        precondition(PlaylistBackup.importJSON("{\"version\":2,\"playlists\":[]}", defaults: defaults) == nil, "a future version is nil, never partially imported")
        // A version-1 payload whose entries are all blank is recognizable
        // (not nil) — it just imports nothing: zero counts, zero shells.
        let allBlank = PlaylistBackup.importJSON("{\"version\":1,\"playlists\":[{\"name\":\"  \",\"bvids\":[\"A\"]},{\"name\":\"空白\",\"bvids\":[\"\"]},{\"name\":\"只有空行\",\"bvids\":[]}]}", defaults: defaults)
        precondition(allBlank == .init(listsCreated: 0, listsMerged: 0, tracksAdded: 0), "an all-blank payload is a valid empty import")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).count == 2, "the blank-entry payload created no shells")

        // A version-1 payload with one real list imports despite the blank
        // siblings: blank entries are skipped, not fatal.
        let mixed = PlaylistBackup.importJSON("{\"version\":1,\"playlists\":[{\"name\":\"  \",\"bvids\":[\"A\"]},{\"name\":\"通勤\",\"bvids\":[\"E\",\"\"]}]} ", defaults: defaults)
        precondition(mixed == .init(listsCreated: 1, listsMerged: 0, tracksAdded: 1), "the mixed payload counts the one real list")
        precondition(LocalPlaylistStore.playlists(defaults: defaults).contains(where: { $0.name == "通勤" && $0.bvids == ["E"] }), "the real list lands with blanks filtered")

        let firstPart = PlaylistTrackReference(bvid: "BV123", cid: 400).key
        let secondPart = PlaylistTrackReference(bvid: "BV123", cid: 401).key
        LocalPlaylistStore.create("分 P", defaults: defaults)
        let added = LocalPlaylistStore.append(bvids: [firstPart, secondPart, firstPart], name: "分 P", defaults: defaults)
        precondition(added == 1, "a video occupies one playlist row")
        precondition(LocalPlaylistStore.contains(bvid: secondPart, name: "分 P", defaults: defaults))
        precondition(LocalPlaylistStore.append(bvids: ["BV123"], name: "分 P", defaults: defaults) == 0)
        let partsBackup = PlaylistBackup.exportJSON(defaults: defaults)!
        LocalPlaylistStore.delete("分 P", defaults: defaults)
        _ = PlaylistBackup.importJSON(partsBackup, defaults: defaults)
        let restoredParts = LocalPlaylistStore.playlists(defaults: defaults).first { $0.name == "分 P" }?.bvids
        precondition(restoredParts == [firstPart], "the first legacy CID remains a playback hint")
        precondition(PlaylistTrackReference("BV123")?.cid == nil)
        precondition(PlaylistTrackReference(secondPart)?.cid == 401)
        LocalPlaylistStore.remove([secondPart], from: "分 P", defaults: defaults)
        precondition(!LocalPlaylistStore.contains(bvid: firstPart, name: "分 P", defaults: defaults))
        LocalPlaylistStore.append(bvids: ["BV123"], name: "分 P", defaults: defaults)
        let portable = PlaylistBackup.exportJSON(defaults: defaults, playbackCID: { $0 == "BV123" ? 401 : nil })!
        precondition(portable.contains(secondPart))
        let legacy = #"{"version":1,"playlists":[{"name":"Old","bvids":["BV123","BV456","BV123#cid=400","BV123#cid=401"]}]}"#
        let imported = PlaylistBackup.importJSON(legacy, defaults: defaults)
        precondition(imported?.tracksAdded == 2)
        precondition(LocalPlaylistStore.playlists(defaults: defaults).first { $0.name == "Old" }?.bvids == [firstPart, "BV456"])
        precondition(PlaylistBackup.importJSON(legacy, defaults: defaults)?.tracksAdded == 0)
    }

    /// Existing device opt-outs are respected on upgrade.
    static func cloudBackupChecks() {
        let suite = "coretest.cloudbackup.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        // 设备播放次数同步默认开 (记录播放是这个 app 的第一目的):
        // 未写键 = 开; 只有显式写过 false 才关; 显式 true 也读真。
        precondition(CloudBackupKey.isDevicePlaySyncEnabled(defaults: defaults), "an unset sync flag defaults to ON")
        defaults.set(false, forKey: CloudBackupKey.devicePlaySyncKey)
        precondition(!CloudBackupKey.isDevicePlaySyncEnabled(defaults: defaults), "an explicit opt-out stays off")
        defaults.set(true, forKey: CloudBackupKey.devicePlaySyncKey)
        precondition(CloudBackupKey.isDevicePlaySyncEnabled(defaults: defaults), "an explicit opt-in reads true")
        defaults.removeObject(forKey: CloudBackupKey.devicePlaySyncKey)
        precondition(CloudBackupKey.isDevicePlaySyncEnabled(defaults: defaults), "removing the key returns to the ON default")
    }

    /// Bilibili nav wire decode (BiliNavAccount): the logged-in shape
    /// reads face and mid straight off "data", the code=-101 logged-out
    /// shape still hands back its data node (faceless), the numeric mid
    /// passes through, and gaia challenge HTML decodes nil.
    static func biliNavDecodeChecks() {
        let loggedIn = Data("""
        {"code":0,"message":"0","data":{"isLogin":true,"mid":6610942,"uname":"tuqingyu","face":"http://i0.hdslb.com/bfs/face/abc.jpg"}}
        """.utf8)
        let account = BiliNavAccount.decode(loggedIn)
        precondition(account != nil, "the logged-in wire decodes")
        precondition(account?.isLogin == true, "the logged-in wire reports isLogin")
        precondition(account?.uname == "tuqingyu", "the logged-in wire carries the nickname")
        precondition(account?.faceURL == URL(string: "https://i0.hdslb.com/bfs/face/abc.jpg"), "the http face upgrades to https (ATS kills plain http images)")
        precondition(account?.mid == 6610942, "the numeric mid passes through")

        let loggedOut = Data("""
        {"code":-101,"message":"账号未登录","data":{"isLogin":false,"uname":"","face":"","wbi_img":{"img_url":"ff99aa","sub_url":"1122"}}}
        """.utf8)
        let anon = BiliNavAccount.decode(loggedOut)
        precondition(anon != nil && anon?.isLogin == false, "the code=-101 wire still decodes its data node")
        precondition(anon?.faceURL == nil, "an empty face string decodes nil rather than an unusable URL")
        precondition(anon?.uname == "", "the logged-out nickname is blank, not a decode failure")

        let stringMid = Data("""
        {"code":0,"message":"0","data":{"isLogin":true,"mid":"6610942","uname":"tuqingyu","face":"http://i0.hdslb.com/bfs/face/abc.jpg"}}
        """.utf8)
        let strAccount = BiliNavAccount.decode(stringMid)
        precondition(strAccount?.mid == 6610942, "a string-shaped mid decodes through the tolerant branch too")

        precondition(BiliNavAccount.decode(Data("<html>gaia challenge</html>".utf8)) == nil, "challenge HTML decodes nil")
    }

    /// Bilibili QR login decode + phase machine (feat 177): generate
    /// hands back its url/key pair and refuses hollow shapes, poll is
    /// numeric/string dual-compat with msg fallback, and every phase
    /// branch is enumerated so the UI switch can't silently rot.
    static func biliQRLoginChecks() {
        let generated = Data("""
        {"code":0,"message":"0","data":{"url":"https://passport.bilibili.com/h2-app-web/qrcode/-login?qr_code=abc123","qrcode_key":"abc123"}}
        """.utf8)
        let payload = BiliQRCodePayload.decode(generated)
        precondition(payload != nil, "the generate wire decodes its data node")
        precondition(payload?.qrURL == "https://passport.bilibili.com/h2-app-web/qrcode/-login?qr_code=abc123", "the qr url passes through verbatim")
        precondition(payload?.key == "abc123", "the qrcode_key passes through verbatim")

        let hollowURL = Data("""
        {"code":0,"message":"0","data":{"url":"","qrcode_key":"abc123"}}
        """.utf8)
        precondition(BiliQRCodePayload.decode(hollowURL) == nil, "an empty url refuses to decode")
        precondition(BiliQRCodePayload.decode(Data("<html>challenge</html>".utf8)) == nil, "challenge HTML decodes nil")

        let waiting = Data("""
        {"code":0,"message":"0","data":{"code":86101,"message":"未扫码"}}
        """.utf8)
        let waitState = BiliQRLoginState.decode(waiting)
        precondition(waitState?.code == 86101, "the numeric poll code passes through")
        precondition(waitState?.phase == .waiting, "86101 maps to waiting")

        let scanned = Data("""
        {"code":0,"message":"0","data":{"code":"86090","message":"已扫码 未确认"}}
        """.utf8)
        let scanState = BiliQRLoginState.decode(scanned)
        precondition(scanState?.code == 86090, "a string-shaped poll code decodes through the tolerant branch")
        precondition(scanState?.phase == .scanned, "86090 maps to scanned")

        let expired = Data("""
        {"code":0,"message":"0","data":{"code":86038,"message":"二维码已失效"}}
        """.utf8)
        precondition(BiliQRLoginState.decode(expired)?.phase == .expired, "86038 maps to expired")

        let confirmed = Data("""
        {"code":0,"message":"0","data":{"code":0,"message":"","url":"https://link.bilibili.com/p/landing/page?par=..."}}
        """.utf8)
        let doneState = BiliQRLoginState.decode(confirmed)
        precondition(doneState?.phase == .confirmed, "code 0 maps to confirmed")
        precondition(doneState?.message == "", "a blank message decodes empty rather than failing")

        let msgFallback = Data("""
        {"code":0,"message":"0","data":{"code":99999}}
        """.utf8)
        let oddState = BiliQRLoginState.decode(msgFallback)
        precondition(oddState?.phase == .unknown(""), "an unenumerated code maps to unknown with empty text")
        precondition(BiliQRLoginState.decode(Data("<html>challenge</html>".utf8)) == nil, "challenge HTML decodes nil")
    }

    /// Search filter chips (PlaybackState.searchPasses + labels): a blank
    /// query passes every scope, each scope matches only its own field,
    /// and a term spanning both fields matches neither.
    static func searchScopeChecks() {
        precondition(PlaybackState.searchScopeLabel(.all) == "全部"
            && PlaybackState.searchScopeLabel(.title) == "歌曲"
            && PlaybackState.searchScopeLabel(.artist) == "艺人", "the chips spell their scopes")
        precondition(PlaybackState.searchPasses(scope: .all, title: "金玉良缘", artist: "守家老锤石", query: "") == true, "a blank query passes every scope")
        precondition(PlaybackState.searchPasses(scope: .all, title: "金玉良缘", artist: "守家老锤石", query: "锤石") == true, "the all scope matches the artist")
        precondition(PlaybackState.searchPasses(scope: .title, title: "金玉良缘", artist: "守家老锤石", query: "锤石") == false, "the title scope ignores the artist")
        precondition(PlaybackState.searchPasses(scope: .title, title: "金玉良缘", artist: "守家老锤石", query: "良缘") == true, "the title scope matches the title")
        precondition(PlaybackState.searchPasses(scope: .artist, title: "金玉良缘", artist: "守家老锤石", query: "守家") == true, "the artist scope matches the artist")
        precondition(PlaybackState.searchPasses(scope: .artist, title: "金玉良缘", artist: "守家老锤石", query: "良缘") == false, "the artist scope ignores the title")
        precondition(PlaybackState.searchPasses(scope: .all, title: "金玉良缘", artist: "守家老锤石", query: "良缘 锤石") == false, "a term spanning both fields matches nothing")
        precondition(PlaybackState.searchPasses(scope: .title, title: "Café", artist: "", query: "cafe"))
        precondition(PlaybackState.searchPasses(scope: .all, title: "金玉良缘 DJ 降调版", artist: "", query: "dj 降调"))
    }

    /// 279 选歌单面板统一搜索 (PlaybackState.playlistPickerPasses): the
    /// picker sheets share one predicate — a blank query passes every
    /// playlist, a term inside the name passes case-insensitively, a term
    /// that only spans other rows' names passes nothing.
    static func playlistPickerSearchChecks() {
        precondition(PlaybackState.playlistPickerPasses(name: "下雨的周末", query: "") == true, "a blank query passes every playlist")
        precondition(PlaybackState.playlistPickerPasses(name: "下雨的周末", query: "周末") == true, "a term inside the name matches")
        precondition(PlaybackState.playlistPickerPasses(name: "ABC 列表", query: "abc") == true, "name matching is case-insensitive")
        precondition(PlaybackState.playlistPickerPasses(name: "Café 夜跑", query: "cafe") == true, "name matching is diacritic-insensitive")
        precondition(PlaybackState.playlistPickerPasses(name: "下雨的周末", query: "放晴") == false, "a term outside the name matches nothing")
        precondition(PlaybackState.playlistPickerPasses(name: "收藏 A", query: "收藏 B") == false, "a query spanning names matches nothing")
    }

    /// Version filter chips (PlaybackState.versionPasses + labels): 全部
    /// passes every row including unclassified ones, each form chip keeps
    /// only its own rows, an empty/unknown version matches no specific
    /// chip, and the chip row spells every label the badges use.
    static func versionFilterChecks() {
        precondition(PlaybackState.versionFilterLabel(.all) == "全部", "the all chip is 全部")
        precondition(PlaybackState.versionFilterLabel(.mv) == "官方MV"
            && PlaybackState.versionFilterLabel(.cover) == "翻唱"
            && PlaybackState.versionFilterLabel(.live) == "现场"
            && PlaybackState.versionFilterLabel(.remix) == "DJ版", "the form chips reuse the badge labels")
        precondition(PlaybackState.versionPasses(version: "mv", filter: .all), "全部 passes a classified row")
        precondition(PlaybackState.versionPasses(version: "", filter: .all), "全部 passes an unclassified row")
        precondition(PlaybackState.versionPasses(version: "mv", filter: .mv), "the MV chip keeps an MV row")
        precondition(PlaybackState.versionPasses(version: "remix", filter: .mv) == false, "the MV chip drops a remix row")
        precondition(PlaybackState.versionPasses(version: "cover", filter: .cover), "the cover chip keeps a cover row")
        precondition(PlaybackState.versionPasses(version: "live", filter: .live), "the live chip keeps a live row")
        precondition(PlaybackState.versionPasses(version: "remix", filter: .remix), "the remix chip keeps a remix row")
        precondition(PlaybackState.versionPasses(version: "", filter: .cover) == false, "an empty version matches no form chip")
        precondition(PlaybackState.versionPasses(version: "unknown", filter: .mv) == false, "an unknown spelling matches no form chip")
    }

    /// 每日混合 (PlaybackState.dailyMix): local signals score the catalog
    /// (capped counts, like bonus, recency decay), zero-score rows stay
    /// out, the cap applies, and the calendar-day seed rotates the picked
    /// order without changing its membership.
    static func dailyMixChecks() {
        let catalog = ["A", "B", "C", "D", "E"]
        // A: 30 raw plays, capped to 20. B: 12 plays + recency 8 (first in
        // recent) = 20 — the bvid tie-break puts A ahead. C: 3 plays +
        // recency 3 (sixth slot) = 6. D: like only = 5. E: no signal.
        let counts = ["A": 30, "B": 12, "C": 3]
        let liked: Set<String> = ["D"]
        let recent = ["B", "Z", "Z", "Z", "Z", "C"]
        precondition(PlaybackState.dailyMix(counts: counts, liked: liked, recent: recent, catalogBvids: catalog, daySeed: 0, limit: 25) == ["A", "B", "C", "D"], "score order with the bvid tie-break; the cap keeps 30 plays at 20")
        precondition(!PlaybackState.dailyMix(counts: counts, liked: liked, recent: recent, catalogBvids: catalog, daySeed: 0, limit: 25).contains("E"), "a never-touched row scores zero and stays out")
        precondition(PlaybackState.dailyMix(counts: counts, liked: liked, recent: recent, catalogBvids: catalog, daySeed: 1, limit: 25) == ["B", "C", "D", "A"], "the day seed rotates the picked order")
        precondition(PlaybackState.dailyMix(counts: counts, liked: liked, recent: recent, catalogBvids: catalog, daySeed: 1, limit: 25).sorted() == ["A", "B", "C", "D"], "rotation keeps the membership")
        precondition(PlaybackState.dailyMix(counts: counts, liked: liked, recent: recent, catalogBvids: catalog, daySeed: 1, limit: 2) == ["B", "A"], "the cap trims the tail before rotation")
        precondition(PlaybackState.dailyMix(counts: [:], liked: [], recent: [], catalogBvids: catalog, daySeed: 5, limit: 25) == [], "no signals, no mix")
        precondition(PlaybackState.dailyMix(counts: counts, liked: liked, recent: recent, catalogBvids: [], daySeed: 5, limit: 25) == [], "an empty catalog maps nothing")
    }

    /// Supermix (PlaybackState.supermix): the pool is liked ∪ counted ∪
    /// recent ∪ related (related-only material with no local signal
    /// enters — dailyMix would score it out), the same seed replays the
    /// same order, fresh seeds re-roll it, and the cap and the empty
    /// cases hold.
    static func supermixChecks() {
        let catalog = ["A", "B", "C", "D", "E", "F"]
        precondition(PlaybackState.supermix(counts: [:], liked: [], recent: [], related: [], catalogBvids: catalog, shuffleSeed: 7, limit: 30).isEmpty, "no signals and no related material leave the mix empty")
        precondition(PlaybackState.supermix(counts: [:], liked: ["A"], recent: [], related: [], catalogBvids: catalog, shuffleSeed: 7, limit: 0).isEmpty, "a non-positive limit plays nothing")
        let inputs: (UInt64) -> [String] = { seed in
            PlaybackState.supermix(
                counts: ["B": 3], liked: ["A"], recent: ["C"],
                related: ["E"], catalogBvids: catalog, shuffleSeed: seed, limit: 30
            )
        }
        let pool = inputs(42)
        precondition(Set(pool) == ["A", "B", "C", "E"], "the pool is liked ∪ counted ∪ recent ∪ related; untouched F and un-signaled D stay out")
        precondition(inputs(42) == pool, "the same seed replays the same order")
        // Re-roll: among 16 fresh seeds at least two distinct orders land —
        // a bounded, deterministic pin for "each tap is a new roll".
        let orders = Set((1...16).map { inputs(UInt64($0)) })
        precondition(orders.count > 1, "fresh seeds re-roll the order")
        precondition(PlaybackState.supermix(counts: [:], liked: [], recent: [], related: ["A", "B", "C"], catalogBvids: catalog, shuffleSeed: 9, limit: 2).count == 2, "the cap trims the shuffled pool")
        // Related-only discovery: never played, never liked, but surfaced
        // by the radio — exactly what dailyMix scores out.
        let discovery = PlaybackState.supermix(counts: [:], liked: [], recent: [], related: ["E"], catalogBvids: catalog, shuffleSeed: 3, limit: 30)
        precondition(discovery == ["E"], "a related-only track enters the mix without any local signal")
        precondition(PlaybackState.supermix(counts: [:], liked: [], recent: [], related: [], catalogBvids: [], shuffleSeed: 5, limit: 30).isEmpty, "an empty catalog rolls nothing")
    }

    /// Playlist m3u export (PlaybackState.playlistM3U): the EXTM3U header
    /// plus #PLAYLIST name, per-row #EXTINF with rounded seconds under the
    /// "artist - title" convention and the URL line; non-positive
    /// durations export as the standard's -1 unknown marker and a newline
    /// in a name flattens to a space so the two-line row shape survives.
    static func m3uChecks() {
        let rows = [
            (title: "夜曲", artist: "周杰倫", duration: 213.0, url: "https://www.bilibili.com/video/BV1"),
            (title: "晴天", artist: "周杰倫", duration: 212.6, url: "https://www.bilibili.com/video/BV2"),
        ]
        precondition(PlaybackState.playlistM3U(name: "夜跑", rows: rows) == "#EXTM3U\n#PLAYLIST:夜跑\n#EXTINF:213,周杰倫 - 夜曲\nhttps://www.bilibili.com/video/BV1\n#EXTINF:213,周杰倫 - 晴天\nhttps://www.bilibili.com/video/BV2\n", "the m3u writes a header, an #EXTINF row and the URL per track, seconds rounded")
        precondition(PlaybackState.playlistM3U(name: "空", rows: []) == "#EXTM3U\n#PLAYLIST:空\n", "an empty playlist exports the header alone")
        let unknown = [(title: "纯音乐", artist: "佚名", duration: 0.0, url: "https://www.bilibili.com/video/BV3")]
        precondition(PlaybackState.playlistM3U(name: "夜跑", rows: unknown) == "#EXTM3U\n#PLAYLIST:夜跑\n#EXTINF:-1,佚名 - 纯音乐\nhttps://www.bilibili.com/video/BV3\n", "a zero duration exports as the standard's -1 unknown marker")
        let negative = [(title: "残卷", artist: "佚名", duration: -3.0, url: "https://www.bilibili.com/video/BV4")]
        precondition(PlaybackState.playlistM3U(name: "夜跑", rows: negative).contains("#EXTINF:-1,"), "a negative duration counts as unknown too")
        let flat = [(title: "上\n篇", artist: "A\nB", duration: 60.0, url: "https://www.bilibili.com/video/BV5")]
        precondition(PlaybackState.playlistM3U(name: "夜跑", rows: flat).contains("#EXTINF:60,A B - 上 篇\n"), "a newline inside a name flattens to a space")
    }

    /// Fav subscription sync (feat 76): the store round-trips bindings in
    /// an isolated defaults suite (record, re-point, remove, defensive
    /// read), and the list cascades keep a deleted list from pulling
    /// pages while a renamed list keeps its binding under the new name.
    static func favSubStoreChecks() {
        let suite = "coretest.favsub.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalFavSubStore.all(defaults: defaults).isEmpty, "a fresh store holds no bindings")
        precondition(!LocalFavSubStore.isSubscribed("BV1FavSub", defaults: defaults))
        precondition(LocalFavSubStore.binding(for: "夜跑", defaults: defaults) == nil)

        LocalFavSubStore.record(fid: "", playlistName: "夜跑", defaults: defaults)
        precondition(LocalFavSubStore.all(defaults: defaults).isEmpty, "a blank fid is inert")
        LocalFavSubStore.record(fid: "9", playlistName: "  ", defaults: defaults)
        precondition(LocalFavSubStore.all(defaults: defaults).isEmpty, "a blank name is inert")

        LocalFavSubStore.record(fid: "9", playlistName: "夜跑", defaults: defaults)
        let first = LocalFavSubStore.binding(for: "夜跑", defaults: defaults)
        precondition(first?.fid == "9")
        precondition(first!.syncedAt > Date(timeIntervalSinceNow: -5), "recording stamps a fresh sync time")
        precondition(LocalFavSubStore.isSubscribed("9", defaults: defaults))

        // Re-pointing the same fid moves the binding to the new list name;
        // the old name no longer resolves.
        LocalFavSubStore.record(fid: "9", playlistName: "夜跑 2", defaults: defaults)
        precondition(LocalFavSubStore.binding(for: "夜跑", defaults: defaults) == nil)
        precondition(LocalFavSubStore.binding(for: "夜跑 2", defaults: defaults)?.fid == "9")

        LocalFavSubStore.record(fid: "3", playlistName: "晨跑", defaults: defaults)
        precondition(LocalFavSubStore.all(defaults: defaults).map(\.fid) == ["3", "9"], "bindings list fid-ascending regardless of insert order")

        // The defensive read drops an entry another version may have
        // written without a usable name.
        var raw = defaults.object(forKey: LocalFavSubStore.storageKey) as? [String: Any] ?? [:]
        raw["7"] = ["synced": 1_000.0]
        defaults.set(raw, forKey: LocalFavSubStore.storageKey)
        precondition(LocalFavSubStore.all(defaults: defaults).map(\.fid) == ["3", "9"], "a nameless entry drops out instead of sinking the rest")
        precondition(LocalFavSubStore.isSubscribed("9", defaults: defaults))

        LocalFavSubStore.remove("7", defaults: defaults)
        precondition(LocalFavSubStore.all(defaults: defaults).map(\.fid) == ["3", "9"], "removing an absent fid is a no-op")
        LocalFavSubStore.remove("9", defaults: defaults)
        precondition(LocalFavSubStore.binding(for: "夜跑 2", defaults: defaults) == nil, "the removed binding is gone")
        precondition(LocalFavSubStore.binding(for: "晨跑", defaults: defaults) != nil, "the other binding stays independent")

        // List cascades: delete drops the binding, rename moves it.
        let cascadeSuite = "coretest.favsubcascade.\(UUID().uuidString)"
        guard let lists = UserDefaults(suiteName: cascadeSuite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { lists.removePersistentDomain(forName: cascadeSuite) }
        LocalPlaylistStore.create("夜跑", defaults: lists)
        LocalPlaylistStore.append(bvids: ["BV1", "BV2"], name: "夜跑", defaults: lists)
        LocalFavSubStore.record(fid: "9", playlistName: "夜跑", defaults: lists)
        LocalPlaylistStore.delete("夜跑", defaults: lists)
        precondition(!LocalFavSubStore.isSubscribed("9", defaults: lists), "a deleted list cannot keep pulling pages")

        LocalPlaylistStore.create("晨跑", defaults: lists)
        LocalPlaylistStore.append(bvids: ["BV3"], name: "晨跑", defaults: lists)
        LocalFavSubStore.record(fid: "3", playlistName: "晨跑", defaults: lists)
        LocalPlaylistStore.rename(from: "晨跑", to: "晝跑", defaults: lists)
        precondition(LocalFavSubStore.binding(for: "晝跑", defaults: lists)?.fid == "3", "a rename moves the binding to the new name")
        precondition(LocalFavSubStore.binding(for: "晨跑", defaults: lists) == nil)
    }

    static func favSyncPlanChecks() {
        func video(_ bvid: String, count: Int = 1) -> BiliFav.Video {
            let item = BiliSearchItem(bvid: bvid, title: bvid, author: "a", durationSeconds: 60, pic: nil, play: 1)
            return BiliFav.Video(item: item, pageCount: count, firstCID: nil)
        }
        let folder = [video("BV1"), video("BV2", count: 2), video("BV1"), video("BV3")]
        let existing = ["BV1#cid=1", "BV2#cid=2"]
        precondition(BiliFav.pendingVideos(folder, existing: existing).map(\.item.bvid) == ["BV3"])
        precondition(BiliFav.pendingVideos(folder, existing: []).map(\.item.bvid) == ["BV1", "BV2", "BV3"])
        let full = existing + ["BV2#cid=4", "BV3#cid=3"]
        precondition(BiliFav.pendingVideos(folder, existing: full).isEmpty)
        precondition(BiliFav.pendingVideos([], existing: existing).isEmpty)
    }

    /// m3u import (PlaybackState.bvid(fromURL:)/m3uTrackKeys/m3uPlaylistName):
    /// the 74 export fixture scans back to its ordered bvids, directives
    /// and blanks never yield ids, a query suffix or trailing path splits
    /// off, duplicates keep the first occurrence, non-BV targets (av
    /// numbers, bare words, paths without /video/) drop while a foreign
    /// host's BV still parses (catalog equality is the only gate), CRLF
    /// survives the line trim, and the #PLAYLIST name reads trimmed with
    /// a blank line deferring to the next directive.
    static func m3uImportChecks() {
        let rows = [
            (title: "夜曲", artist: "周杰倫", duration: 213.0, url: "https://www.bilibili.com/video/BV1"),
            (title: "晴天", artist: "周杰倫", duration: 212.6, url: "https://www.bilibili.com/video/BV2"),
        ]
        precondition(PlaybackState.m3uTrackKeys(text: PlaybackState.playlistM3U(name: "夜跑", rows: rows)) == ["BV1", "BV2"], "the 74 export parses back to its ordered bvids")
        precondition(PlaybackState.m3uTrackKeys(text: "#EXTM3U\n#PLAYLIST:夜跑\n\n#EXTINF:213,周杰倫 - 夜曲\nhttps://www.bilibili.com/video/BV9?p=1&cid=7\n") == ["BV9"], "directives, blanks and EXTINF lines never yield bvids; a query suffix does not leak in")
        precondition(PlaybackState.m3uTrackKeys(text: "https://www.bilibili.com/video/BV1\nhttps://www.bilibili.com/video/BV1\nhttps://www.bilibili.com/video/BV2/x?p=2\n") == ["BV1", "BV2"], "duplicate URLs keep the first occurrence and a trailing path splits off")
        precondition(PlaybackState.m3uTrackKeys(text: "https://www.bilibili.com/video/av170001\nBV4\nhttps://www.bilibili.com/watch/BV6\n") == [], "av numbers, bare words and paths without /video/ are not bvids")
        let partOne = URL(string: "https://www.bilibili.com/video/BV123?p=1")!
        let partTwo = URL(string: "https://www.bilibili.com/video/BV123?p=2")!
        let urls = [PlaylistTrackReference(bvid: "BV123", cid: 400).exportURL(partOne),
                    PlaylistTrackReference(bvid: "BV123", cid: 401).exportURL(partTwo)]
        precondition(urls[1].contains("?p=2#cid=401"), "the exported URL preserves both native page and CID")
        precondition(PlaybackState.m3uTrackKeys(text: urls.joined(separator: "\n"))
                     == ["BV123#cid=400", "BV123#cid=401"], "m3u restores both parts in order")
        let crlf = "#EXTM3U\r\n#PLAYLIST:win\r\nhttps://www.bilibili.com/video/BV8\r\n"
        precondition(PlaybackState.m3uTrackKeys(text: crlf) == ["BV8"], "CRLF line endings survive the trim")
        precondition(PlaybackState.m3uPlaylistName(text: crlf) == "win", "the CRLF name line reads clean of the carriage return")
        precondition(PlaybackState.bvid(fromURL: "https://m.bilibili.com/video/BV5#frag") == "BV5", "the fragment terminator splits too")
        precondition(PlaybackState.bvid(fromURL: "https://example.com/video/BV3") == "BV3", "the parser reads the id regardless of host — catalog equality is the only gate")
        precondition(PlaybackState.bvid(fromURL: "https://www.bilibili.com/video/BV") == nil, "a bare BV prefix is not an id")
        precondition(PlaybackState.m3uPlaylistName(text: "#EXTM3U\n#PLAYLIST: 夜跑 \n") == "夜跑", "the playlist name directive reads trimmed")
        precondition(PlaybackState.m3uPlaylistName(text: "#EXTM3U\n#PLAYLIST:\n#PLAYLIST:次名\n") == "次名", "a blank name line defers to the next directive")
        precondition(PlaybackState.m3uPlaylistName(text: "#EXTM3U\n") == nil, "no directive reads nil")
    }

    /// 热门 50 (PlaybackState.hotChart): play count ranking, catalog-order
    /// ties, the limit cap and the zero-count exclusion.
    static func hotChartChecks() {
        let catalog = ["A", "B", "C", "D", "E"]
        let counts = ["A": 3, "B": 7, "C": 3, "D": 0, "E": 7]
        precondition(PlaybackState.hotChart(counts: counts, catalogBvids: catalog, limit: 50) == ["B", "E", "A", "C"], "the chart ranks by count with catalog-order ties")
        precondition(PlaybackState.hotChart(counts: counts, catalogBvids: catalog, limit: 2) == ["B", "E"], "the cap keeps only the chart's head")
        precondition(PlaybackState.hotChart(counts: counts, catalogBvids: ["D"], limit: 50) == [], "a zero-count catalog charts nothing")
        precondition(PlaybackState.hotChart(counts: [:], catalogBvids: catalog, limit: 50) == [], "no counts, no chart")
        precondition(PlaybackState.hotChart(counts: counts, catalogBvids: [], limit: 50) == [], "an empty catalog maps nothing")
    }

    /// Appended-to-queue toast wording (PlaybackState.appendedToast).
    static func appendedToastChecks() {
        precondition(PlaybackState.appendedToast(count: 0) == nil, "an empty append stays silent")
        precondition(PlaybackState.appendedToast(count: 1) == "已把 1 首加入队列", "the toast counts its one row")
        precondition(PlaybackState.appendedToast(count: 12) == "已把 12 首加入队列", "the toast counts its rows")
    }

    /// feat 260's append duplicate feedback (PlaybackState.appendOverlapCount
    /// + appendToast): the overlap counts incoming rows whose key the queue
    /// already carries, and the append confirmation grows a 「已在队列」 tail
    /// only when that overlap is non-empty. Each rule pins its own case
    /// before the merged wording.
    static func appendOverlapChecks() {
        precondition(PlaybackState.appendOverlapCount(existing: ["a"], incoming: []) == 0, "an empty batch has no overlap")
        precondition(PlaybackState.appendOverlapCount(existing: [], incoming: ["a", "b"]) == 0, "an empty queue never overlaps")
        precondition(PlaybackState.appendOverlapCount(existing: ["a"], incoming: ["a", "b"]) == 1, "one repeat counts one row")
        precondition(PlaybackState.appendOverlapCount(existing: ["a"], incoming: ["a", "a"]) == 2, "in-batch repeats count individually")
        precondition(PlaybackState.appendOverlapCount(existing: ["a", "b"], incoming: ["a", "b"]) == 2, "every repeat counts")
        precondition(PlaybackState.appendOverlapCount(existing: [1, 2], incoming: [3, 1]) == 1, "the key type is generic")
        precondition(PlaybackState.appendToast(count: 0, overlap: 0, next: false) == nil, "an empty append stays silent")
        precondition(PlaybackState.appendToast(count: 3, overlap: 0, next: false) == "已把 3 首加入队列", "no overlap keeps the plain line")
        precondition(PlaybackState.appendToast(count: 2, overlap: 0, next: true) == "接下来播放 2 首", "no overlap keeps the play-next line")
        precondition(PlaybackState.appendToast(count: 3, overlap: 2, next: false) == "已把 3 首加入队列(2 首已在队列)", "a partial overlap names its count")
        precondition(PlaybackState.appendToast(count: 3, overlap: 1, next: true) == "接下来播放 3 首(1 首已在队列)", "the play-next line takes the tail too")
        precondition(PlaybackState.appendToast(count: 2, overlap: 2, next: false) == "已把 2 首加入队列(全部已在队列)", "a full overlap says so")
        precondition(PlaybackState.appendToast(count: 2, overlap: 2, next: true) == "接下来播放 2 首(全部已在队列)", "a full overlap folds into the play-next line too")
        precondition(PlaybackState.appendToast(count: 2, overlap: 5, next: false) == "已把 2 首加入队列", "an out-of-range overlap keeps the plain line")
    }

    /// feat 261's playing-from caption (PlaybackState.radioSourceCaption):
    /// the radio row names its seed once one was recorded; a nil/blank
    /// seed keeps the bare caption (nil). Each rule pins its own case.
    /// 队列来源行 (PlaybackState.queueOriginCaption, feat 262): nil/空/
    /// 纯空白整行隐藏 (不编造来源), 命名来源读「来自 〈name〉」, 两端
    /// 空白 trim, 内部空白标点逐字。逐规则独立钉。
    static func queueOriginCaptionChecks() {
        precondition(PlaybackState.queueOriginCaption(origin: nil) == nil, "a missing origin hides the row")
        precondition(PlaybackState.queueOriginCaption(origin: "") == nil, "an empty origin hides the row")
        precondition(PlaybackState.queueOriginCaption(origin: "  \n ") == nil, "a blank origin hides the row")
        precondition(PlaybackState.queueOriginCaption(origin: "深夜歌单") == "来自 深夜歌单", "a named origin reads as the playing-from caption")
        precondition(PlaybackState.queueOriginCaption(origin: " 深夜歌单 ") == "来自 深夜歌单", "surrounding whitespace trims before the read")
        precondition(PlaybackState.queueOriginCaption(origin: "深夜 A 面") == "来自 深夜 A 面", "inner whitespace stays verbatim")
    }

    static func radioSourceCaptionChecks() {
        precondition(PlaybackState.radioSourceCaption(seedTitle: nil) == nil, "a missing seed keeps the bare caption")
        precondition(PlaybackState.radioSourceCaption(seedTitle: "") == nil, "an empty seed keeps the bare caption")
        precondition(PlaybackState.radioSourceCaption(seedTitle: "   \n ") == nil, "a blank seed keeps the bare caption")
        precondition(PlaybackState.radioSourceCaption(seedTitle: "晴天") == "接续播放中 · 晴天", "a named seed reads as the playing-from caption")
        precondition(PlaybackState.radioSourceCaption(seedTitle: " 晴天 ") == "接续播放中 · 晴天", "surrounding whitespace trims before the read")
        precondition(PlaybackState.radioSourceCaption(seedTitle: "晴天 (Live)") == "接续播放中 · 晴天 (Live)", "inner whitespace and punctuation stay verbatim")
    }

    /// feat 265 静音 toggle 计划 (PlaybackState.volumeMuteToggle): 正音
    /// 量点击→mute (volume 保住不被写 0); muted 点击→unmute (音量为 0
    /// 时还原上次可闻值); 未静音但音量恰 0 点击→还原 (0 音量读作静默,
    /// 图标点击是恢复手段); 无上次可闻值→恒等空转。逐规则独立钉; 期望
    /// 拆字段比 (元组不 conform Equatable 的悬崖邻域, c31cb6b)。
    static func volumeMuteToggleChecks() {
        var plan = PlaybackState.volumeMuteToggle(volume: 0.7, isMuted: false, lastNonZero: 0.7)
        precondition(plan.volume == 0.7 && plan.isMuted, "an audible click mutes while keeping the slider value")
        plan = PlaybackState.volumeMuteToggle(volume: 0.7, isMuted: true, lastNonZero: 0.7)
        precondition(plan.volume == 0.7 && !plan.isMuted, "a muted click unmutes and keeps the slider value")
        plan = PlaybackState.volumeMuteToggle(volume: 0.0, isMuted: true, lastNonZero: 0.5)
        precondition(plan.volume == 0.5 && !plan.isMuted, "unmuting a zeroed slider restores the last audible level")
        plan = PlaybackState.volumeMuteToggle(volume: 0.0, isMuted: false, lastNonZero: 0.4)
        precondition(plan.volume == 0.4 && !plan.isMuted, "clicking the glyph at zero volume restores the last audible level")
        plan = PlaybackState.volumeMuteToggle(volume: 0.0, isMuted: false, lastNonZero: 0.0)
        precondition(plan.volume == 0.0 && !plan.isMuted, "no audible history and zero volume are a no-op")
        plan = PlaybackState.volumeMuteToggle(volume: 0.9, isMuted: false, lastNonZero: 0.2)
        precondition(plan.volume == 0.9 && plan.isMuted, "muting never overwrites the current slider value")
    }

    /// feat 265 音量字形 (PlaybackState.volumeGlyph): 静音优先 slash,
    /// 否则沿用 87 胶囊既有相位; 边界值严禁落在判定门上 (0.34/0.67 钉
    /// 两侧行为)。
    static func volumeGlyphChecks() {
        precondition(PlaybackState.volumeGlyph(volume: 0.7, isMuted: true) == "speaker.slash.fill", "muted wins the slash glyph at any volume")
        precondition(PlaybackState.volumeGlyph(volume: 0.7, isMuted: false) == "speaker.wave.3.fill", "an audible level above the high gate reads full waves")
        precondition(PlaybackState.volumeGlyph(volume: 0.0, isMuted: false) == "speaker.slash.fill", "zero volume keeps the 87 slash semantics")
        precondition(PlaybackState.volumeGlyph(volume: 0.34, isMuted: false) == "speaker.wave.1.fill", "the exact low gate stays on the low phase")
        precondition(PlaybackState.volumeGlyph(volume: 0.35, isMuted: false) == "speaker.wave.2.fill", "just past the low gate climbs one phase")
        precondition(PlaybackState.volumeGlyph(volume: 0.67, isMuted: false) == "speaker.wave.2.fill", "the exact high gate stays on the mid phase")
        precondition(PlaybackState.volumeGlyph(volume: 0.68, isMuted: false) == "speaker.wave.3.fill", "just past the high gate reads full waves")
    }

    static func queueOrderChecks() {
        let normal = QueueOrder(count: 5, current: 2, shuffled: nil)
        precondition(normal.played == [0, 1] && normal.upcoming == [3, 4])
        let shuffle = [4, 3, 0, 2, 1]
        let order = QueueOrder(count: 5, current: 0, shuffled: shuffle)
        precondition(order.played == [4, 3] && order.upcoming == [2, 1])
        precondition(order.previous(.off) == 3 && order.manualNext(.one) == 2)
        precondition(order.automaticNext(.one) == 0 && order.automaticNext(.off) == 2)
        precondition(order.nextAfterFailure(1) == 2 && order.nextAfterFailure(3) == nil)
        let tail = QueueOrder(count: 5, current: 1, shuffled: shuffle)
        precondition(tail.upcoming.isEmpty && tail.nextAfterFailure(1) == nil)
        precondition(tail.automaticNext(.all) == 4 && tail.manualNext(.off) == nil)
    }

    /// 队列页搜索加歌 (PlaybackState.queueLibraryAddCandidates, feat 268):
    /// each rule pins its own key set — the shared queue-search predicate,
    /// the mediaID dedupe against the live queue, the empty-query gate and
    /// the scope/version chip ride.
    static func queueLibraryAddCandidatesChecks() {
        let base = DemoTrack.bilibiliSample
        func row(_ title: String, _ bvid: String, _ cid: UInt64,
                 artist: String = base.artist, version: String = "") -> DemoTrack {
            DemoTrack(title: title, artist: artist,
                      artworkURL: base.artworkURL, lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL, bvid: bvid, cid: cid,
                      duration: base.duration, version: version,
                      lyricsTranslation: base.lyricsTranslation)
        }
        let library = [
            row("FindA", "BV1FT30QAddA", 0),
            row("FindB", "BV1FT30QAddB", 0),
            row("FindQ", "BV1FT30QAddQ", 7),
            row("SkipC", "BV1FT30QAddC", 0, artist: "OtherSinger"),
            row("FindMv", "BV1FT30QAddM", 0, version: "remix"),
        ]
        let queue = [
            row("Q0", "BV1FT30QAdd0", 0),
            row("Q1", "BV1FT30QAddQ", 7),
        ]
        precondition(PlaybackState.queueLibraryAddCandidates(library: library, queue: queue, query: "find") == [0, 1, 4],
                     "a query keeps library rows passing the same predicate the match list uses, all-chip wide")
        precondition(PlaybackState.queueLibraryAddCandidates(library: library, queue: [], query: "find") == [0, 1, 2, 4],
                     "an empty queue lets every matching library row ride, including the queue row's catalog twin")
        precondition(PlaybackState.queueLibraryAddCandidates(library: library, queue: queue, query: "") == [],
                     "an empty query offers nothing — browsing never spills the catalog into the sheet")
        precondition(PlaybackState.queueLibraryAddCandidates(library: library, queue: queue, query: "other", scope: .artist) == [3],
                     "the artist scope rides the same chip the match list uses")
        precondition(PlaybackState.queueLibraryAddCandidates(library: library, queue: queue, query: "find", versionFilter: .remix) == [4],
                     "the version chip keeps only rows of its own release form in the add tail")
        precondition(PlaybackState.queueLibraryAddCandidates(library: library, queue: queue, query: "find", versionFilter: .mv) == [],
                     "a different form's chip folds every other row out — the add tail rides the match list's narrowing, not a versioned-only loosening")
        precondition(PlaybackState.queueLibraryAddCandidates(library: library, queue: queue, query: "zzz") == [],
                     "a miss over both fields offers nothing")
        precondition(PlaybackState.queueLibraryAddCandidates(
            library: library, queue: queue, query: "find",
            title: { $0.title.hasPrefix("Skip") ? "FindRenamed" : $0.title }) == [0, 1, 3, 4],
            "the title closure overrides display titles, and the dedupe still folds the queued twin")
    }

    /// 队列页搜索加歌的站外搜索面 (PlaybackState.queueCatalogAddAdmissions,
    /// feat 269): each rule pins its own key set — the bvid fold-out against
    /// the live queue (bvid, not mediaID: a hit carries no cid), the
    /// batch-internal collapse, the empty-bvid guard and the cap.
    static func queueCatalogAddAdmissionsChecks() {
        let base = DemoTrack.bilibiliSample
        func row(_ bvid: String, _ cid: UInt64) -> DemoTrack {
            DemoTrack(title: "t\(bvid)", artist: base.artist,
                      artworkURL: base.artworkURL, lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL, bvid: bvid, cid: cid,
                      duration: base.duration, version: "",
                      lyricsTranslation: base.lyricsTranslation)
        }
        func hit(_ bvid: String, title: String = "ht") -> BiliSearchItem {
            BiliSearchItem(bvid: bvid, title: title, author: base.artist,
                           durationSeconds: 120, pic: nil, play: 0)
        }
        let a = hit("BV1FT30QSrhA", title: "HitA")
        let b = hit("BV1FT30QSrhB", title: "HitB")
        let c = hit("BV1FT30QSrhC", title: "HitC")
        precondition(PlaybackState.queueCatalogAddAdmissions(hits: [a, b, c], queue: []) == [a, b, c],
                     "an empty queue admits every hit in endpoint order")
        precondition(PlaybackState.queueCatalogAddAdmissions(hits: [a, b, c], queue: [row("BV1FT30QSrhB", 5)]) == [a, c],
                     "a hit whose bvid the queue already carries folds out — the add face never offers a duplicate")
        precondition(PlaybackState.queueCatalogAddAdmissions(hits: [a, b, a], queue: []) == [a, b],
                     "a repeated bvid inside one batch collapses to its first position")
        precondition(PlaybackState.queueCatalogAddAdmissions(hits: [a, hit("")], queue: []) == [a],
                     "an empty-bvid decode fallback never surfaces as a broken row")
        precondition(PlaybackState.queueCatalogAddAdmissions(hits: [hit("BV1FT30QSrhX")], queue: [row("BV1FT30QSrhX", 9)]) == [],
                     "the fold keys on bvid alone — a queued row with any cid already owns that video, and a hit has no cid to match mediaID by")
        let many = (0..<25).map { hit("BV1FT30QSrh\($0)") }
        let capped = PlaybackState.queueCatalogAddAdmissions(hits: many, queue: [])
        precondition(capped.count == 20 && capped[0].bvid == "BV1FT30QSrh0" && capped[19].bvid == "BV1FT30QSrh19",
                     "a long tail caps at 20 rows, keeping endpoint order")
        precondition(PlaybackState.queueCatalogAddAdmissions(hits: [], queue: [row("BV1FT30QSrhA", 0)]) == [],
                     "no hits, no admissions")
    }

    static func historyPlaybackTracksChecks() {
        let suite = "coretest.historyOrder.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { preconditionFailure() }
        defer { defaults.removePersistentDomain(forName: suite) }
        let entries: [String: Double] = ["A": 100, "C": 300, "B": 300]
        defaults.set(entries, forKey: LocalPlayHistory.storageKey)
        let ordered = LocalPlayHistory.recentBvids(defaults: defaults)
        precondition(ordered == ["B", "C", "A"], "tied times have a stable order")
        precondition(LocalPlayHistory.groups(from: entries).flatMap(\.bvids) == ordered,
                     "grouped rows and playback use the same order")
        let visible = LocalPlayHistory.filtering(bvids: ordered, titles: ["A": "hit", "C": "hit"], query: "hit")
        precondition(visible == ["C", "A"], "search retains visible playback order")
    }

    /// 歌单分组分区 (PlaybackState.playlistGroupsPartition, feat 80):
    /// group blocks read name-ascending, members and the ungrouped tail
    /// keep the page's own order, stale bindings fold out. Each rule pins
    /// its own key set before the merged case.
    static func playlistGroupChecks() {
        let page: [(name: String, bvids: [String])] = [
            ("夜跑", ["BV1"]), ("国风", ["BV2"]), ("Pinned", ["BV3"]), ("Zebra", ["BV4"])
        ]
        let bare = PlaybackState.playlistGroupsPartition(playlists: page, groups: [:])
        precondition(bare.grouped.isEmpty, "no bindings, no group blocks")
        precondition(bare.ungrouped == ["夜跑", "国风", "Pinned", "Zebra"], "an ungrouped page keeps its own order")
        let blanked = PlaybackState.playlistGroupsPartition(playlists: page, groups: ["夜跑": ""])
        precondition(blanked.grouped.isEmpty, "a blank group name never groups")
        precondition(blanked.ungrouped == ["夜跑", "国风", "Pinned", "Zebra"], "a blank-bound list stays ungrouped")
        let grouped = PlaybackState.playlistGroupsPartition(
            playlists: page,
            groups: ["夜跑": "运动", "Zebra": "英文", "国风": "运动", "Pinned": "默认"]
        )
        precondition(grouped.grouped.map(\.group) == ["英文", "运动", "默认"], "group blocks read name-ascending by code point")
        precondition(grouped.grouped[0].names == ["Zebra"], "a lone member still forms its block")
        precondition(grouped.grouped[1].names == ["夜跑", "国风"], "same-group members keep the page's own order")
        precondition(grouped.grouped[2].names == ["Pinned"], "a pinned list groups like any other")
        precondition(grouped.ungrouped.isEmpty, "every bound list leaves the tail")
        let stale = PlaybackState.playlistGroupsPartition(
            playlists: page,
            groups: ["已删歌单": "幽灵组", "国风": "运动"]
        )
        precondition(stale.grouped.count == 1 && stale.grouped[0].group == "运动", "a binding whose list vanished folds out of the read")
        precondition(stale.ungrouped == ["夜跑", "Pinned", "Zebra"], "stale bindings never invent group blocks or rows")
        precondition(PlaybackState.playlistGroupsPartition(playlists: [], groups: ["任意": "组"]).grouped.isEmpty, "no live lists, no groups")

        // 折叠 (feat 83): a collapsed block keeps its slot and header but
        // folds its rows away; the other blocks' rows and the ungrouped
        // tail are untouched, and an unknown collapsed name stays inert.
        let folded = PlaybackState.playlistGroupsPartition(
            playlists: page,
            groups: ["夜跑": "运动", "Zebra": "英文", "国风": "运动", "Pinned": "默认"],
            collapsed: ["运动", "幽灵组"]
        )
        precondition(folded.grouped.map(\.group) == ["英文", "运动", "默认"], "collapsing keeps every block's slot and order")
        precondition(folded.grouped[0].names == ["Zebra"], "an uncollapsed block keeps its rows")
        precondition(folded.grouped[1].names.isEmpty, "a collapsed block folds its rows under its header")
        precondition(folded.grouped[2].names == ["Pinned"], "collapsing one group leaves the others' rows")
        precondition(folded.ungrouped.isEmpty, "collapsing never touches the ungrouped tail")
        let unfolded = PlaybackState.playlistGroupsPartition(
            playlists: page,
            groups: ["夜跑": "运动"],
            collapsed: []
        )
        precondition(unfolded.grouped[0].names == ["夜跑"], "no collapsed names reads like the bare partition")

        // 自定义排序 (feat 84): the order leads the blocks — live names in
        // order order first, unnamed groups trail in code-point order,
        // unknown/duplicate order entries stay inert, and the bare default
        // [] reads exactly like the pre-84 sort.
        let orderedBare = PlaybackState.playlistGroupsPartition(
            playlists: page,
            groups: ["夜跑": "运动", "Zebra": "英文", "国风": "运动", "Pinned": "默认"],
            order: []
        )
        precondition(orderedBare.grouped.map(\.group) == ["英文", "运动", "默认"], "an empty order reads like the bare partition")
        let ordered = PlaybackState.playlistGroupsPartition(
            playlists: page,
            groups: ["夜跑": "运动", "Zebra": "英文", "国风": "运动", "Pinned": "默认"],
            order: ["默认", "运动"]
        )
        precondition(ordered.grouped.map(\.group) == ["默认", "运动", "英文"], "ordered names lead in order order, the unnamed trail by code point")
        let orderedStale = PlaybackState.playlistGroupsPartition(
            playlists: page,
            groups: ["夜跑": "运动", "Zebra": "英文", "国风": "运动", "Pinned": "默认"],
            order: ["英文", "幽灵组", "默认", "英文"]
        )
        precondition(orderedStale.grouped.map(\.group) == ["英文", "默认", "运动"], "unknown order names stay inert and duplicates keep their first slot")
        let orderedFolded = PlaybackState.playlistGroupsPartition(
            playlists: page,
            groups: ["夜跑": "运动", "Zebra": "英文", "国风": "运动", "Pinned": "默认"],
            collapsed: ["运动"],
            order: ["运动", "默认"]
        )
        precondition(orderedFolded.grouped.map(\.group) == ["运动", "默认", "英文"], "the order leads through a collapse too")
        precondition(orderedFolded.grouped[0].names.isEmpty && orderedFolded.grouped[1].names == ["Pinned"], "an ordered collapsed block still folds its rows")

        // 排序的移动 (feat 84): one step up/down the effective order —
        // stored live names first, unnamed groups code-point order —
        // materialized to a full order; blank/unknown groups and edge
        // moves stay inert with nil.
        let solo = ["运动"]
        precondition(PlaybackState.playlistGroupsMovedOrder(order: [], allGroups: solo, group: "运动", up: true) == nil, "a lone group cannot move")
        precondition(PlaybackState.playlistGroupsMovedOrder(order: [], allGroups: solo, group: "运动", up: false) == nil, "a lone group cannot move down either")
        precondition(PlaybackState.playlistGroupsMovedOrder(order: [], allGroups: solo, group: "", up: true) == nil, "a blank group name never moves")
        precondition(PlaybackState.playlistGroupsMovedOrder(order: [], allGroups: solo, group: "幽灵组", up: true) == nil, "an unknown group never moves")
        let trio = ["默认", "运动", "英文"]
        precondition(PlaybackState.playlistGroupsMovedOrder(order: [], allGroups: trio, group: "英文", up: true) == nil, "the first group cannot move up")
        precondition(PlaybackState.playlistGroupsMovedOrder(order: [], allGroups: trio, group: "默认", up: false) == nil, "the last group cannot move down")
        let emptyUp = PlaybackState.playlistGroupsMovedOrder(order: [], allGroups: trio, group: "运动", up: true)
        precondition(emptyUp == ["运动", "英文", "默认"], "an empty order still moves along the code-point line")
        let leadingSwap = PlaybackState.playlistGroupsMovedOrder(order: ["英文", "运动", "默认"], allGroups: trio, group: "运动", up: true)
        precondition(leadingSwap == ["运动", "英文", "默认"], "an up move swaps with the previous effective slot")
        let trailingSwap = PlaybackState.playlistGroupsMovedOrder(order: ["英文"], allGroups: trio, group: "运动", up: false)
        precondition(trailingSwap == ["英文", "默认", "运动"], "a down move crosses the lead/trail boundary too")
        let staleDrop = PlaybackState.playlistGroupsMovedOrder(order: ["幽灵组", "默认"], allGroups: trio, group: "运动", up: true)
        precondition(staleDrop == ["默认", "运动", "英文"], "the materialized order drops names no live group remembers")

        /// 组内播放's flatten (PlaybackState.playlistGroupBvids, feat 81):
        /// members in page order with each member's list order kept, the
        /// blank group name and unknown groups fold to [], and duplicates
        /// across members survive the flatten — playlistOrder owns the
        /// dedupe, pinned right after.
        let flatten = PlaybackState.playlistGroupBvids(
            playlists: page,
            groups: ["夜跑": "运动", "国风": "运动"],
            group: "运动"
        )
        precondition(flatten == ["BV1", "BV2"], "a group flattens in page order, each member's list order kept")
        precondition(PlaybackState.playlistGroupBvids(playlists: page, groups: ["夜跑": "运动"], group: "英文").isEmpty, "an unknown group plays nothing")
        precondition(PlaybackState.playlistGroupBvids(playlists: page, groups: [:], group: "").isEmpty, "a blank group name never plays")
        let twins: [(name: String, bvids: [String])] = [
            ("甲", ["BV9", "BV1"]), ("乙", ["BV1", "BV3"])
        ]
        let overlap = PlaybackState.playlistGroupBvids(playlists: twins, groups: ["甲": "组", "乙": "组"], group: "组")
        precondition(overlap == ["BV9", "BV1", "BV1", "BV3"], "the flatten keeps duplicates; the dedupe is playlistOrder's rule")
        precondition(PlaybackState.playlistOrder(catalogBvids: ["BV9", "BV1", "BV3"], wanted: overlap) == [0, 1, 2], "playlistOrder collapses the flattened duplicates in first-seen order")
        let offCatalog = PlaybackState.playlistOrder(catalogBvids: ["BV9"], wanted: overlap)
        precondition(offCatalog == [0], "playlistOrder folds the flatten's rows the catalog no longer carries")
    }

    /// 歌单页拖动重排 (feat 217): the ungrouped section's stored order
    /// dresses the base list — pinned rows stay locked to the head, dead
    /// stored entries drop out, a first slot wins over repeats, unnamed
    /// rows close in the base order — and one drag reconciles SwiftUI's
    /// original-space destination through the shared moved(). A pinned
    /// source, a destination inside the pinned head, a same-slot drop
    /// and any out-of-range index stay inert with nil; nil never
    /// rewrites the store.
    static func playlistPageReorderChecks() {
        precondition(PlaybackState.playlistPageDisplayOrder(names: ["B", "A"], pinned: [], order: []) == ["B", "A"], "no stored order keeps the base order")
        precondition(
            PlaybackState.playlistPageDisplayOrder(names: ["Alpha", "夜跑", "Zebra"], pinned: [], order: ["夜跑", "Alpha"])
                == ["夜跑", "Alpha", "Zebra"],
            "the stored order dresses the free rows, the rest close in the base order"
        )
        precondition(
            PlaybackState.playlistPageDisplayOrder(names: ["P", "A", "B"], pinned: ["P"], order: ["幽灵", "B", "A", "B"])
                == ["P", "B", "A"],
            "pinned lead, dead entries drop, a first slot wins, unnamed close in base order"
        )
        precondition(PlaybackState.playlistPageDisplayOrder(names: ["P", "A"], pinned: ["P"], order: ["P"]) == ["P", "A"], "a pinned name never enters the free order")
        precondition(PlaybackState.playlistPageDisplayOrder(names: [], pinned: [], order: ["任意"]).isEmpty, "no live rows, no display")

        let names = ["P", "A", "B", "C"]
        let pinned: Set<String> = ["P"]
        let tail = PlaybackState.playlistPageMovedOrder(names: names, pinned: pinned, order: [], from: 2, to: 4)
        precondition(tail == ["P", "A", "C", "B"], "a drag to the tail lands through the shared moved()")
        precondition(
            PlaybackState.playlistPageDisplayOrder(names: names, pinned: pinned, order: tail ?? []) == tail,
            "storing the moved display redresses it unchanged"
        )
        precondition(PlaybackState.playlistPageMovedOrder(names: names, pinned: pinned, order: [], from: 2, to: 1) == ["P", "B", "A", "C"], "a drag onto the head's edge lands after the pinned row, never inside")
        precondition(PlaybackState.playlistPageMovedOrder(names: names, pinned: pinned, order: [], from: 0, to: 2) == nil, "dragging a pinned row stays inert")
        precondition(PlaybackState.playlistPageMovedOrder(names: names, pinned: pinned, order: [], from: 2, to: 0) == nil, "a destination inside the pinned head stays inert")
        precondition(PlaybackState.playlistPageMovedOrder(names: names, pinned: pinned, order: [], from: 1, to: 1) == nil, "a same-slot drop stays inert")
        precondition(PlaybackState.playlistPageMovedOrder(names: names, pinned: pinned, order: [], from: 4, to: 1) == nil, "a source past the end stays inert")
        precondition(PlaybackState.playlistPageMovedOrder(names: names, pinned: pinned, order: [], from: 1, to: 5) == nil, "a destination past the tail's edge stays inert")
        precondition(PlaybackState.playlistPageMovedOrder(names: names, pinned: pinned, order: [], from: -1, to: 1) == nil, "a negative source stays inert")
        precondition(PlaybackState.playlistPageMovedOrder(names: [], pinned: [], order: [], from: 0, to: 0) == nil, "an empty page never moves")
    }

    /// 歌单页网格视图 (feat 219) 的列数分段:门语义 >= 600 → 3,门两侧
    /// 各钉一侧 (600 恰落宽侧、599.5 落窄侧);nil / NaN / ∞ / 非正值
    /// 全部回落两列,GeometryReader 首帧的哨兵永远拿不到三列。
    static func playlistGridColumnsChecks() {
        precondition(PlaybackState.playlistGridColumns(width: 390) == 2, "an iPhone-width pane stays two columns")
        precondition(PlaybackState.playlistGridColumns(width: 768) == 3, "an iPad-width pane widens to three columns")
        precondition(PlaybackState.playlistGridColumns(width: 599.5) == 2, "just under the gate stays two columns")
        precondition(PlaybackState.playlistGridColumns(width: 600) == 3, "exactly at the gate lands on the wide side")
        precondition(PlaybackState.playlistGridColumns(width: nil) == 2, "an unmeasured width falls back to two columns")
        precondition(PlaybackState.playlistGridColumns(width: Double.nan) == 2, "a NaN sentinel never widens the grid")
        precondition(PlaybackState.playlistGridColumns(width: Double.infinity) == 2, "an infinite sentinel never widens the grid")
        precondition(PlaybackState.playlistGridColumns(width: 0) == 2, "a zero width falls back to two columns")
        precondition(PlaybackState.playlistGridColumns(width: -40) == 2, "a negative width falls back to two columns")
    }

    /// 歌单分组绑定 store (LocalPlaylistGroupStore, feat 80): blank
    /// inputs are inert, one group per list (a re-assign moves over),
    /// group deletion folds its members back to ungrouped, and inert
    /// repeats stay inert — all through an isolated defaults suite.
    static func playlistGroupStoreChecks() {
        let suite = "coretest.playlistgroups.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistGroupStore.all(defaults: defaults).isEmpty, "a fresh store holds no bindings")
        precondition(LocalPlaylistGroupStore.group(for: "夜跑", defaults: defaults) == nil)
        precondition(LocalPlaylistGroupStore.names(defaults: defaults).isEmpty, "no bindings, no group names")
        LocalPlaylistGroupStore.assign("", to: "运动", defaults: defaults)
        precondition(LocalPlaylistGroupStore.all(defaults: defaults).isEmpty, "a blank list name is inert")
        LocalPlaylistGroupStore.assign("夜跑", to: "   ", defaults: defaults)
        precondition(LocalPlaylistGroupStore.all(defaults: defaults).isEmpty, "a blank group name is inert")
        LocalPlaylistGroupStore.assign("夜跑", to: "运动", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "夜跑", defaults: defaults) == "运动", "the binding round-trips")
        LocalPlaylistGroupStore.assign("国风", to: "音乐", defaults: defaults)
        LocalPlaylistGroupStore.assign("Zebra", to: "运动", defaults: defaults)
        precondition(LocalPlaylistGroupStore.names(defaults: defaults) == ["运动", "音乐"], "group names read name-ascending by code point")
        LocalPlaylistGroupStore.assign("夜跑", to: "音乐", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "夜跑", defaults: defaults) == "音乐", "a list that already belonged elsewhere moves over")
        precondition(LocalPlaylistGroupStore.names(defaults: defaults) == ["运动", "音乐"], "the vacated group keeps its remaining member")
        LocalPlaylistGroupStore.unassign("夜跑", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "夜跑", defaults: defaults) == nil, "an unassignment drops the binding")
        LocalPlaylistGroupStore.unassign("夜跑", defaults: defaults)
        precondition(LocalPlaylistGroupStore.names(defaults: defaults) == ["运动", "音乐"], "unassigning twice stays inert")
        LocalPlaylistGroupStore.assign("夜跑", to: "运动", defaults: defaults)
        LocalPlaylistGroupStore.remove("运动", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "夜跑", defaults: defaults) == nil, "removing a group folds its members back to ungrouped")
        LocalPlaylistGroupStore.remove("不存在的组", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "国风", defaults: defaults) == "音乐", "removing an unknown group stays inert")

        // Rename rules (feat 82): one write moves every member, a blank
        // new name / self-rename / unknown group stays inert, and a rename
        // onto a live group merges into one block.
        LocalPlaylistGroupStore.rename("不存在的组", to: "新组", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "国风", defaults: defaults) == "音乐", "renaming an unknown group stays inert")
        LocalPlaylistGroupStore.assign("夜跑", to: "运动", defaults: defaults)
        LocalPlaylistGroupStore.assign("国风", to: "音乐", defaults: defaults)
        LocalPlaylistGroupStore.assign("Zebra", to: "运动", defaults: defaults)
        LocalPlaylistGroupStore.rename("运动", to: "   ", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "夜跑", defaults: defaults) == "运动", "a blank new name stays inert")
        LocalPlaylistGroupStore.rename("运动", to: "运动", defaults: defaults)
        precondition(LocalPlaylistGroupStore.names(defaults: defaults) == ["运动", "音乐"], "a self-rename stays inert")
        LocalPlaylistGroupStore.rename("运动", to: " 健美 ", defaults: defaults)
        precondition(LocalPlaylistGroupStore.group(for: "夜跑", defaults: defaults) == "健美"
            && LocalPlaylistGroupStore.group(for: "Zebra", defaults: defaults) == "健美",
            "the rename moves every member in one write")
        precondition(LocalPlaylistGroupStore.names(defaults: defaults) == ["健美", "音乐"], "the trimmed new name sorts by code point")
        LocalPlaylistGroupStore.rename("健美", to: "音乐", defaults: defaults)
        precondition(LocalPlaylistGroupStore.names(defaults: defaults) == ["音乐"], "renaming onto a live group merges into one block")
        precondition(LocalPlaylistGroupStore.group(for: "夜跑", defaults: defaults) == "音乐"
            && LocalPlaylistGroupStore.group(for: "国风", defaults: defaults) == "音乐",
            "both sides' members land in the merged block")
    }

    /// 歌单描述 store (LocalPlaylistDescriptionStore, feat 85): drafts trim
    /// and cap, blanks clear, a blank list name is inert, a rename moves
    /// the prose, and absent entries stay inert on every path — all
    /// through an isolated defaults suite.
    static func playlistDescriptionStoreChecks() {
        let suite = "coretest.playlistdescriptions.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalPlaylistDescriptionStore.all(defaults: defaults).isEmpty, "a fresh store holds no prose")
        precondition(LocalPlaylistDescriptionStore.text(for: "夜跑", defaults: defaults) == "", "a list without a description reads empty")
        precondition(LocalPlaylistDescriptionStore.normalize("  深夜奔跑的歌单。\n") == "深夜奔跑的歌单。", "a draft trims its leading/trailing whitespace")
        LocalPlaylistDescriptionStore.record("  \n\t ", for: "夜跑", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.all(defaults: defaults).isEmpty, "a whitespace-only draft clears without writing")
        LocalPlaylistDescriptionStore.record("晚安歌单", for: "", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.all(defaults: defaults).isEmpty, "a blank list name is inert")
        LocalPlaylistDescriptionStore.record("深夜奔跑的歌单。", for: "夜跑", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.text(for: "夜跑", defaults: defaults) == "深夜奔跑的歌单。", "the description round-trips")
        LocalPlaylistDescriptionStore.record(String(repeating: "长", count: LocalPlaylistDescriptionStore.maxLength + 7), for: "国风", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.text(for: "国风", defaults: defaults).count == LocalPlaylistDescriptionStore.maxLength, "a draft caps at the ceiling")
        LocalPlaylistDescriptionStore.record("换一篇简介", for: "夜跑", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.text(for: "夜跑", defaults: defaults) == "换一篇简介", "a second draft replaces the first")
        LocalPlaylistDescriptionStore.record("", for: "国风", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.text(for: "国风", defaults: defaults) == "", "an empty draft clears the entry")
        precondition(LocalPlaylistDescriptionStore.all(defaults: defaults) == ["夜跑": "换一篇简介"], "only the untouched description survives the clear")

        // Rename rules: a rename moves the prose, an absent one and a
        // self-move stay inert, and a move onto an occupied target
        // replaces it (the list rename already guarantees the target is
        // fresh, so the store matches its caller's guarantees).
        LocalPlaylistDescriptionStore.move(from: "不存在的歌单", to: "新名", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.all(defaults: defaults) == ["夜跑": "换一篇简介"], "moving an absent description stays inert")
        LocalPlaylistDescriptionStore.move(from: "夜跑", to: "夜跑", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.all(defaults: defaults) == ["夜跑": "换一篇简介"], "a self-move stays inert")
        LocalPlaylistDescriptionStore.move(from: "夜跑", to: "晚安电台", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.text(for: "夜跑", defaults: defaults) == "" && LocalPlaylistDescriptionStore.text(for: "晚安电台", defaults: defaults) == "换一篇简介", "a rename moves the prose verbatim")
        LocalPlaylistDescriptionStore.record("别撞掉我", for: "在住", defaults: defaults)
        LocalPlaylistDescriptionStore.move(from: "晚安电台", to: "在住", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.text(for: "在住", defaults: defaults) == "换一篇简介", "a move onto an occupied target replaces its prose")

        // Delete rules: an absent delete is inert, and the one left
        // behind stays put.
        LocalPlaylistDescriptionStore.delete("从未存在", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.all(defaults: defaults) == ["在住": "换一篇简介"], "deleting an absent description stays inert")
        LocalPlaylistDescriptionStore.delete("在住", defaults: defaults)
        precondition(LocalPlaylistDescriptionStore.all(defaults: defaults).isEmpty, "the delete drops the entry")
    }

    /// Appearance choice (LocalColorSchemeStore): the tag trio labels, the
    /// absent/unknown reads land on 深色 (the original all-dark look), and
    /// the round-trip persists each option through an isolated suite.
    static func colorSchemeChecks() {
        precondition(LocalColorSchemeStore.Option.allCases == [.system, .light, .dark], "three options in menu order")
        precondition(LocalColorSchemeStore.Option.system.label == "跟随系统")
        precondition(LocalColorSchemeStore.Option.light.label == "浅色")
        precondition(LocalColorSchemeStore.Option.dark.label == "深色")
        precondition(LocalColorSchemeStore.option(fromTag: nil) == .dark, "an absent tag reads dark")
        precondition(LocalColorSchemeStore.option(fromTag: "") == .dark, "an empty tag reads dark")
        precondition(LocalColorSchemeStore.option(fromTag: "neon") == .dark, "an unknown tag reads dark")
        precondition(LocalColorSchemeStore.option(fromTag: "light") == .light, "a known tag decodes")

        let suite = "coretest.colorscheme.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalColorSchemeStore.option(defaults: defaults) == .dark, "no choice stored yet reads dark")
        for option in LocalColorSchemeStore.Option.allCases {
            LocalColorSchemeStore.save(option, defaults: defaults)
            precondition(LocalColorSchemeStore.option(defaults: defaults) == option, "\(option.rawValue) round-trips")
        }
        defaults.set("system", forKey: LocalColorSchemeStore.storageKey)
        precondition(LocalColorSchemeStore.option(defaults: defaults) == .system, "the raw tag path decodes too")
    }

    /// Queue persistence (LocalQueueStore + DemoTrack Codable): a snapshot
    /// round-trips with its rows intact (lyrics rebuild through the stored
    /// timestamp spelling), the index clamps, and an unparsable snapshot
    /// reads as nil so a corrupt save falls back to the catalog seed.
    static func queueStoreChecks() {
        let suite = "coretest.queue.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalQueueStore.load(defaults: defaults) == nil, "no queue stored yet")

        let track = DemoTrack.bilibiliSample
        let id = LocalQueueStore.save(tracks: [track, track], index: 1, shuffledOrder: [1, 0], defaults: defaults)!
        let snapshot = LocalQueueStore.load(defaults: defaults)
        let restored = snapshot?.tracks ?? []
        precondition(restored.count == 2, "both rows survive the round trip")
        precondition(restored[0].bvid == track.bvid && restored[0].cid == track.cid, "the row's identity survives")
        precondition(restored[0].title == track.title && restored[0].artist == track.artist, "the row's text survives")
        precondition(restored[0].lyrics.count == track.lyrics.count, "the lyrics survive")
        precondition(restored[0].lyrics.map(\.seconds) == track.lyrics.map(\.seconds), "the lyric timeline survives")
        precondition(restored[0].artworkURL == track.artworkURL, "the artwork survives")
        precondition(snapshot?.index == 1 && snapshot?.shuffledOrder == [1, 0], "cursor and shuffle order reopen together")

        LocalQueueStore.saveIndex(0, id: id, defaults: defaults)
        precondition(LocalQueueStore.load(defaults: defaults)?.index == 0, "the cursor updates independently")
        LocalQueueStore.saveOrder(nil, id: id, defaults: defaults)
        precondition(LocalQueueStore.load(defaults: defaults)?.shuffledOrder == nil, "disabling shuffle clears its saved order")

        LocalQueueStore.save(tracks: [track, track], index: 1, shuffledOrder: [1, 1], defaults: defaults)
        let replacement = LocalQueueStore.load(defaults: defaults)
        precondition(replacement?.index == 1, "a previous queue cursor cannot select a replacement row")
        precondition(replacement?.shuffledOrder == nil, "duplicate positions are discarded")

        let corrupt: [String: Any] = ["id": "bad", "tracks": Data("not json".utf8)]
        defaults.set(corrupt, forKey: LocalQueueStore.snapshotKey)
        precondition(LocalQueueStore.load(defaults: defaults) == nil, "an unparsable snapshot reads as unstored")

        // Duration headline (YouTube Music's playlist length line):
        // sub-minute queues stay bare, the minute rounding rounds up at
        // the half, and hours split out past 60.
        precondition(PlaybackState.queueSummary(count: 0, totalSeconds: 300) == "", "an empty queue shows no headline")
        precondition(PlaybackState.queueSummary(count: 12, totalSeconds: 20) == "12 首", "a sub-minute queue drops the duration")
        precondition(PlaybackState.queueSummary(count: 12, totalSeconds: 60) == "12 首 · 1 分钟", "exactly one minute reads plainly")
        precondition(PlaybackState.queueSummary(count: 12, totalSeconds: 2820) == "12 首 · 47 分钟", "a mid-length queue reads in minutes")
        precondition(PlaybackState.queueSummary(count: 12, totalSeconds: 3570) == "12 首 · 1 小时", "59.5 minutes rounds up into the hour split")
        precondition(PlaybackState.queueSummary(count: 12, totalSeconds: 3600) == "12 首 · 1 小时", "a whole hour drops the minute tail")
        precondition(PlaybackState.queueSummary(count: 12, totalSeconds: 3810) == "12 首 · 1 小时 4 分钟", "hours and minutes split together")
    }

    /// End-of-track repeat decisions: one stays put, all wraps past the end,
    /// off advances only while tracks remain, and empty queues stop cleanly.
    static func repeatDecisionChecks() {
        precondition(PlaybackState.repeatAdvance(mode: .one, index: 3, count: 5) == 3, "repeat-one replays the same track")
        precondition(PlaybackState.repeatAdvance(mode: .all, index: 4, count: 5) == 0, "repeat-all wraps past the end")
        precondition(PlaybackState.repeatAdvance(mode: .all, index: 0, count: 5) == 1)
        precondition(PlaybackState.repeatAdvance(mode: .off, index: 3, count: 5) == 4)
        precondition(PlaybackState.repeatAdvance(mode: .off, index: 4, count: 5) == nil, "repeat-off stops at the last track")
        precondition(PlaybackState.repeatAdvance(mode: .all, index: 0, count: 0) == nil, "empty queue must not crash")
        precondition(PlaybackState.repeatAdvance(mode: .all, index: 0, count: 1) == 0, "single track still loops under repeat-all")
        precondition(PlaybackState.repeatAdvance(mode: .one, index: 0, count: 1) == 0)
    }

    /// Manual transport skips: repeat-one/repeat-all both wrap at the queue
    /// end (repeat-one only pins auto-advance in place — it must not disable
    /// the next button), while repeat-off stops. Same normalization covers
    /// the previous button (first track under .off restarts in place).
    static func manualSkipDecisionChecks() {
        precondition(PlaybackState.manualSkipAdvance(mode: .one, index: 4, count: 5) == 0, "repeat-one manual skip wraps at the end")
        precondition(PlaybackState.manualSkipAdvance(mode: .all, index: 4, count: 5) == 0)
        precondition(PlaybackState.manualSkipAdvance(mode: .one, index: 2, count: 5) == 3)
        precondition(PlaybackState.manualSkipAdvance(mode: .off, index: 2, count: 5) == 3)
        precondition(PlaybackState.manualSkipAdvance(mode: .off, index: 4, count: 5) == nil, "repeat-off stops at the last track")
        precondition(PlaybackState.manualSkipAdvance(mode: .one, index: 0, count: 1) == 0, "single track still loops under repeat-one skip")
        precondition(PlaybackState.manualSkipAdvance(mode: .all, index: 0, count: 1) == 0, "single track replays in place under repeat-all (feat 162 C1)")
        precondition(PlaybackState.manualSkipAdvance(mode: .off, index: 0, count: 1) == nil, "repeat-off single track still stops")
        precondition(PlaybackState.manualSkipAdvance(mode: .off, index: 0, count: 0) == nil, "empty queue must not crash")
    }

    /// Failure-face copy: known Bili shapes map to their guidance lines and
    /// foreign errors (URLError etc.) collapse into the generic network line.
    static func failureTextChecks() {
        precondition(PlaybackState.failureText(for: BiliDirectError.needLogin).contains("登录"))
        precondition(PlaybackState.failureText(for: BiliDirectError.badRelatedResponse).contains("风控"))
        precondition(PlaybackState.failureText(for: BiliDirectError.badViewResponse).contains("风控"))
        precondition(PlaybackState.failureText(for: URLError(.timedOut)).contains("网络"))
    }

    /// LRC parsing: both timestamp spellings, multi-timestamp fan-out, and
    /// metadata/prose rejected rather than leaking brackets into the list.
    static func lyricParserChecks() {
        let standard = LyricLine.parse("[00:08.34]first"[...])
        precondition(standard.count == 1, "standard mm:ss.xx should parse")
        precondition(abs(standard[0].seconds - 8.34) < 0.001)
        precondition(standard[0].text == "first")

        let colon = LyricLine.parse("[01:02:03]second"[...])
        precondition(colon.count == 1 && abs(colon[0].seconds - 62.03) < 0.001, "mm:ss:xx variant should parse")

        let multi = LyricLine.parse("[00:01.00][00:05.50]chorus"[...])
        precondition(multi.count == 2, "multi-timestamp line should fan out")
        precondition(multi.map(\.seconds) == [1.0, 5.5])
        precondition(multi.allSatisfy { $0.text == "chorus" })

        precondition(LyricLine.parse("[ti:song]"[...]).isEmpty, "metadata tags are not lyrics")
        precondition(LyricLine.parse("prose without a timestamp"[...]).isEmpty)
        precondition(LyricLine.parse("[12]"[...]).isEmpty, "malformed tag must not become a lyric")
        precondition(LyricLine.parse("[00:aa]x"[...]).isEmpty)
        precondition(LyricLine.parse("[00:08.3][00:09.125]x"[...]).map(\.seconds) == [8.3, 9.125])
        precondition(LyricLine.parse("[00:nan]x"[...]).isEmpty)
        precondition(LyricLine.parse("[00::12]x"[...]).isEmpty)
    }

    /// LRC 回退源选曲纯函数: 清洗/归一化/评分三面。判别门取值避开
    /// 阈值边界(delta=5/15 恰在门上,用 3/40)。
    static func netEaseLyricsChecks() {
        precondition(NetEaseLyrics.cleanQuery("晴天 [Live]") == "晴天", "bracket segment must be dropped")
        precondition(NetEaseLyrics.cleanQuery("晴天 ( Piano Ver.) 【高清】") == "晴天", "half/full-width brackets strip and collapse")
        precondition(NetEaseLyrics.cleanQuery("[Live]") == "[Live]", "fully-wrapped title falls back to the original")
        precondition(NetEaseLyrics.cleanQuery("晴天   Live  版") == "晴天 Live 版")
        precondition(NetEaseLyrics.cleanQuery("晴天") == "晴天")
        precondition(NetEaseLyrics.cleanQuery("   ") == nil, "blank title skips the LRC leg")

        precondition(NetEaseLyrics.normalized("QingTian ") == NetEaseLyrics.normalized("qingtian"))
        precondition(NetEaseLyrics.normalized("晴 天") == "晴天")

        let exact = NetEaseLyrics.Song(id: 1, name: "晴天", artist: "周杰伦", durationMS: 269_000)
        let partial = NetEaseLyrics.Song(id: 2, name: "晴天钢琴版", artist: "", durationMS: 269_000)
        precondition(NetEaseLyrics.pickSong([partial, exact], matching: "晴天", artist: "", duration: 269) == exact,
                     "exact name beats a contains match regardless of order")

        let wrongName = NetEaseLyrics.Song(id: 3, name: "夜曲", artist: "周杰伦", durationMS: 269_000)
        precondition(NetEaseLyrics.pickSong([wrongName], matching: "晴天", artist: "周杰伦", duration: 269) == nil,
                     "a zero name score is never selected even with artist overlap")

        let upArtist = NetEaseLyrics.Song(id: 4, name: "晴天", artist: "老番茄", durationMS: 269_000)
        let noArtist = NetEaseLyrics.Song(id: 5, name: "晴天", artist: "", durationMS: 269_000)
        precondition(NetEaseLyrics.pickSong([noArtist, upArtist], matching: "晴天", artist: "老番茄", duration: 269) == upArtist,
                     "artist overlap breaks the exact-name tie")

        let close = NetEaseLyrics.Song(id: 6, name: "晴天", artist: "周杰伦", durationMS: 266_000)
        let far = NetEaseLyrics.Song(id: 7, name: "晴天", artist: "周杰伦", durationMS: 309_000)
        precondition(NetEaseLyrics.pickSong([far, close], matching: "晴天", artist: "周杰伦", duration: 269) == close,
                     "duration proximity breaks the full tie")

        let first = NetEaseLyrics.Song(id: 8, name: "晴天", artist: "周杰伦", durationMS: 269_000)
        let second = NetEaseLyrics.Song(id: 9, name: "晴天", artist: "周杰伦", durationMS: 269_000)
        precondition(NetEaseLyrics.pickSong([first, second], matching: "晴天", artist: "周杰伦", duration: 269) == first,
                     "stable tie keeps the first candidate")
        precondition(NetEaseLyrics.pickSong([], matching: "晴天", artist: "", duration: 269) == nil)
        precondition(NetEaseLyrics.pickSong([exact], matching: "  ", artist: "", duration: 269) == nil,
                     "blank query yields no pick")
    }

    static func playStateChecks() {
        precondition(PlaybackState.clockText(754.7) == "12:34")
        precondition(PlaybackState.clockText(.nan) == "0:00")
        // YTM's clock rolls hours into h:mm:ss — run 47329537266's hit
        // streamed 25142s and rendered as 419:02.
        precondition(PlaybackState.clockText(25142) == "6:59:02")
        precondition(PlaybackState.clockText(3599.9) == "59:59")
        precondition(PlaybackState.clockText(3600) == "1:00:00")
        var state = PlaybackState(duration: 181, lyricTimes: [0, 8, 16])
        state.play()
        state.seek(progress: 8.5 / 181)
        precondition(state.lyricIndex == 1)
        state.seek(progress: .nan)
        precondition(state.lyricIndex == 1)
        precondition(state.setDuration(90) && abs(state.progress * state.duration - 8.5) < 0.0001)
        precondition(!state.setDuration(.infinity) && !state.setDuration(0))
        state.setLyricTimes([0, 4, 8, 8, 10])
        precondition(state.lyricIndex == 3 && state.isPlaying, "updated cues keep the same clock and take the last matching timestamp")
        state.seek(progress: 2)
        precondition(state.progress == 1 && state.isPlaying, "seeking does not supersede the player's play/pause state")

        var synced = PlaybackState(duration: 100, lyricTimes: [0, 10, 20])
        synced.play()
        synced.sync(seconds: 12)
        precondition(abs(synced.progress - 0.12) < 0.0001)
        precondition(synced.lyricIndex == 1)
        synced.sync(seconds: -3)
        precondition(abs(synced.progress - 0.12) < 0.0001)
        synced.sync(seconds: .nan)
        precondition(abs(synced.progress - 0.12) < 0.0001)
        synced.sync(seconds: 40)
        precondition(abs(synced.progress - 0.4) < 0.0001)
        precondition(synced.lyricIndex == 2)
        synced.sync(seconds: 100)
        precondition(synced.progress == 1 && synced.isPlaying, "catalog duration is not an end-of-playback signal")
        synced.pause()
        precondition(!synced.isPlaying)
    }

    @MainActor
    static func playbackStreamChecks() async {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PlaybackFixture.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let client = BiliDirectClient(session: session)
        var attempts: [String] = []
        for (id, expected) in [("BVFallback", 2), ("BVTransient", 3), ("BVDropped", 2), ("BVOffline", 1), ("BVLimited", 1)] {
            attempts.removeAll()
            let result = await client.playbackStream(bvid: id, cid: 1, video: false,
                                                     videoQuality: nil, audioQuality: nil, progressiveFirst: false) {
                attempts.append($0)
            }
            precondition(attempts.count == expected && attempts.first?.contains("DASH") == true)
            if id == "BVFallback" || id == "BVDropped" {
                precondition(result?.isMuxed == true && attempts.last?.contains("MP4") == true)
            } else { precondition(result == nil) }
        }
    }

    static func streamResolverChecks() {
        // fnval=16 DASH payload: audio and video resolve to the first CDN URLs.
        let dash = #"{"code":0,"message":"OK","data":{"dash":{"audio":[{"baseUrl":"https://upos.example/audio.m4s","base_url":"https://upos.example/audio-fallback.m4s"}],"video":[{"base_url":"https://upos.example/video.m4s"}]}}}"#
        let stream = BilibiliStreamResolver.resolve(Data(dash.utf8))
        precondition(stream?.audioURL?.absoluteString == "https://upos.example/audio.m4s")
        precondition(stream?.videoURL?.absoluteString == "https://upos.example/video.m4s")

        // Legacy progressive payload (durl) serves one URL for both tracks.
        let durl = #"{"code":0,"data":{"durl":[{"url":"https://upos.example/progressive.mp4"}]}}"#
        let fallback = BilibiliStreamResolver.resolve(Data(durl.utf8))
        precondition(fallback?.audioURL?.absoluteString == "https://upos.example/progressive.mp4")
        precondition(fallback?.videoURL?.absoluteString == "https://upos.example/progressive.mp4")

        // Error codes and malformed bodies resolve to nothing.
        precondition(BilibiliStreamResolver.resolve(Data(#"{"code":-404,"data":{}}"#.utf8)) == nil)
        precondition(BilibiliStreamResolver.resolve(Data("not json".utf8)) == nil)
        precondition(BilibiliStreamResolver.resolve(Data()) == nil)

        // The request URL carries the query Bilibili's API expects.
        let request = BilibiliStreamResolver.requestURL(bvid: "BV1d6Et6WE8E", cid: 38935396652)
        precondition(request?.absoluteString == "https://api.bilibili.com/x/player/playurl?fnval=16&fnver=0&fourk=1&bvid=BV1d6Et6WE8E&cid=38935396652")

        // Progressive html5 request keeps its own query shape, asking for
        // 720P directly (the API serves qn=64 without login on this platform).
        let html5 = BilibiliStreamResolver.html5RequestURL(bvid: "BV1d6Et6WE8E", cid: 38935396652)
        precondition(html5?.absoluteString == "https://api.bilibili.com/x/player/playurl?fnval=0&platform=html5&high_quality=1&qn=64&bvid=BV1d6Et6WE8E&cid=38935396652")

        // Backup CDN URLs survive resolution in both payload spellings.
        let dashBackups = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"dash":{"audio":[{"baseUrl":"https://a.primary","backupUrl":["https://a.backup1","https://a.backup2"]}],"video":[{"base_url":"https://v.primary","backup_url":["https://v.backup"]}]}}}"#.utf8))
        precondition(dashBackups?.audioBackups.map(\.absoluteString) == ["https://a.backup1", "https://a.backup2"])
        precondition(dashBackups?.videoBackups.map(\.absoluteString) == ["https://v.backup"])
        let durlBackups = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"durl":[{"url":"https://p.primary","backup_url":["https://p.backup"]}]}}"#.utf8))
        precondition(durlBackups?.audioBackups.map(\.absoluteString) == ["https://p.backup"])
        precondition(durlBackups?.videoBackups.map(\.absoluteString) == ["https://p.backup"])

        let missingPrimary = #"{"code":0,"data":{"dash":{"audio":[{"id":30280,"baseUrl":""},{"id":30216,"baseUrl":"bad","backupUrl":["//a.bilivideo.cn/1?sig=%2B%3D","https://b.bilivideo.com/2"],"backup_url":["http://a.bilivideo.cn/1?sig=%2B%3D","https://b.bilivideo.com/2"]}]}}}"#
        let repaired = BilibiliStreamResolver.resolve(Data(missingPrimary.utf8), preferredAudioID: 30280)
        precondition(repaired?.audioQualityID == 30216)
        precondition(repaired?.audioURL?.absoluteString == "https://a.bilivideo.cn/1?sig=%2B%3D")
        precondition(repaired?.audioBackups.map(\.absoluteString) == ["https://b.bilivideo.com/2"])
        let mp4 = #"{"code":0,"data":{"durl":[{"url":"","backupUrl":["//cdn.bilivideo.com/main.mp4"]}]}}"#
        precondition(BilibiliStreamResolver.resolve(Data(mp4.utf8))?.isMuxed == true)
        precondition(StreamProxyServer.permits(URL(string: "https://a.bilivideo.cn/signed")!))
        precondition(!StreamProxyServer.permits(URL(string: "https://otherbilivideo.com/signed")!))
        precondition(!StreamProxyServer.permits(URL(string: "https://a.bilivideo.cn.example/signed")!))

        // Quality tier: the DASH video's qn id and the progressive payload's
        // quality field both surface as the label the site shows; neither
        // spelling leaves the chip hidden and unknown ids show their number.
        let dashTier = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"dash":{"audio":[{"baseUrl":"https://a.primary"}],"video":[{"base_url":"https://v.primary","id":116}]}}}"#.utf8))
        precondition(dashTier?.qualityID == 116)
        precondition(dashTier?.videoTiers.map(\.id) == [116])
        let durlTier = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"quality":64,"durl":[{"url":"https://p.primary"}]}}"#.utf8))
        precondition(durlTier?.qualityID == 64)
        precondition(durlTier?.videoTiers.isEmpty == true)
        precondition(BilibiliStreamResolver.resolve(Data(dash.utf8))?.qualityID == nil)
        precondition(BilibiliStreamResolver.qualityLabel(for: nil) == nil)
        precondition(BilibiliStreamResolver.qualityLabel(for: 80) == "1080P")
        precondition(BilibiliStreamResolver.qualityLabel(for: 999) == "999")

        // pickTier: the preferred tier wins when the payload offers it and
        // the payload's own first entry answers otherwise.
        let tierA = BilibiliStream.Tier(id: 32, url: URL(string: "https://v.480"), backups: [])
        let tierB = BilibiliStream.Tier(id: 16, url: URL(string: "https://v.360"), backups: [])
        precondition(BilibiliStreamResolver.pickTier([tierA, tierB], preferred: 16)?.id == 16)
        precondition(BilibiliStreamResolver.pickTier([tierA, tierB], preferred: 80)?.id == 32)
        precondition(BilibiliStreamResolver.pickTier([tierA, tierB], preferred: nil)?.id == 32)
        precondition(BilibiliStreamResolver.pickTier([BilibiliStream.Tier](), preferred: 16) == nil)

        // A preferredVideoID threads through resolve: the chosen tier
        // becomes the video URL and its id the loaded quality.
        let twoTiers = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"dash":{"audio":[{"baseUrl":"https://a.primary"}],"video":[{"base_url":"https://v.480","id":32},{"base_url":"https://v.360","id":16}]}}}"#.utf8), preferredVideoID: 16)
        precondition(twoTiers?.videoURL?.absoluteString == "https://v.360")
        precondition(twoTiers?.qualityID == 16)
        precondition(twoTiers?.videoTiers.map(\.id) == [32, 16])

        // 音质: the payload's kbps ladder surfaces as audio tiers with the
        // chosen id, the preferred audio id wins the same pickTier way, and
        // an id-less fixture payload still resolves through the fallback.
        let audioLadder = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"dash":{"audio":[{"baseUrl":"https://a.320","id":30280},{"baseUrl":"https://a.192","id":30232},{"baseUrl":"https://a.64","id":30216}],"video":[{"base_url":"https://v.primary"}]}}}"#.utf8))
        precondition(audioLadder?.audioTiers.map(\.id) == [30280, 30232, 30216])
        precondition(audioLadder?.audioURL?.absoluteString == "https://a.320")
        precondition(audioLadder?.audioQualityID == 30280)
        let audioPreferred = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"dash":{"audio":[{"baseUrl":"https://a.320","id":30280},{"baseUrl":"https://a.64","id":30216}],"video":[{"base_url":"https://v.primary"}]}}}"#.utf8), preferredAudioID: 30216)
        precondition(audioPreferred?.audioURL?.absoluteString == "https://a.64")
        precondition(audioPreferred?.audioQualityID == 30216)
        let audioMissing = BilibiliStreamResolver.resolve(Data(#"{"code":0,"data":{"dash":{"audio":[{"baseUrl":"https://a.320","id":30280}],"video":[{"base_url":"https://v.primary"}]}}}"#.utf8), preferredAudioID: 30216)
        precondition(audioMissing?.audioURL?.absoluteString == "https://a.320")
        precondition(audioMissing?.audioQualityID == 30280)
        let audioFixture = BilibiliStreamResolver.resolve(Data(dash.utf8))
        precondition(audioFixture?.audioTiers.isEmpty == true)
        precondition(audioFixture?.audioQualityID == nil)
        precondition(audioFixture?.audioURL?.absoluteString == "https://upos.example/audio.m4s")
        precondition(BilibiliStreamResolver.audioLabel(for: nil) == nil)
        precondition(BilibiliStreamResolver.audioLabel(for: 30280) == "320K")
        precondition(BilibiliStreamResolver.audioLabel(for: 30232) == "192K")
        precondition(BilibiliStreamResolver.audioLabel(for: 30216) == "64K")
        precondition(BilibiliStreamResolver.audioLabel(for: 999) == "999")
    }

    /// End-to-end check of the loopback proxy: an echo origin echoes back the
    /// Referer/User-Agent/Range it received, so a request routed through the
    /// proxy proves the headers Bilibili's CDN requires are really injected
    /// and that Range passthrough (seeking) survives the hop.
    static func proxyChecks() async throws {
        await StreamProxyServer.shared.start()
        guard let proxyBase = StreamProxyServer.shared.baseURL else {
            preconditionFailure("proxy did not start")
        }
        guard let origin = await EchoOriginServer.start() else {
            preconditionFailure("echo origin did not start")
        }
        let target = URL(string: "http://127.0.0.1:\(origin.port)/audio.m4s")!
        let via = StreamProxyServer.shared.proxyURL(for: target)
        precondition(via?.host == "127.0.0.1", "proxy URL should stay loopback")
        precondition(via?.query?.hasPrefix("target=http") == true, "proxy URL should wrap the target")

        var request = URLRequest(url: via!)
        request.setValue("bytes=1024-", forHTTPHeaderField: "Range")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { preconditionFailure("non-HTTP proxy response") }
        precondition(http.statusCode == 200, "expected 200, got \(http.statusCode)")
        precondition(String(decoding: data, as: UTF8.self) == "HELLO-DASH-SEGMENT", "body mismatch")
        precondition(http.value(forHTTPHeaderField: "X-Echo-Referer") == "https://www.bilibili.com/", "Referer not injected")
        precondition(http.value(forHTTPHeaderField: "X-Echo-User-Agent")?.hasPrefix("Mozilla/5.0 (iPhone") == true, "browser User-Agent not injected")
        precondition(http.value(forHTTPHeaderField: "X-Echo-Range") == "bytes=1024-", "Range not forwarded")
        precondition(http.value(forHTTPHeaderField: "Accept-Ranges") == "bytes")

        var head = URLRequest(url: via!)
        head.httpMethod = "HEAD"
        let (empty, metadata) = try await URLSession.shared.data(for: head)
        precondition(empty.isEmpty)
        precondition((metadata as? HTTPURLResponse)?.value(forHTTPHeaderField: "X-Echo-Method") == "HEAD")

        // Requests without a usable CDN target are refused, not proxied blindly.
        let (_, junkResponse) = try await URLSession.shared.data(from: URL(string: "\(proxyBase.absoluteString)/stream")!)
        precondition((junkResponse as? HTTPURLResponse)?.statusCode == 400, "expected 400 for targetless request")
    }

    static func biliDirectChecks() {
        // MD5 (RFC 1321 vectors + a CJK string, all precomputed).
        precondition(WbiSign.md5Hex("") == "d41d8cd98f00b204e9800998ecf8427e", "md5 empty string vector")
        precondition(WbiSign.md5Hex("abc") == "900150983cd24fb0d6963f7d28e17f72", "md5 abc vector")
        precondition(
            WbiSign.md5Hex("The quick brown fox jumps over the lazy dog")
                == "9e107d9d372bb6826bd81d3542a419d6",
            "md5 fox vector"
        )
        precondition(WbiSign.md5Hex("晴天") == "cbbe546304037478ce0c36437d036711", "md5 CJK vector")

        // mixinKey permutes raw[46], raw[47], raw[18], … and truncates to 32.
        let imgKey = "0123456789abcdef0123456789abcdef"
        let subKey = String(repeating: "F", count: 32)
        let mixed = WbiSign.mixinKey(imgKey: imgKey, subKey: subKey)
        precondition(mixed.count == 32, "mixin key truncates to 32 characters")
        precondition(mixed.prefix(6) == "FF22F8", "mixin key follows the enc-tab order")

        // jsEncode matches JS encodeURIComponent: keep -_.~, encode spaces
        // and CJK, leave nothing else through.
        precondition(WbiSign.jsEncode("晴天") == "%E6%99%B4%E5%A4%A9", "jsEncode CJK")
        precondition(WbiSign.jsEncode("a b") == "a%20b", "jsEncode space")
        precondition(WbiSign.jsEncode("abc-def_.~") == "abc-def_.~", "jsEncode keeps the safe set")

        // Signed query: sorted keys, deterministic, rid matches the pinned
        // reference digest for the same input.
        let params = [
            "search_type": "video",
            "keyword": "周杰伦 晴天",
            "page": "1",
            "wts": "1760000000",
        ]
        let query = WbiSign.signedQuery(params, key: String(repeating: "a", count: 32))
        precondition(
            query
                == "keyword=%E5%91%A8%E6%9D%B0%E4%BC%A6%20%E6%99%B4%E5%A4%A9&page=1&search_type=video&wts=1760000000&w_rid=b6f1175d5106a5e09c8f4519ffd4a582",
            "signed query shape and rid are pinned"
        )
        precondition(WbiSign.signedQuery(params, key: String(repeating: "a", count: 32)) == query, "signing is deterministic")

        // Zone filter (latest posts) rides the same sorted-query contract:
        // tids sorts between search_type and wts, so the md5 input the
        // server rebuilds stays identical — a misordered key would fail
        // the signature silently as an "empty success".
        let zoneQuery = WbiSign.signedQuery([
            "search_type": "video",
            "keyword": "音乐",
            "page": "1",
            "order": "pubdate",
            "tids": "28",
            "wts": "1760000000",
        ], key: String(repeating: "a", count: 32))
        precondition(
            zoneQuery.hasPrefix(
                "keyword=%E9%9F%B3%E4%B9%90&order=pubdate&page=1&search_type=video&tids=28&wts=1760000000&w_rid="
            ),
            "tids participates in the sorted signed query before w_rid"
        )

        // Title cleanup, duration parsing, protocol-relative art.
        precondition(
            BiliSearch.stripEmTags("《<em class=\"keyword\">晴天</em>》- <em class=\"keyword\">周杰伦</em>") == "《晴天》- 周杰伦",
            "em highlight tags are stripped from titles"
        )
        precondition(BiliSearch.durationSeconds("4:30") == 270, "mm:ss parses to seconds")
        precondition(BiliSearch.durationSeconds("1:02:03") == 3723, "h:mm:ss parses to seconds")
        precondition(BiliSearch.durationSeconds("x:30") == nil, "garbage duration is rejected")
        precondition(
            BiliSearch.httpsPic("//i0.hdslb.com/bfs/archive/x.jpg")?.absoluteString
                == "https://i0.hdslb.com/bfs/archive/x.jpg",
            "protocol-relative art gains https:"
        )

        // Plain http on our CDN upgrades to https (ATS would otherwise
        // blank every cover on device); foreign http stays untouched and
        // non-URL text yields nil. Bare <em> tags (no keyword class) also
        // strip, matching the search-side variant of the same markup.
        precondition(
            BiliSearch.httpsPic("http://i0.hdslb.com/bfs/archive/x.jpg")?.absoluteString
                == "https://i0.hdslb.com/bfs/archive/x.jpg",
            "plain http on hdslb upgrades to https"
        )
        precondition(
            BiliSearch.httpsPic("http://example.com/pic.jpg")?.absoluteString
                == "http://example.com/pic.jpg",
            "foreign http stays untouched"
        )
        precondition(BiliSearch.httpsPic("not a url") == nil, "non-URL text yields nil")
        precondition(BiliSearch.stripEmTags("<em>裸标签</em>") == "裸标签", "bare em tags strip too")

        // Search decode against the real response shape: paid videos and
        // items without a parsable duration drop, the rest survive.
        let searchJSON = """
        {"code":0,"data":{"numResults":1000,"result":[
          {"type":"video","bvid":"BV1BZbSzZEGT","author":"VV音乐局",
           "title":"《<em class=\\"keyword\\">晴天</em>》- <em class=\\"keyword\\">周杰伦</em>",
           "duration":"4:30","pic":"//i0.hdslb.com/bfs/archive/abc.jpg","play":3655185,"is_pay":0},
          {"type":"video","bvid":"BV1payVideo","author":"x","title":"付费","duration":"3:00",
           "pic":"//i0.hdslb.com/p.jpg","play":10,"is_pay":1},
          {"type":"video","bvid":"BV1noDuration","author":"y","title":"无时长","duration":"-",
           "pic":"//i0.hdslb.com/n.jpg","play":5,"is_pay":0}
        ]}}
        """
        let items = BiliSearch.decode(Data(searchJSON.utf8))
        precondition(items?.count == 1, "paid and unparsable entries drop at decode time")
        guard let first = items?.first else { preconditionFailure("one item survives decode") }
        precondition(first.bvid == "BV1BZbSzZEGT", "bvid survives decode")
        precondition(first.title == "《晴天》- 周杰伦", "titles arrive clean")
        precondition(first.durationSeconds == 270, "duration arrives as seconds")
        precondition(first.pic?.host == "i0.hdslb.com", "art arrives as an https URL")
        precondition(first.play == 3655185, "play count survives decode")

        // Field-type drift across Bilibili's result types: CI's real
        // response (run 47306882068) made decode fail wholesale on a
        // shape the local keyword never produced — a non-video item with
        // a string play and an integer duration. Every drifted field now
        // decodes tolerantly instead of sinking the whole array.
        let driftedJSON = """
        {"code":0,"data":{"result":[
          {"type":"video","bvid":"BV1driftOK","author":"z","title":"漂移项",
           "duration":419,"pic":"//i0.hdslb.com/d.jpg","play":"64157644","is_pay":"0"},
          {"type":"ketang","bvid":"","author":"z","title":"课堂项",
           "duration":"","pic":"//i0.hdslb.com/k.jpg","play":2228}
        ]}}
        """
        let drifted = BiliSearch.decode(Data(driftedJSON.utf8))
        precondition(drifted?.count == 1, "drifted types decode instead of failing wholesale")
        guard let driftedFirst = drifted?.first else { preconditionFailure("one drifted item survives") }
        precondition(driftedFirst.bvid == "BV1driftOK", "the video item keeps its bvid")
        precondition(driftedFirst.play == 64157644, "string play coerces to int")
        precondition(driftedFirst.durationSeconds == 419, "integer duration becomes seconds")

        // feat 156 best-match top card. Weights: full equality 100,
        // title contains the query 60, +15 per query term in the title,
        // author full match 12 / +4 per term. Rule sums are enumerated
        // per pin — a containing title always also earns its term hits,
        // so a "rules are exclusive" expectation would pin wrong.
        func bmItem(_ bvid: String, _ title: String, _ author: String, play: Int) -> BiliSearchItem {
            BiliSearchItem(bvid: bvid, title: title, author: author, durationSeconds: 240, pic: nil, play: play)
        }
        precondition(BiliSearch.BestMatchPlan.topCard(items: [], query: "晴天") == nil,
                     "an empty result list has no top card")
        precondition(BiliSearch.BestMatchPlan.topCard(
            items: [bmItem("BV1a", "晴天", "人", play: 5)], query: "   ") == nil,
            "a blank query never promotes a card")
        precondition(BiliSearch.BestMatchPlan.topCard(
            items: [bmItem("BV1b", "随便一个视频", "阿婆主", play: 999)], query: "雨天") == nil,
            "zero hits in title and author stay unranked")
        let equalityCase = bmItem("BV1eq", "qing tian", "nobody", play: 1)
        precondition(
            BiliSearch.BestMatchPlan.score(item: equalityCase, query: "Qing Tian") == 130,
            "equality earns 100 plus both term hits (qing/tian) = 130")
        let containsCase = bmItem("BV1in", "晴天 MV 合集", "阿婆", play: 1)
        precondition(
            BiliSearch.BestMatchPlan.score(item: containsCase, query: "晴天 MV") == 90,
            "containing title earns 60 plus two term hits = 90")
        let authorFull = bmItem("BV1af", "游戏实况", "老番茄", play: 1)
        precondition(
            BiliSearch.BestMatchPlan.score(item: authorFull, query: "老番茄") == 12,
            "an author-only full match earns 12")
        let authorTerms = bmItem("BV1at", "游戏实况", "老番茄hi", play: 1)
        precondition(
            BiliSearch.BestMatchPlan.score(item: authorTerms, query: "老番茄 hi") == 8,
            "per-term author hits two land = 8; terms split on whitespace so 老番茄 stays one word")
        let titleWord = bmItem("BV1tw", "街角雨天", "路人", play: 1)
        let authorOnly = bmItem("BV1ao", "晴天", "雨天", play: 1000)
        precondition(
            BiliSearch.BestMatchPlan.topCard(items: [titleWord, authorOnly], query: "雨天 街")?.bvid == "BV1tw",
            "title term coverage (雨天+街 = 30) outranks a per-term author hit (4) regardless of play")
        let playLow = bmItem("BV1lo", "晴天", "人", play: 500)
        let playHigh = bmItem("BV1hi", "晴天", "人", play: 900)
        precondition(
            BiliSearch.BestMatchPlan.topCard(items: [playLow, playHigh], query: "晴天")?.bvid == "BV1hi",
            "tied scores break by the larger play count")
        precondition(BiliSearch.BestMatchPlan.topCard(
            items: [bmItem("BV1c", "a", "晴", play: 5)], query: "a 晴") == nil,
            "single-character terms are culled, so nothing ranks")
        let punctuated = bmItem("BV1p", "晴天精选", "人", play: 1)
        precondition(
            BiliSearch.BestMatchPlan.score(item: punctuated, query: "《晴天》") == 15,
            "punctuation-wrapped query splits to one term hit = 15")

        // feat 335 shazam-history row play: playPick reuses the top-card
        // ranking but falls back to the first row when nothing scores —
        // the match word is an identification product, so the search
        // order is already the relevance order. Empty stays nil.
        precondition(BiliSearch.BestMatchPlan.playPick(
            items: [bmItem("BV1lo", "晴天", "人", play: 500), bmItem("BV1hi", "晴天", "人", play: 900)], query: "晴天")?.bvid == "BV1hi",
            "a scored hit routes through the same top card as search")
        precondition(BiliSearch.BestMatchPlan.playPick(
            items: [bmItem("BV1first", "随便一个视频", "阿婆主", play: 999), bmItem("BV1second", "别的视频", "路人", play: 1)], query: "雨天")?.bvid == "BV1first",
            "all-zero scores fall back to the first row (trust B站 search order)")
        precondition(BiliSearch.BestMatchPlan.playPick(items: [], query: "晴天") == nil,
                     "an empty result list still has nothing to play")

        // gaia risk-control challenge: code:0 with only v_voucher in data
        // (the exact shape the app's URLSession got on CI). This is the
        // trigger for the unsigned-endpoint fallback in BiliDirectClient.
        let challengeJSON = """
        {"code":0,"message":"OK","ttl":1,"data":{"v_voucher":"voucher_f6130c64-5f29-4a11-b0ed-2b2d3ef54f26"}}
        """
        precondition(BiliSearch.isChallenge(Data(challengeJSON.utf8)), "v_voucher payload is a challenge")
        precondition(!BiliSearch.isChallenge(Data(searchJSON.utf8)), "a result payload is not a challenge")
        precondition(!BiliSearch.isChallenge(Data("{\"code\":-412,\"message\":\"\"}".utf8)), "a code-only rejection is not a challenge")

        // The unsigned fallback shares the encodedQuery builder; pin its
        // ordering so the fallback request keeps the same byte shape.
        precondition(
            WbiSign.encodedQuery([
                "search_type": "video",
                "keyword": "周杰伦 晴天",
                "page": "1",
            ]) == "keyword=%E5%91%A8%E6%9D%B0%E4%BC%A6%20%E6%99%B4%E5%A4%A9&page=1&search_type=video",
            "unsigned query shares the signed ordering without w_rid"
        )

        // User search decode (search_type=bili_user): rows keep mid/uname,
        // drop rows without either, and tolerate the number/string drift
        // the video rows already exhibit.
        let usersJSON = """
        {"code":0,"data":{"numResults":2,"result":[
          {"type":"bili_user","mid":546195,"uname":"老番茄","usign":"游戏区一哥",
           "fans":10523456,"videos":2333,"upic":"//i0.hdslb.com/bfs/face/a.jpg","level":6},
          {"type":"bili_user","mid":"987654","uname":"<em class=\\"keyword\\">周杰伦</em>","usign":"",
           "fans":"12345","videos":87,"upic":"//i0.hdslb.com/bfs/face/b.jpg","level":5},
          {"type":"bili_user","mid":111,"uname":"无粉丝数"},
          {"type":"bili_user","uname":"无ID用户","fans":9,"videos":9},
          {"type":"bili_user","mid":222,"uname":"","fans":1}
        ]}}
        """
        let users = BiliSearch.decodeUsers(Data(usersJSON.utf8))
        precondition(users?.count == 3, "rows without mid or non-empty uname drop; fans-less rows survive")
        guard let user0 = users?.first else { preconditionFailure("one user survives decode") }
        precondition(user0.mid == 546195 && user0.name == "老番茄", "numeric mid and clean name decode")
        precondition(user0.fans == 10523456, "numeric fans survive decode")
        guard let user1 = users?[1] else { preconditionFailure("the second user survives") }
        precondition(user1.mid == 987654 && user1.fans == 12345, "string mid and fans coerce")
        precondition(user1.name == "周杰伦", "highlight tags strip from user names")
        guard let user2 = users?.last else { preconditionFailure("the fans-less user survives") }
        precondition(user2.mid == 111 && user2.fans == 0, "missing fans zero the field, not the row")

        // A gaia challenge body has data but no result — user decode must
        // return nil (not an empty array) so the fallback leg still runs.
        precondition(BiliSearch.decodeUsers(Data(challengeJSON.utf8)) == nil,
                     "challenge bodies decode nil for users")

        // Space uploads decode: vlist rows reuse the search item model so
        // the queue path is identical; length-less rows drop like the
        // search rows do.
        let spaceJSON = """
        {"code":0,"data":{"list":{"vlist":[
          {"bvid":"BV1spaceOK","title":"投稿一","author":"老番茄","length":"4:30",
           "pic":"//i0.hdslb.com/bfs/archive/s1.jpg","play":"556677"},
          {"bvid":"BV1spaceInt","title":"投稿二","author":"老番茄","length":419,
           "pic":"//i0.hdslb.com/bfs/archive/s2.jpg","play":12},
          {"bvid":"BV1spaceNoLen","title":"无时长","author":"老番茄","length":"",
           "pic":"//i0.hdslb.com/bfs/archive/s3.jpg","play":3}
        ]},"page":{"count":3}}}
        """
        let spaceItems = BiliSpace.decodeVideos(Data(spaceJSON.utf8))
        precondition(spaceItems?.count == 2, "numeric length coerces to seconds; only the empty length drops")
        guard let spaceFirst = spaceItems?.first else { preconditionFailure("one space item survives") }
        precondition(spaceFirst.bvid == "BV1spaceOK", "space bvid survives decode")
        precondition(spaceFirst.durationSeconds == 270, "space length parses to seconds")
        precondition(spaceFirst.play == 556677, "string play coerces in space rows")
        guard let spaceSecond = spaceItems?.last else { preconditionFailure("the numeric-length row survives") }
        precondition(spaceSecond.bvid == "BV1spaceInt" && spaceSecond.durationSeconds == 419,
                     "numeric length is already seconds")

        // finger/spi buvid pair: both halves must exist or the space leg
        // trips the -352 risk control that a fabricated buvid triggers.
        let buvidJSON = """
        {"code":0,"data":{"b_3":"A1B2C3D4-E5F6-7890-ABCD-EF1234567890infoc","b_4":"xyz.98765"}}
        """
        precondition(BiliDirectClient.decodeFingerBuvid(Data(buvidJSON.utf8))
            == "buvid3=A1B2C3D4-E5F6-7890-ABCD-EF1234567890infoc; buvid4=xyz.98765",
            "the buvid pair becomes the cookie header")
        precondition(BiliDirectClient.decodeFingerBuvid(
            Data("{\"code\":0,\"data\":{\"b_3\":\"only-half\"}}".utf8)) == nil,
            "a half pair is rejected")

        // Suggest decode (s.search.bilibili.com/main/suggest): term rows
        // feed the typing suggestions. One poisoned row must only drop
        // itself — the numeric-drift row is the exact shape that a hard
        // type assertion would turn into a whole-array decode failure.
        let suggestJSON = """
        {"code":0,"result":{"tag":[
          {"term":"周深","value":"周深","ref":0,"name":"<em class=\\"suggest_high_light\\">周深</em>","spid":5},
          {"term":"周深歌曲合集","value":"周深歌曲合集","ref":0,"name":"x","spid":5},
          {"term":"  周深  ","value":"  周深  ","ref":0,"name":"x","spid":5},
          {"term":123,"value":"123","ref":0,"name":"x","spid":5},
          {"value":"没有term","ref":0,"name":"x","spid":5},
          {"term":"","value":"","ref":0,"name":"x","spid":5},
          {"term":"周深","value":"周深","ref":0,"name":"x","spid":5},
          {"term":null,"value":null,"ref":0,"name":"x","spid":5}
        ]}}
        """
        let suggestions = BiliSuggest.decode(Data(suggestJSON.utf8))
        precondition(suggestions == ["周深", "周深歌曲合集", "123"],
                     "trimmed non-empty terms survive; missing/empty/duplicate/null rows drop; numeric term coerces")
        precondition(BiliSuggest.decode(Data("{\"code\":3,\"result\":{\"tag\":[]}}".utf8)) == [],
                     "the no-suggestion code 3 body decodes empty")
        precondition(BiliSuggest.decode(Data("{\"code\":0}".utf8)) == [], "a result-less body decodes empty")
        precondition(BiliSuggest.decode(Data("not-json".utf8)) == [], "garbage bytes decode empty")

        let capJSON = "{\"code\":0,\"result\":{\"tag\":[" +
            (0..<12).map { "{\"term\":\"t\($0)\"}" }.joined(separator: ",") + "]}}"
        let capped = BiliSuggest.decode(Data(capJSON.utf8))
        precondition(capped.count == BiliSuggest.cap && capped.last == "t7",
                     "decode caps the list at \(BiliSuggest.cap) suggestions")

        precondition(
            BiliSuggest.requestURL(term: "周 深")?.query == "main_ver=v1&term=%E5%91%A8%20%E6%B7%B1",
            "the term percent-encodes CJK and spaces into the query"
        )

        // Sort chips (YouTube Music's filter row): rawValue doubles as the
        // search/type `order` API value, so both layers share one truth.
        // Pin the three documented values — a typo here silently re-sorts
        // nothing while the chip claims it did.
        precondition(MusicSearchSort.allCases.count == 3, "three sort chips")
        precondition(MusicSearchSort.comprehensive.rawValue == "" && MusicSearchSort.byPlay.rawValue == "click"
                     && MusicSearchSort.byDate.rawValue == "pubdate",
                     "rawValues match the search/type order param spellings")
        precondition([MusicSearchSort.comprehensive.label, MusicSearchSort.byPlay.label, MusicSearchSort.byDate.label]
                     .allSatisfy { !$0.isEmpty } && Set([MusicSearchSort.comprehensive.label,
                                                        MusicSearchSort.byPlay.label,
                                                        MusicSearchSort.byDate.label]).count == 3,
                     "chip labels are non-empty and distinct")

        // Duration filter (YouTube Music's duration chip): rawValue IS the
        // search/type `duration` API value with 0 = omit the param (same
        // default-omission idiom as the empty order string). Pin all five
        // documented values — a typo here silently filters nothing while
        // the chip claims it did.
        precondition(MusicSearchDuration.allCases.count == 5, "five duration chips")
        precondition(MusicSearchDuration.all.rawValue == 0 && MusicSearchDuration.under10.rawValue == 1
                     && MusicSearchDuration.mid10to30.rawValue == 2
                     && MusicSearchDuration.long30to60.rawValue == 3
                     && MusicSearchDuration.over60.rawValue == 4,
                     "rawValues match the search/type duration param spellings")
        precondition([MusicSearchDuration.all.label, MusicSearchDuration.under10.label,
                      MusicSearchDuration.mid10to30.label, MusicSearchDuration.long30to60.label,
                      MusicSearchDuration.over60.label].allSatisfy { !$0.isEmpty }
                     && Set([MusicSearchDuration.all.label, MusicSearchDuration.under10.label,
                             MusicSearchDuration.mid10to30.label, MusicSearchDuration.long30to60.label,
                             MusicSearchDuration.over60.label]).count == 5,
                     "duration chip labels are non-empty and distinct")

        // Region ranking (feat 135, YouTube Music's third chart chip): a
        // flat row shape — author/play/duration/pic all top-level, no cid
        // (enqueue rides the firstCID fallback like latest uploads).
        // duration is the "m:ss" string with minutes past 60 ("61:18"
        // probed), so the segment parser must not choke on it. Rows with
        // an empty bvid or an unparsable/zero duration drop.
        let regionJSON = """
        {"code":0,"ttl":1,"data":[
        {"bvid":"BV1ZVdJYcEjF","title":"春天","author":"在虚无中永存","play":990683,
         "duration":"1:33","pic":"http://i0.hdslb.com/bfs/archive/a.jpg"},
        {"bvid":"BV12fdnYJEqo","title":"循环歌单","author":"轩将音乐","play":201425,
         "duration":"61:18","pic":"//i0.hdslb.com/bfs/archive/b.jpg"},
        {"bvid":"","title":"no bvid","author":"x","play":1,"duration":"1:00","pic":""},
        {"bvid":"BV1badDuration","title":"bad","author":"x","play":2,"duration":"x:y","pic":""},
        null,
        {"bvid":"BV1zero","title":"zero","author":"x","play":3,"duration":"0:00","pic":""}
        ]}
        """
        let regionRows = BiliRegionRank.decodeRows(Data(regionJSON.utf8))
        precondition(regionRows?.count == 2, "empty-bvid, unparsable-duration, null and zero-duration rows drop")
        precondition(regionRows?.map(\.durationSeconds) == [93, 3678],
                     "m:ss parses flat; 61:18 is minutes-past-sixty not hours")
        precondition(regionRows?.first?.bvid == "BV1ZVdJYcEjF" && regionRows?.first?.author == "在虚无中永存"
                     && regionRows?.first?.play == 990683, "flat author/play fields land in the item")
        precondition(regionRows?.last?.pic?.absoluteString == "https://i0.hdslb.com/bfs/archive/b.jpg",
                     "protocol-relative pic gains https")
        precondition(BiliRegionRank.decodeRows(Data("{\"code\":0,\"data\":[]}".utf8)) == [],
                     "an empty data array decodes empty (the degradation signal)")
        precondition(BiliRegionRank.decodeRows(Data("{\"code\":0}".utf8)) == nil
                     && BiliRegionRank.decodeRows(Data("not-json".utf8)) == nil,
                     "missing data or garbage bytes decode nil")
        precondition(BiliRegionRank.requestURL()?.query == "rid=28&day=1",
                     "the URL pins rid=28 (music zone) and day=1 (probed richest day)")

        // Pagelist decode: search items carry no cid, so this is the
        // single source of it before enqueue.
        let pageJSON = """
        {"code":0,"message":"0","data":[{"cid":279787336,"page":1,"part":"晴天","duration":269},
        null,{"cid":"279787337","page":"2","part":"现场版","duration":"212"},{"cid":279787336}]}
        """
        let pageList = BiliDirectClient.decodePageList(Data(pageJSON.utf8))
        precondition(pageList?.map(\.cid) == [279787336, 279787337], "pagelist keeps valid parts in order")
        precondition(pageList?.last?.page == 2 && pageList?.last?.title == "现场版", "pagelist retains the part metadata")
        precondition(BiliDirectClient.decodePageList(Data("{}".utf8)) == nil, "a missing pagelist yields nothing")

        // View decode: the detail card's owner and stats. Numeric and
        // string stat shapes both decode; ownerless or rejected bodies
        // decode nil so the card hides instead of lying.
        let viewJSON = """
        {"code":0,"data":{"bvid":"BV1d6Et6WE8E","title":"晴天","pic":"//i0.hdslb.com/bfs/archive/cover.jpg","owner":{"name":"周杰伦"},"stat":{"view":123456,"like":4321,"reply":999}}}
        """
        let detail = BiliVideoDetail.decode(Data(viewJSON.utf8))
        precondition(detail?.ownerName == "周杰伦", "view decode yields the owner name")
        precondition(detail?.view == 123456 && detail?.like == 4321 && detail?.reply == 999, "numeric stats decode")
        precondition(detail?.pic?.absoluteString == "https://i0.hdslb.com/bfs/archive/cover.jpg", "pic gains the https scheme")

        let stringStatsJSON = """
        {"code":0,"data":{"title":"晴天","owner":{"name":"UP"},"stat":{"view":"1","like":"2","reply":"3"}}}
        """
        let stringStats = BiliVideoDetail.decode(Data(stringStatsJSON.utf8))
        precondition(stringStats?.view == 1 && stringStats?.like == 2 && stringStats?.reply == 3, "string-shaped stats decode")

        precondition(BiliVideoDetail.decode(Data("{\"code\":-412,\"message\":\"0\"}".utf8)) == nil, "a rejection body decodes nil")
        precondition(BiliVideoDetail.decode(Data("{\"code\":0}".utf8)) == nil, "an ownerless body decodes nil")

        // 合集（view 的 ugc_season）decode：sections[].episodes[] 收拢成
        // BiliSearchItem 形状 + bvid→cid 映射。真实形状实证（BV147kWzTEkh
        // 自制地图系列）：每集顶层带 bvid/cid/title，封面/时长/UP主/播放
        // 数藏在 arc 里。漂移行（cid/时长/播放数字符串形状）宽容化；缺
        // 必需键或时长的行丢弃；形状异常的 ugc_season 只丢合集入口，
        // 详情卡照常解出来（合成解码会让坏合集陪葬整卡）。
        let seasonJSON = """
        {"code":0,"data":{"bvid":"BV147kWzTEkh","title":"地图三","pic":"//i0.hdslb.com/bfs/archive/c.jpg","owner":{"name":"谜之声"},"stat":{"view":88,"like":7,"reply":6},
        "ugc_season":{"season_id":308921,"title":"自制地图系列","total":3,
        "sections":[{"section_id":1,"episodes":[
        {"bvid":"BV1HS4y1r7Pn","cid":510795622,"title":"第一集","arc":{"pic":"//i0.hdslb.com/bfs/archive/a.jpg","duration":195,"owner":{"name":"作者甲"},"stat":{"view":12000}}},
        {"bvid":"BV2b","cid":"510795623","title":"<em>第二</em>集","arc":{"pic":"//i0.hdslb.com/bfs/archive/b.jpg","duration":"321","owner":{"name":"作者乙"},"stat":{"view":"300"}}}]},
        {"section_id":2,"episodes":[
        {"bvid":"BV3c","cid":510795624,"title":"无时长集","arc":{"pic":"//i0.hdslb.com/bfs/archive/x.jpg"}}]}]}}}
        """
        let seasonDetail = BiliVideoDetail.decode(Data(seasonJSON.utf8))
        precondition(seasonDetail?.ownerName == "谜之声", "a season-bearing body still decodes the card")
        let season = seasonDetail?.season
        precondition(season?.title == "自制地图系列" && season?.id == 308921, "season identity decodes")
        precondition(season?.items.count == 2, "two playable rows survive; the no-duration row drops")
        let seasonItems = season?.items.map(\.item) ?? []
        precondition(seasonItems[0].bvid == "BV1HS4y1r7Pn" && seasonItems[0].durationSeconds == 195
                     && seasonItems[0].author == "作者甲" && seasonItems[0].play == 12000,
                     "the plain-shaped row decodes whole")
        precondition(seasonItems[1].title == "第二集" && seasonItems[1].durationSeconds == 321
                     && seasonItems[1].play == 300,
                     "string-drifted cid/duration/view decode and em tags strip")
        precondition(season?.items.map(\.cid) == [510795622, 510795623],
                     "each surviving episode keeps its own cid")

        // 合集形状异常与详情卡解耦：坏 ugc_season 只丢入口。
        let brokenSeasonJSON = """
        {"code":0,"data":{"title":"卡片还在","owner":{"name":"UP"},"stat":{"view":1,"like":2,"reply":3},
        "ugc_season":{"season_id":"not-a-number","sections":"flat"}}}
        """
        let broken = BiliVideoDetail.decode(Data(brokenSeasonJSON.utf8))
        precondition(broken?.ownerName == "UP" && broken?.season == nil, "a drifted season drops the entry, not the card")
        precondition(BiliSeason.decode(Data(brokenSeasonJSON.utf8)) == nil, "no playable rows — season decode is nil")

        // 独立入口：season decode 直接吃 view 全响应，与详情卡共用 fixture。
        precondition(BiliSeason.decode(Data(seasonJSON.utf8))?.items.last?.cid == 510795623,
                     "the static season entry shares the fixture")

        // feat 137 合集分节：sections[].title 随行走通，本节落行成功
        // 才成节；丢光行的节整节丢弃（同款 fixture 第二节只有无时长
        // 集），flat items 不受分节影响。分节名缺失归空串不炸。
        let seasonSections = season?.sections ?? []
        precondition(seasonSections.count == 1, "a section whose rows all drop is not a section")
        precondition(seasonSections[0].title == "", "an absent section title lands empty, not a crash")
        precondition(seasonSections[0].indices == 0..<2 && seasonItems[0].bvid == "BV1HS4y1r7Pn",
                     "a surviving section mirrors the flat row order")

        // 分节标题 decode + 跨节重复集：第二节把 BVe1 重播一遍，flat
        // 同一个 BV 在两节中有不同的 cid，必须分别保留。
        let twoSeasonJSON = """
        {"code":0,"data":{"ugc_season":{"season_id":7,"title":"双节","sections":[
        {"title":"正片","episodes":[{"bvid":"BVe1","cid":11,"title":"e1","arc":{"duration":100}},{"bvid":"BVe2","cid":12,"title":"e2","arc":{"duration":101}}]},
        {"title":"花絮","episodes":[{"bvid":"BVe1","cid":19,"title":"e1-花絮","arc":{"duration":102}},{"bvid":"BVe3","cid":"13","title":"e3","arc":{"duration":"103"}}]}]}}}
        """
        let twoSeason = BiliSeason.decode(Data(twoSeasonJSON.utf8))
        let twoSections = twoSeason?.sections ?? []
        precondition(twoSections.count == 2 && twoSections[0].title == "正片" && twoSections[1].title == "花絮",
                     "section titles decode in order")
        precondition(twoSections[0].indices == 0..<2 && twoSections[1].indices == 2..<4,
                     "section ranges refer to absolute playlist positions")
        let episodes = twoSeason?.items ?? []
        precondition(episodes.count == 4 && episodes[2].item.bvid == "BVe1" && episodes[3].item.durationSeconds == 103,
                     "repeated videos and string durations survive across sections")
        precondition(episodes.map(\.cid) == [11, 12, 19, 13],
                     "repeated video IDs must not collapse different parts into the first one")

        let synthesized = BiliSeason(id: 9, title: "合成", items: [])
        precondition(synthesized.sections.isEmpty && synthesized.id == 9,
                     "the initializer defaults sections empty")

        // feat 138 seasons_list 货架解码：真实形状全字段落位，数值
        // 双兼容沿 flexible 助手（season_id/total 字符串漂移照落）。
        let shelfJSON = """
        {"code":0,"data":{"total":2,"list":[
        {"season_id":901,"title":"季节一","cover":"http://i0.hdslb.com/a.jpg","total":12,"bvid":"BV1a"},
        {"season_id":"902","title":"季节二","cover":"http://i0.hdslb.com/b.jpg","total":"7","bvid":"BV1b"}]}}
        """
        let shelf = BiliSeasonSummary.decodeList(Data(shelfJSON.utf8))
        precondition(shelf.count == 2, "both shelf rows decode; int/string drift rides the flexible helpers")
        precondition(shelf[0].seasonId == 901 && shelf[0].title == "季节一" && shelf[0].cover == "http://i0.hdslb.com/a.jpg"
                     && shelf[0].total == 12 && shelf[0].bvid == "BV1a", "first shelf row fields land")
        precondition(shelf[1].seasonId == 902 && shelf[1].total == 7 && shelf[1].bvid == "BV1b",
                     "string-drifted season_id/total still land")

        // bvid 门卫 + 坏行垫步：空 bvid 的行丢弃（没有锚就点不开），
        // 非对象行 AnyElement 垫游标跳过而不是炸整个货架；list 缺失
        // /data 缺失归空货架（空货架是合法降级态，不挡投稿页）。
        let driftShelfJSON = """
        {"code":0,"data":{"list":[
        {"season_id":910,"title":"无锚行","total":3},
        42,
        {"season_id":911,"title":"锚行","total":5,"bvid":"BV1c"}]}}
        """
        let driftShelf = BiliSeasonSummary.decodeList(Data(driftShelfJSON.utf8))
        precondition(driftShelf.count == 1 && driftShelf[0].seasonId == 911 && driftShelf[0].bvid == "BV1c",
                     "the anchor-less row drops and the non-object row is stepped over")
        precondition(BiliSeasonSummary.decodeList(Data(#"{"code":0,"data":{"list":null}}"#.utf8)).isEmpty,
                     "a null list is an empty shelf, not a crash")
        precondition(BiliSeasonSummary.decodeList(Data(#"{"code":-404,"message":"not found"}"#.utf8)).isEmpty,
                     "a degraded payload is an empty shelf")

        // 显式 memberwise 构造器（137 同坑）：cover 缺省 nil，probe
        // 构造货架行全靠 extension 这份。
        let shelfRow = BiliSeasonSummary(seasonId: 920, title: "合成行", total: 4, bvid: "BV1d")
        precondition(shelfRow.cover == nil && shelfRow.seasonId == 920,
                     "the extension memberwise init defaults cover nil")

        // 分P（view 的 data.pages）decode：同一 bvid 下的页列表。真实
        // 形状实证（BV1fx411N7bU 周杰伦演唱会 200 P）：每页顶层带
        // cid/page/part/duration。漂移行（cid/duration 字符串形状）
        // 宽容化；缺 cid 或时长为零的页丢弃；坏 pages 只丢分P入口，
        // 详情卡照常解出（同合集解耦）。入口由 UI 判 count > 1。
        let pagesJSON = """
        {"code":0,"data":{"bvid":"BV1fx411N7bU","title":"<em>周</em>杰伦演唱会","pic":"//i0.hdslb.com/bfs/archive/p.jpg","owner":{"name":"现场之王"},"stat":{"view":99000,"like":800,"reply":7},
        "pages":[
        {"cid":111001,"page":1,"part":"开场","duration":302},
        {"cid":"111002","page":2,"part":"<em>安</em>可","duration":"198"},
        {"page":3,"part":"无cid页","duration":100},
        {"cid":111003,"page":4,"part":"零时长页","duration":0}]}}
        """
        let pagesDetail = BiliVideoDetail.decode(Data(pagesJSON.utf8))
        precondition(pagesDetail?.ownerName == "现场之王", "a pages-bearing body still decodes the card")
        let pages = pagesDetail?.pages ?? []
        precondition(pages.count == 2, "two playable pages survive; the no-cid and zero-duration pages drop")
        precondition(pages[0].page == 1 && pages[0].cid == 111001 && pages[0].title == "开场" && pages[0].seconds == 302,
                     "the plain-shaped page decodes whole")
        precondition(pages[1].cid == 111002 && pages[1].title == "安可" && pages[1].seconds == 198,
                     "string-drifted cid/duration decode and em tags strip")

        // 单 P 视频同样保留一行（入口判 count > 1）；pages 形状漂移归空。
        let singleJSON = """
        {"code":0,"data":{"title":"单P","owner":{"name":"UP"},"stat":{"view":1,"like":2,"reply":3},
        "pages":[{"cid":222001,"page":1,"part":"唯一一页","duration":120}]}}
        """
        let single = BiliVideoDetail.decode(Data(singleJSON.utf8))
        precondition(single?.pages.count == 1 && single?.pages[0].cid == 222001,
                     "a single-P archive keeps its one row for the >1 gate")
        let brokenPagesJSON = """
        {"code":0,"data":{"title":"卡片还在","owner":{"name":"UP"},"stat":{"view":1,"like":2,"reply":3},"pages":"flat"}}
        """
        precondition(BiliVideoDetail.decode(Data(brokenPagesJSON.utf8))?.pages == [],
                     "a drifted pages shape drops the entry, not the card")

        // archive/stat decode: the ladder's second leg — a bare stat triple
        // with no owner, numeric or string shaped, nil on rejection.
        let statJSON = """
        {"code":0,"data":{"aid":114514,"view":64197633,"like":4321,"reply":999}}
        """
        let bare = BiliVideoDetail.decodeArchiveStat(Data(statJSON.utf8))
        precondition(bare?.view == 64197633 && bare?.like == 4321 && bare?.reply == 999, "bare stat decode")
        let bareStringJSON = """
        {"code":0,"data":{"view":"7","like":"8","reply":"9"}}
        """
        let bareString = BiliVideoDetail.decodeArchiveStat(Data(bareStringJSON.utf8))
        precondition(bareString?.view == 7 && bareString?.like == 8 && bareString?.reply == 9, "string-shaped bare stats decode")
        precondition(BiliVideoDetail.decodeArchiveStat(Data("{\"code\":-412}".utf8)) == nil, "a stat rejection decodes nil")

        // Count formatting: B站 万/亿 scaling, raw below the tier.
        precondition(BiliVideoDetail.countText(9999) == "9999", "sub-万 counts stay raw")
        precondition(BiliVideoDetail.countText(12345) == "1.2万", "万 counts scale to one decimal")
        precondition(BiliVideoDetail.countText(20000) == "2万", "exact-tier counts drop the .0")
        precondition(BiliVideoDetail.countText(150_000_000) == "1.5亿", "亿 counts scale")

        // BV↔AV conversion: pure math, so the ground-truth pairs are the
        // probes' cross-validated ones (pagelist?aid= returned the same cid
        // as pagelist?bvid= for BV1d6Et6WE8E on 2026-12-05). Roundtrips must
        // close exactly, and malformed input yields nil instead of garbage.
        precondition(BiliIDConverter.aid(from: "BV1d6Et6WE8E") == 116_708_824_058_879, "seed bvid converts to its probe-verified aid")
        precondition(BiliIDConverter.aid(from: "BV1GJ411x7h7") == 80433022, "the rickroll converts to its known aid")
        precondition(BiliIDConverter.bvid(from: 116_708_824_058_879) == "BV1d6Et6WE8E", "the seed aid converts back")
        precondition(BiliIDConverter.bvid(from: 80433022) == "BV1GJ411x7h7", "the rickroll aid converts back")
        precondition(BiliIDConverter.aid(from: "BV1d6Et6WE8") == nil, "a short bvid yields nil")
        precondition(BiliIDConverter.aid(from: "AV1d6Et6WE8E") == nil, "a wrong prefix yields nil")

        // feat 151 offsite BV direct-open: the probe pulls a 12-char bvid out
        // of arbitrary pasted text — bare id, full/mobile URL with query,
        // CJK prose, trailing CJK punctuation all hit; glued tokens, lowercase
        // prefixes, non-ASCII bodies and 15-char runs all stay out.
        precondition(BiliVideoLinkProbe.detect("BV1GJ411x7h7") == "BV1GJ411x7h7", "a bare bvid is detected")
        precondition(BiliVideoLinkProbe.detect("https://www.bilibili.com/video/BV1GJ411x7h7?p=1") == "BV1GJ411x7h7", "a full URL yields its bvid")
        precondition(BiliVideoLinkProbe.detect("m.bilibili.com/video/BV1GJ411x7h7?share_source=copy") == "BV1GJ411x7h7", "the mobile URL yields its bvid")
        precondition(BiliVideoLinkProbe.detect("看这个 www.bilibili.com/video/BV1GJ411x7h7 好活") == "BV1GJ411x7h7", "a bvid embedded in CJK prose is found")
        precondition(BiliVideoLinkProbe.detect("BV1GJ411x7h7。") == "BV1GJ411x7h7", "trailing CJK punctuation is a valid boundary")
        precondition(BiliVideoLinkProbe.detect("BV1GJ411x7h6 BV1GJ411x7h7") == "BV1GJ411x7h6", "the first hit wins")
        precondition(BiliVideoLinkProbe.detect("BV1GJ411x7h7abc") == nil, "a longer run is not a 12-char bvid")
        precondition(BiliVideoLinkProbe.detect("xBV1GJ411x7h7") == nil, "a left-glued token is not a bvid")
        precondition(BiliVideoLinkProbe.detect("bv1GJ411x7h7") == nil, "a lowercase prefix is not detected")
        precondition(BiliVideoLinkProbe.detect("BV1中文中文中文") == nil, "non-ASCII body chars are not a bvid")
        precondition(BiliVideoLinkProbe.detect("") == nil, "empty text yields nil")
        precondition(BiliVideoLinkProbe.detect("BV1GJ411") == nil, "a short body yields nil")

        // feat 152 opaque short-code probe: a b23.tv/<code> link redirects
        // server-side to the real video page — 6 positives (bare/URL/CJK
        // prose/case-insensitive host/4-char floor/first-valid-wins past a
        // too-short candidate) and 8 negatives (left-glued alnum, left-glued
        // dot subdomain, too-short, too-long run, full-length BV1 token
        // owned by the 151 probe, CJK-punct short body, empty body, plain
        // search text).
        precondition(BiliShortCodeProbe.detect("b23.tv/fZcXWbF") == "fZcXWbF", "a bare short link is detected")
        precondition(BiliShortCodeProbe.detect("https://b23.tv/ab12CD") == "ab12CD", "a full short URL yields its code")
        precondition(BiliShortCodeProbe.detect("看这个 https://b23.tv/xY7k2q 很好") == "xY7k2q", "a code embedded in CJK prose is found")
        precondition(BiliShortCodeProbe.detect("HTTPS://B23.TV/code9") == "code9", "the host matches case-insensitively")
        precondition(BiliShortCodeProbe.detect("b23.tv/abcd") == "abcd", "the 4-char floor is inclusive")
        precondition(BiliShortCodeProbe.detect("x b23.tv/q1 b23.tv/ok99") == "ok99", "the first valid code wins past a too-short one")
        precondition(BiliShortCodeProbe.detect("xb23.tv/abc123") == nil, "a left-glued alnum token is not the host")
        precondition(BiliShortCodeProbe.detect("m.b23.tv/abc123") == nil, "a dot-glued subdomain is not the host")
        precondition(BiliShortCodeProbe.detect("b23.tv/ab") == nil, "a too-short body yields nil")
        precondition(BiliShortCodeProbe.detect("b23.tv/aBcDeFgHiJkLmNo") == nil, "a too-long run yields nil")
        precondition(BiliShortCodeProbe.detect("b23.tv/BV1d6Et6WE8E") == nil, "a full-length BV1 token belongs to the 151 probe")
        precondition(BiliShortCodeProbe.detect("b23.tv/x。") == nil, "a CJK-punct-truncated body yields nil")
        precondition(BiliShortCodeProbe.detect("b23.tv/") == nil, "an empty body yields nil")
        precondition(BiliShortCodeProbe.detect("晴天周杰伦") == nil, "plain search text yields nil")

        // Forgotten favorites: a liked track whose last play is older than
        // the threshold surfaces stale-first. Each rule gets its own
        // scenario — the like gate, the played gate, the threshold's two
        // sides, and the stale-first ordering — so one fixture never
        // satisfies several rules at once.
        let favNow = 1_800_000_000.0
        let day = 86_400.0
        precondition(
            ForgottenFavoritesPlan.forgottenBvids(liked: Set(["old1"]), lastPlayed: ["old1": favNow - 40 * day], now: favNow) == ["old1"],
            "a stale liked track enters")
        precondition(
            ForgottenFavoritesPlan.forgottenBvids(liked: Set<String>([]), lastPlayed: ["old1": favNow - 40 * day], now: favNow).isEmpty,
            "a played track that is not liked never enters")
        precondition(
            ForgottenFavoritesPlan.forgottenBvids(liked: Set(["fresh"]), lastPlayed: ["fresh": favNow - 5 * day], now: favNow).isEmpty,
            "a recently played like never enters")
        precondition(
            ForgottenFavoritesPlan.forgottenBvids(liked: Set(["ghost"]), lastPlayed: [:], now: favNow).isEmpty,
            "a like with no play history never enters")
        precondition(
            ForgottenFavoritesPlan.forgottenBvids(liked: Set(["edge"]), lastPlayed: ["edge": favNow - 30 * day], now: favNow) == ["edge"],
            "exactly at the threshold is inclusive")
        precondition(
            ForgottenFavoritesPlan.forgottenBvids(liked: Set(["edge"]), lastPlayed: ["edge": favNow - 30 * day + 1], now: favNow).isEmpty,
            "one second inside the threshold stays out")
        let favLiked = ["b", "a", "c", "d", "e"]
        let favTable = ["a": favNow - 35 * day, "b": favNow - 40 * day, "c": favNow - 5 * day,
                        "d": favNow - 30 * day, "e": favNow - 32 * day, "skip": favNow - 99 * day]
        precondition(
            ForgottenFavoritesPlan.forgottenBvids(liked: Set(favLiked), lastPlayed: favTable, now: favNow) == ["b", "a", "e", "d"],
            "stale-first ordering ignores the caller's order and stray rows")

        // Comments decode: reply/main's page shape — replies may be null on
        // an empty archive, cursor carries pagination, and the relative time
        // comes from an injected now so the assertion is deterministic.
        let now = 1_800_000_000
        let commentsJSON = """
        {"code":0,"data":{"replies":[{"rpid_str":"321","member":{"uname":"艾哥哥mix","avatar":"https://i1.hdslb.com/bfs/face/x.jpg"},"content":{"message":"补档6次了[打call]"},"like":3910,"rcount":56,"ctime":1799999345,"replies":[{"rpid_str":"777","member":{"uname":"楼中楼","avatar":"https://i1.hdslb.com/bfs/face/y.jpg"},"content":{"message":"内联预览"},"like":7,"ctime":1799999400}]}],"cursor":{"next":2,"is_end":false,"all_count":7079}}}
        """
        let page = BiliCommentPage.decode(Data(commentsJSON.utf8), now: now)
        precondition(page?.comments.count == 1, "one reply decodes")
        precondition(page?.comments[0].id == "321" && page?.comments[0].uname == "艾哥哥mix", "reply identity decodes")
        precondition(page?.comments[0].message == "补档6次了[打call]", "message decodes verbatim")
        precondition(page?.comments[0].like == 3910 && page?.comments[0].nestedCount == 56, "like and nested counts decode")
        precondition(page?.comments[0].timeText == "10分钟前", "relative time uses the injected now")
        precondition(page?.nextCursor == 2 && page?.isEnd == false && page?.allCount == 7079, "cursor decodes for paging")
        precondition(page?.comments[0].nested.count == 1, "the inline nested preview decodes")
        precondition(page?.comments[0].nested[0].id == "777" && page?.comments[0].nested[0].message == "内联预览", "the nested reply body decodes")
        precondition(page?.comments[0].nested[0].like == 7 && page?.comments[0].nested[0].timeText == "10分钟前", "nested like and relative time decode")
        let emptyJSON = """
        {"code":0,"data":{"replies":null,"cursor":{"next":0,"is_end":true,"all_count":0}}}
        """
        let empty = BiliCommentPage.decode(Data(emptyJSON.utf8), now: now)
        precondition(empty?.comments.isEmpty == true && empty?.isEnd == true, "a null replies list decodes as an empty page")
        precondition(BiliCommentPage.decode(Data("{\"code\":-412}".utf8)) == nil, "a rejection body decodes nil")
        // 楼中楼全量：reply/reply 的 page.count 与行解码同构。
        let threadJSON = """
        {"code":0,"data":{"page":{"num":1,"size":20,"count":4},"replies":[{"rpid_str":"888","member":{"uname":"回复者","avatar":"https://i1.hdslb.com/bfs/face/z.jpg"},"content":{"message":"全量第一条"},"like":3,"ctime":1799999460},{"rpid_str":"889","member":{"uname":"回复者2","avatar":"https://i1.hdslb.com/bfs/face/w.jpg"},"content":{"message":"第二条"},"like":0,"ctime":1799999520}]}}
        """
        let thread = BiliThreadPage.decode(Data(threadJSON.utf8), now: now)
        precondition(thread?.count == 4, "the thread page count decodes")
        precondition(thread?.comments.count == 2 && thread?.comments[0].id == "888", "thread rows decode in order")
        precondition(thread?.comments[1].message == "第二条", "the second thread row decodes")
        precondition(BiliThreadPage.decode(Data("{\"code\":12006}".utf8)) == nil, "a thread rejection body decodes nil")
    }

    /// feat 143 话题标签解码：view 响应的 data.tags[] 走 BiliPage 同款宽容
    /// 行——数字/字符串 id 双兼容、id=0 与空白名行剔除、键缺失/形状漂移
    /// 只丢 chips 不陪葬详情卡（降级腿构造点默认空数组）。
    static func tagChecks() {
        let owner = "\"owner\":{\"name\":\"示例UP主\",\"mid\":123}"
        let healthyJSON = """
        {"code":0,"data":{\(owner),"stat":{"view":100},"tags":[{"tag_id":177,"tag_name":"钢琴"},{"tag_id":"2848","tag_name":"音乐现场"}]}}
        """
        let healthy = BiliVideoDetail.decode(Data(healthyJSON.utf8))
        precondition(healthy?.tags.count == 2, "two healthy tag rows decode")
        precondition(healthy?.tags[0].tagId == 177 && healthy?.tags[0].tagName == "钢琴", "a numeric tag id with a CJK name decodes")
        precondition(healthy?.tags[1].tagId == 2848, "a string-shaped tag id decodes")
        let culledJSON = """
        {"code":0,"data":{\(owner),"stat":{"view":100},"tags":[{"tag_id":0,"tag_name":"零id"},{"tag_id":9},{"tag_name":"无名"},{"tag_id":10,"tag_name":"   "},{"tag_id":11,"tag_name":"  演奏  "},{"tag_id":"52","tag_name":" 无伴奏 "}]}}
        """
        let culled = BiliVideoDetail.decode(Data(culledJSON.utf8))
        precondition(culled?.tags.count == 2, "zero-id, nameless, id-less and blank-name rows are culled")
        precondition(culled?.tags[0].tagId == 11 && culled?.tags[0].tagName == "  演奏  ", "surviving rows keep decoded order and raw names (trim is only the cull gate)")
        precondition(culled?.tags[1].tagId == 52 && culled?.tags[1].tagName == " 无伴奏 ", "a string-shaped id survives the cull gate with its raw name")
        let degradedJSON = """
        {"code":0,"data":{\(owner),"stat":{"view":100}}}
        """
        let degraded = BiliVideoDetail.decode(Data(degradedJSON.utf8))
        precondition(degraded?.tags.isEmpty == true, "an absent tags key reads as no chips")
        let shiftedJSON = """
        {"code":0,"data":{\(owner),"stat":{"view":100},"tags":{"tag_id":1,"tag_name":"对象形状"}}}
        """
        let shifted = BiliVideoDetail.decode(Data(shiftedJSON.utf8))
        precondition(shifted?.tags.isEmpty == true && shifted?.ownerName == "示例UP主", "a shifted tags shape drops the chips without sinking the card")
    }

    static func relatedDecodeChecks() {
        // archive/related decode: one healthy row pins the full mapping
        // (owner→author, stat.view→play, cid carried by the row so enqueue
        // stays zero-request), and the probe-pinned cull rules drop every
        // dead shape the live endpoint interleaves between hits.
        let relatedJSON = """
        {"code":0,"data":[
        {"bvid":"BV1d6Et6WE8E","title":"晴天","cid":281732846,"duration":269,"pic":"//i0.hdslb.com/bfs/archive/rel.jpg","owner":{"name":"周杰伦"},"stat":{"view":123456}},
        {"bvid":"BV1dead00001","title":"视频已失效","cid":111111111,"duration":240,"pic":"//i0.hdslb.com/bfs/archive/dead.jpg","owner":{"name":"未知UP"},"stat":{"view":999}},
        {"bvid":"BV1zero0001","title":"零时长","cid":222222222,"duration":0,"pic":"//i0.hdslb.com/bfs/archive/z.jpg","owner":{"name":"某UP"},"stat":{"view":1}},
        {"bvid":"","title":"空bvid","cid":333333333,"duration":180,"pic":"//i0.hdslb.com/bfs/archive/e.jpg","owner":{"name":"某UP"},"stat":{"view":2}},
        {"bvid":"BV1nocid0001","title":"零cid","cid":0,"duration":180,"pic":"//i0.hdslb.com/bfs/archive/n.jpg","owner":{"name":"某UP"},"stat":{"view":3}}
        ]}
        """
        let rows = BiliRelated.decodeRows(Data(relatedJSON.utf8))
        precondition(rows?.count == 1, "exactly the healthy related row survives the cull")
        precondition(rows?[0].item.bvid == "BV1d6Et6WE8E" && rows?[0].item.title == "晴天", "the healthy row keeps bvid and title")
        precondition(rows?[0].item.author == "周杰伦" && rows?[0].item.play == 123456, "owner name and stat view map through")
        precondition(rows?[0].item.durationSeconds == 269, "duration maps to seconds")
        precondition(rows?[0].item.pic?.absoluteString == "https://i0.hdslb.com/bfs/archive/rel.jpg", "protocol-relative art is upgraded to https")
        precondition(rows?[0].cid == 281732846, "the row carries its cid for zero-request enqueue")

        // Data absent / null (risk-control empty-success shape) decode to nil
        // so the UI can tell degradation from a genuinely empty list only by
        // row count; a decode failure is nil, not a crash.
        precondition(BiliRelated.decodeRows(Data("{\"code\":-412}".utf8)) == nil, "a rejection body decodes nil")
        precondition(BiliRelated.decodeRows(Data("{\"code\":0,\"data\":null}".utf8)) == nil, "a null data decodes nil")
        precondition(BiliRelated.decodeRows(Data("not json".utf8)) == nil, "garbage bytes decode nil")
        let emptyRows = BiliRelated.decodeRows(Data("{\"code\":0,\"data\":[]}".utf8))
        precondition(emptyRows?.isEmpty == true, "an empty data array decodes to zero rows")
    }

    static func rankingDecodeChecks() {
        // ranking/v2 decode: rows sit one level deeper than related
        // (data.list vs data), field-for-field the same archive shape, so
        // the mapping reuses the (item, cid) pair and enqueue stays
        // zero-request. Cull rules keep only playable rows.
        let rankingJSON = """
        {"code":0,"data":{"list":[
        {"bvid":"BV1rank0001","title":"给我们的组合起个名！","cid":29167322421,"duration":15,"pic":"//i0.hdslb.com/bfs/archive/rank.jpg","owner":{"name":"田一名sir"},"stat":{"view":17908820}},
        {"bvid":"BV1zero0002","title":"零时长","cid":222222223,"duration":0,"pic":null,"owner":{"name":"某UP"},"stat":{"view":1}},
        {"bvid":"","title":"空bvid","cid":333333334,"duration":180,"pic":null,"owner":{"name":"某UP"},"stat":{"view":2}},
        {"bvid":"BV1nocid0002","title":"零cid","cid":0,"duration":180,"pic":null,"owner":{"name":"某UP"},"stat":{"view":3}}
        ]}}
        """
        let rows = BiliRanking.decodeRows(Data(rankingJSON.utf8))
        precondition(rows?.count == 1, "exactly the healthy ranking row survives the cull")
        precondition(rows?[0].item.bvid == "BV1rank0001" && rows?[0].item.title == "给我们的组合起个名！", "the healthy row keeps bvid and title")
        precondition(rows?[0].item.author == "田一名sir" && rows?[0].item.play == 17908820, "owner name and stat view map through")
        precondition(rows?[0].cid == 29167322421, "the row carries its cid for zero-request enqueue")

        // Same degradation contract as related: null/garbage decode nil,
        // a missing list is nil, an empty list is a real zero-row answer.
        precondition(BiliRanking.decodeRows(Data("{\"code\":-412}".utf8)) == nil, "a rejection body decodes nil")
        precondition(BiliRanking.decodeRows(Data("{\"code\":0,\"data\":null}".utf8)) == nil, "a null data decodes nil")
        precondition(BiliRanking.decodeRows(Data("{\"code\":0,\"data\":{\"list\":null}}".utf8)) == nil, "a null list decodes nil")
        precondition(BiliRanking.decodeRows(Data("not json".utf8)) == nil, "garbage bytes decode nil")
        let emptyRankRows = BiliRanking.decodeRows(Data("{\"code\":0,\"data\":{\"list\":[]}}".utf8))
        precondition(emptyRankRows?.isEmpty == true, "an empty list decodes to zero rows")
    }

    // MARK: - feat 59 响度归一化

    /// LoudnessMath 纯数学钉测: 基准值来自独立 Python 参考实现 (同一
    /// BS.1770-4 算法逐位镜像, Float 输入量化噪声 ~1e-5 LU 远小于容差)。
    /// 满幅 1kHz 正弦立体声绝对值、线性不变性 (10× 幅度恒 20 LU)、双门限
    /// 门控 (过渡块合法保留)、块计数、降级 nil、增益钳位与幅度换算。
    static func loudnessMathChecks() {
        let sampleRate = 48000.0
        func sineStream(_ seconds: Double, amp: Double) -> [Float] {
            let n = Int((seconds * sampleRate).rounded())
            return (0..<n).map { Float(amp * sin(2.0 * Double.pi * 1000.0 * Double($0) / sampleRate)) }
        }
        func measure(_ channels: [[Float]]) -> Double? {
            var acc = LoudnessBlockAccumulator(sampleRate: sampleRate)
            var filters = channels.map { _ in LoudnessKFilter(sampleRate: sampleRate) }
            let frameCount = channels[0].count
            for i in 0..<frameCount {
                var power = 0.0
                for c in 0..<channels.count {
                    let v = filters[c].apply(Double(channels[c][i]))
                    power += v * v
                }
                acc.feed(framePower: power)
            }
            return LoudnessMath.integratedLUFS(blockMeanSquares: acc.blockMeanSquares)
        }

        let full = measure([sineStream(3.0, amp: 1.0), sineStream(3.0, amp: 1.0)])!
        precondition(abs(full - 0.0067) < 0.05, "full-scale 1kHz stereo reference drifted: \(full)")
        let tenth = measure([sineStream(3.0, amp: 0.1), sineStream(3.0, amp: 0.1)])!
        precondition(abs((full - tenth) - 20.0) < 1e-4, "10x amplitude must shift exactly 20 LU: \(full - tenth)")

        // 相对门: 5s 满幅 + 5s 1/100 幅度同频连续流。安静块被门掉, 但跨
        // 界 3 个过渡块 (0.75/0.5/0.25 功率) 合法保留 —— 差值 -0.1323 是
        // 参考实现的逐位结果, 泄入安静块会拖到约 -3 LU。
        let loudFrames = Int(5.0 * sampleRate)
        var mix: [Float] = []
        mix.reserveCapacity(loudFrames * 2)
        for i in 0..<(loudFrames * 2) {
            let amp: Double = i < loudFrames ? 1.0 : 0.01
            mix.append(Float(amp * sin(2.0 * Double.pi * 1000.0 * Double(i) / sampleRate)))
        }
        let gated = measure([mix, mix])!
        let loudOnly = measure([sineStream(5.0, amp: 1.0), sineStream(5.0, amp: 1.0)])!
        precondition(abs(gated - (-0.1256)) < 0.05, "gated mix reference drifted: \(gated)")
        precondition(abs(loudOnly - 0.0067) < 0.05, "loud-only reference drifted: \(loudOnly)")
        precondition(abs((gated - loudOnly) + 0.1323) < 0.05, "relative gate transitional blocks drifted: \(gated - loudOnly)")

        // 降级: 流短于 400ms 无整窗 → nil; 纯静音无块过绝对门 → nil。
        precondition(measure([sineStream(0.35, amp: 1.0), sineStream(0.35, amp: 1.0)]) == nil,
                     "sub-window stream must read nil")
        precondition(measure([[Float]](repeating: [Float](repeating: 0.0, count: 96_000), count: 2)) == nil,
                     "digital silence must read nil")

        // 块计数: 1.0s 恰好 7 块 (含恰好落在末帧的整窗), 1.05s 残窗丢弃仍 7 块;
        // 常量功率帧的均方值 = powerSum/windowFrames。
        var acc = LoudnessBlockAccumulator(sampleRate: sampleRate)
        for _ in 0..<48_000 { acc.feed(framePower: 0.5) }
        precondition(acc.blockMeanSquares.count == 7, "1.0s must emit 7 blocks, got \(acc.blockMeanSquares.count)")
        precondition(abs(acc.blockMeanSquares[0] - 0.5) < 1e-12, "mean-square must be powerSum/windowFrames")
        var accTail = LoudnessBlockAccumulator(sampleRate: sampleRate)
        for _ in 0..<50_400 { accTail.feed(framePower: 0.5) }
        precondition(accTail.blockMeanSquares.count == 7, "trailing partial window must be dropped, got \(accTail.blockMeanSquares.count)")

        // 增益与幅度换算。
        precondition(abs(LoudnessMath.normalizationGain(measured: -20.0) - 6.0) < 1e-9,
                     "gain is target minus measured")
        precondition(LoudnessMath.normalizationGain(measured: nil) == 0, "unmeasured identity is 0dB")
        precondition(LoudnessMath.normalizationGain(measured: .nan) == 0, "non-finite measured identity is 0dB")
        precondition(abs(LoudnessMath.normalizationGain(measured: -40.0) - 12.0) < 1e-9, "high clamp at +12dB")
        precondition(abs(LoudnessMath.normalizationGain(measured: -2.0) + 12.0) < 1e-9, "low clamp at -12dB")
        precondition(abs(Double(LoudnessMath.linearAmp(from: 0)) - 1.0) < 1e-9, "0dB is identity")
        precondition(abs(Double(LoudnessMath.linearAmp(from: 6.0206)) - 2.0) < 1e-3, "+6dB doubles amplitude")
        precondition(abs(Double(LoudnessMath.linearAmp(from: -12.0)) - 0.2512) < 1e-3, "-12dB quarters amplitude")
    }

    /// LocalLoudnessStore: 键 `bvid-cid`、按 cid 隔离、非 finite 写入丢弃、
    /// linearAmp 三态 (测得换算/未测恒等/关闭恒等)。
    static func loudnessStoreChecks() {
        let suite = "coretest.loudness.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalLoudnessStore.key(bvid: "BV1", cid: 42) == "BV1-42",
                     "key must mirror the StreamCache file name layout")
        precondition(LocalLoudnessStore.lufs(bvid: "BV1d6Et6WE8E", cid: 1, defaults: defaults) == nil,
                     "unmeasured track reads nil")
        LocalLoudnessStore.save(bvid: "BV1d6Et6WE8E", cid: 1, -18.5, defaults: defaults)
        precondition(abs(LocalLoudnessStore.lufs(bvid: "BV1d6Et6WE8E", cid: 1, defaults: defaults)! + 18.5) < 1e-12,
                     "measured LUFS must roundtrip")
        precondition(LocalLoudnessStore.lufs(bvid: "BV1d6Et6WE8E", cid: 2, defaults: defaults) == nil,
                     "keys are per-cid")
        LocalLoudnessStore.save(bvid: "BV1d6Et6WE8E", cid: 1, .nan, defaults: defaults)
        precondition(LocalLoudnessStore.lufs(bvid: "BV1d6Et6WE8E", cid: 1, defaults: defaults)! == -18.5,
                     "non-finite save must be dropped")
        // -18.5 实测, 目标 -14 → +4.5dB → 10^(4.5/20) ≈ 1.6788。
        let amp = Double(LocalLoudnessStore.linearAmp(bvid: "BV1d6Et6WE8E", cid: 1, defaults: defaults))
        precondition(abs(amp - 1.6788) < 1e-3, "linearAmp must derive gain from stored measurement: \(amp)")
        precondition(LocalLoudnessStore.linearAmp(bvid: "BV1", cid: 9, defaults: defaults) == 1.0,
                     "unmeasured track stays identity")
        precondition(LocalLoudnessStore.linearAmp(bvid: "BV1d6Et6WE8E", cid: 1, enabled: false, defaults: defaults) == 1.0,
                     "disabled feature stays identity")

        // 切片C 删除联动: remove 缺键不动他人; remove 命中清条目;
        // removeAll 全清 (clearStreamCache 联动)。
        LocalLoudnessStore.remove(bvid: "BV1d6Et6WE8E", cid: 2, defaults: defaults)
        precondition(LocalLoudnessStore.lufs(bvid: "BV1d6Et6WE8E", cid: 1, defaults: defaults)! == -18.5,
                     "remove on an absent key must not disturb others")
        LocalLoudnessStore.remove(bvid: "BV1d6Et6WE8E", cid: 1, defaults: defaults)
        precondition(LocalLoudnessStore.lufs(bvid: "BV1d6Et6WE8E", cid: 1, defaults: defaults) == nil,
                     "remove must clear the entry")
        LocalLoudnessStore.save(bvid: "BV1d6Et6WE8E", cid: 1, -18.5, defaults: defaults)
        LocalLoudnessStore.removeAll(defaults: defaults)
        precondition(LocalLoudnessStore.lufs(defaults: defaults).isEmpty,
                     "removeAll must clear everything")

        // 切片C 档位: 显式 target=-23 与实测 -18.5 反向 (衰减), gain=-4.5 →
        // 10^(-4.5/20) ≈ 0.5957 —— 首个负增益方向钉测 (removeAll 清库后
        // 需重种实测, 否则走未测恒等路径)。
        LocalLoudnessStore.save(bvid: "BV1d6Et6WE8E", cid: 1, -18.5, defaults: defaults)
        let downAmp = Double(LocalLoudnessStore.linearAmp(bvid: "BV1d6Et6WE8E", cid: 1, target: -23.0, defaults: defaults))
        precondition(abs(downAmp - 0.5957) < 1e-3, "negative gain must attenuate: \(downAmp)")

        // TargetStore: 默认 -14; 档位 save 往返; 非档位拒收回退现状。
        precondition(LocalLoudnessTargetStore.target(defaults: defaults) == -14.0,
                     "default target is -14")
        LocalLoudnessTargetStore.save(-12.0, defaults: defaults)
        precondition(LocalLoudnessTargetStore.target(defaults: defaults) == -12.0,
                     "saved choice must roundtrip")
        LocalLoudnessTargetStore.save(-17.0, defaults: defaults)
        precondition(LocalLoudnessTargetStore.target(defaults: defaults) == -12.0,
                     "off-choice save must be refused")
    }

    /// feat 155 SilenceDetection: 合并/最短时长/严格阈值/非 finite 防御,
    /// 以及 skipTarget 左闭右开裁决与 epsilon 落点。
    static func silenceMathChecks() {
        // 20 个全静音窗 → 合并成一段 [0, 10)。
        let allSilent = SilenceDetection.windows(meanSquares: [Double](repeating: 0.0, count: 20),
                                                 windowSeconds: 0.5)
        precondition(allSilent == [SilenceDetection.Window(start: 0, end: 10.0)],
                     "one silent run must merge to one window: \(allSilent)")

        // 10 窗: 前 4 静 (2.0s 保留) + 1 响 + 后 2 静 (1.0s 丢弃)。
        var mixed = [Double](repeating: 0.0, count: 4)
        mixed.append(0.5)
        mixed.append(contentsOf: [Double](repeating: 0.0, count: 2))
        let shortTail = SilenceDetection.windows(meanSquares: mixed, windowSeconds: 0.5)
        precondition(shortTail == [SilenceDetection.Window(start: 0, end: 2.0)],
                     "sub-minimum run must be dropped: \(shortTail)")

        // 20 窗: 5 静 (0–2.5) + 2 响 + 5 静 (3.5–6.0) → 两段。
        var twoRuns = [Double](repeating: 0.0, count: 5)
        twoRuns.append(contentsOf: [0.5, 0.5])
        twoRuns.append(contentsOf: [Double](repeating: 0.0, count: 5))
        let runs = SilenceDetection.windows(meanSquares: twoRuns, windowSeconds: 0.5)
        precondition(runs == [SilenceDetection.Window(start: 0, end: 2.5),
                              SilenceDetection.Window(start: 3.5, end: 6.0)],
                     "two runs must yield two windows: \(runs)")

        // 最短入选边界: 恰 4 窗 (2.0s) 保留, 3 窗 (1.5s) 丢弃。
        var boundary = [Double](repeating: 0.0, count: 4)
        boundary.append(0.5)
        boundary.append(contentsOf: [Double](repeating: 0.0, count: 3))
        let exact = SilenceDetection.windows(meanSquares: boundary, windowSeconds: 0.5)
        precondition(exact == [SilenceDetection.Window(start: 0, end: 2.0)],
                     "exactly-minimum run must be kept: \(exact)")

        // 非 finite 均方按响亮算; 恰在阈值上的窗按响亮 (严格 <)。
        var withNaN = [Double.nan]
        withNaN.append(contentsOf: [Double](repeating: 9e-5, count: 4))
        let nanCase = SilenceDetection.windows(meanSquares: withNaN, windowSeconds: 0.5)
        precondition(nanCase == [SilenceDetection.Window(start: 0.5, end: 2.5)],
                     "nan window must break the run and threshold must be strict: \(nanCase)")
        precondition(SilenceDetection.windows(meanSquares: [Double](repeating: 1e-4, count: 5),
                                              windowSeconds: 0.5).isEmpty,
                     "window exactly at threshold counts as loud")
        let under = SilenceDetection.windows(meanSquares: [Double](repeating: 9e-5, count: 5),
                                             windowSeconds: 0.5)
        precondition(under == [SilenceDetection.Window(start: 0, end: 2.5)],
                     "just under threshold counts as silent: \(under)")

        // 降级: 空输入 / windowSeconds ≤ 0 → 空。
        precondition(SilenceDetection.windows(meanSquares: [], windowSeconds: 0.5).isEmpty,
                     "empty input must read empty")
        precondition(SilenceDetection.windows(meanSquares: [0.0], windowSeconds: 0).isEmpty,
                     "zero windowSeconds must read empty")

        // skipTarget: 左闭右开 + epsilon 落点。t == start 命中 (含), t == end
        // 不命中 (跳到窗尾及以后即停), 非 finite 恒 nil。
        let w = [SilenceDetection.Window(start: 2.0, end: 10.0)]
        precondition(SilenceDetection.skipTarget(atSeconds: 1.99, in: w) == nil,
                     "before the window stays put")
        precondition(SilenceDetection.skipTarget(atSeconds: 2.0, in: w) == 10.0 + 0.25,
                     "window start is included")
        precondition(SilenceDetection.skipTarget(atSeconds: 9.99, in: w) == 10.0 + 0.25,
                     "inside the window seeks to end + epsilon")
        precondition(SilenceDetection.skipTarget(atSeconds: 10.0, in: w) == nil,
                     "window end is excluded (right-open)")
        precondition(SilenceDetection.skipTarget(atSeconds: 10.01, in: w) == nil,
                     "past the window stays put")
        precondition(SilenceDetection.skipTarget(atSeconds: .nan, in: w) == nil,
                     "non-finite position stays put")
    }

    /// LocalSilenceStore: 键 `bvid-cid`、按 cid 隔离、非法区间剔除、空数组
    /// = 已测无静音 (isMeasured 区分缺键)、删除联动三态。
    static func silenceStoreChecks() {
        let suite = "coretest.silence.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            preconditionFailure("isolated defaults suite missing")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(LocalSilenceStore.key(bvid: "BV1", cid: 7) == "BV1-7",
                     "key must mirror the StreamCache file name layout")
        precondition(!LocalSilenceStore.isMeasured(bvid: "BV1x", cid: 1, defaults: defaults),
                     "unmeasured track must read unmeasured")
        precondition(LocalSilenceStore.windows(bvid: "BV1x", cid: 1, defaults: defaults).isEmpty,
                     "unmeasured track reads no windows")

        // 往返 + 按 cid 隔离。
        let fixture = [SilenceDetection.Window(start: 0, end: 3.0),
                       SilenceDetection.Window(start: 5.0, end: 7.5)]
        LocalSilenceStore.save(bvid: "BV1x", cid: 1, fixture, defaults: defaults)
        precondition(LocalSilenceStore.windows(bvid: "BV1x", cid: 1, defaults: defaults) == fixture,
                     "windows must roundtrip")
        precondition(LocalSilenceStore.isMeasured(bvid: "BV1x", cid: 1, defaults: defaults),
                     "save must mark the track measured")
        precondition(LocalSilenceStore.windows(bvid: "BV1x", cid: 2, defaults: defaults).isEmpty,
                     "keys are per-cid")

        // 写侧防御: start==end / start<0 / start>end 剔除, 合法邻行保留。
        let garbage = [SilenceDetection.Window(start: 3.0, end: 3.0),
                       SilenceDetection.Window(start: -1.0, end: 2.0),
                       SilenceDetection.Window(start: 2.0, end: 1.0),
                       SilenceDetection.Window(start: 4.0, end: 6.0)]
        LocalSilenceStore.save(bvid: "BV1x", cid: 1, garbage, defaults: defaults)
        precondition(LocalSilenceStore.windows(bvid: "BV1x", cid: 1, defaults: defaults)
                         == [SilenceDetection.Window(start: 4.0, end: 6.0)],
                     "invalid windows must be dropped on save")

        // 空数组 = "测过, 无静音": isMeasured 仍 true (重测门按它放行)。
        LocalSilenceStore.save(bvid: "BV1x", cid: 3, [], defaults: defaults)
        precondition(LocalSilenceStore.isMeasured(bvid: "BV1x", cid: 3, defaults: defaults),
                     "empty measurement must mark the track measured")
        precondition(LocalSilenceStore.windows(bvid: "BV1x", cid: 3, defaults: defaults).isEmpty,
                     "empty measurement reads no windows")

        // 删除联动: remove 缺键不动他人; 命中清条目回未测; removeAll 全清。
        LocalSilenceStore.save(bvid: "BV1x", cid: 1, fixture, defaults: defaults)
        LocalSilenceStore.remove(bvid: "BV1x", cid: 9, defaults: defaults)
        precondition(LocalSilenceStore.isMeasured(bvid: "BV1x", cid: 1, defaults: defaults),
                     "remove on an absent key must not disturb others")
        LocalSilenceStore.remove(bvid: "BV1x", cid: 1, defaults: defaults)
        precondition(!LocalSilenceStore.isMeasured(bvid: "BV1x", cid: 1, defaults: defaults),
                     "remove must clear the entry")
        LocalSilenceStore.removeAll(defaults: defaults)
        precondition(!LocalSilenceStore.isMeasured(bvid: "BV1x", cid: 3, defaults: defaults),
                     "removeAll must clear everything")
    }

    /// feat 93: 播放控制 Widget 的命令 URL 解析。每条钉测对应 parse 的
    /// 一个分支或归一行为, nil = 前台化不做事 (老入口 open/未知 host)。
    static func widgetCommandChecks() {
        func cmd(_ raw: String) -> WidgetCommand? {
            guard let url = URL(string: raw) else {
                preconditionFailure("fixture URL must construct: \(raw)")
            }
            return WidgetCommand.parse(url)
        }
        precondition(cmd("youtubemusic://command?action=next") == .next,
                     "action=next resolves to .next")
        precondition(cmd("youtubemusic://command?action=playpause") == .playPause,
                     "action=playpause resolves to .playPause")
        precondition(cmd("youtubemusic://command?action=previous") == .previous,
                     "action=previous resolves to .previous")
        precondition(cmd("youtubemusic://command?action=NEXT") == .next,
                     "action value is case-insensitive")
        precondition(cmd("youtubemusic://command?Action=playpause") == .playPause,
                     "query item name is case-insensitive")
        precondition(cmd("youtubemusic://command?action=next&x=1") == .next,
                     "extra query params do not disturb the action match")
        precondition(cmd("youtubemusic://command?action=rewind") == nil,
                     "unknown action is refused")
        precondition(cmd("youtubemusic://command?action=") == nil,
                     "empty action is refused")
        precondition(cmd("youtubemusic://command") == nil,
                     "missing action query is refused")
        precondition(cmd("youtubemusic://queue") == .openQueue,
                     "legacy queue entry stays routable")
        precondition(cmd("youtubemusic://search") == .openSearch,
                     "legacy search entry stays routable")
        // feat 116 大尺寸小组件: 大号卡面的曲库行与队列/搜索同走 host
        // 分流 — 新行是新 host, 不是第二套 query 形状。
        precondition(cmd("youtubemusic://liked") == .openLiked,
                     "liked host routes to .openLiked")
        precondition(cmd("youtubemusic://listenlater") == nil,
                     "the removed listen-later host stays a foreground-only no-op")
        precondition(cmd("youtubemusic://LIKED") == .openLiked,
                     "liked host is case-insensitive")
        precondition(cmd("youtubemusic://ListenLater") == nil,
                     "the removed listen-later host is case-insensitively gone")
        precondition(cmd("youtubemusic://likeds") == nil,
                     "near-miss liked host stays a foreground-only no-op")
        precondition(cmd("youtubemusic://listen") == nil,
                     "near-miss listenlater host stays a foreground-only no-op")
        precondition(cmd("youtubemusic://open") == nil,
                     "open host stays a foreground-only no-op")
        precondition(cmd("youtubemusic://bogus") == nil,
                     "unknown host stays a foreground-only no-op")
        precondition(cmd("https://command?action=next") == nil,
                     "foreign scheme is refused")
        precondition(cmd("youtubemusic://") == nil,
                     "hostless URL is refused")
    }

    /// feat 94: 链接直达 (youtubemusic://track?bvid=...) 的解析钉测与
    /// TrackLink.url 分享串格式。nil = 只前台化不做事, 与 93 的未知入口
    /// 同一契约; bvid 值保持原大小写, 只 trim 空白。
    static func trackLinkChecks() {
        func cmd(_ raw: String) -> WidgetCommand? {
            guard let url = URL(string: raw) else {
                preconditionFailure("fixture URL must construct: \(raw)")
            }
            return WidgetCommand.parse(url)
        }
        precondition(cmd("youtubemusic://track?bvid=BV1FT30Orphan0") == .track(bvid: "BV1FT30Orphan0", t: nil),
                     "track host with bvid resolves to .track")
        precondition(cmd("youtubemusic://track") == nil,
                     "missing bvid query is refused")
        precondition(cmd("youtubemusic://track?bvid=") == nil,
                     "empty bvid is refused")
        precondition(cmd("youtubemusic://track?bvid=%20") == nil,
                     "whitespace-only bvid trims to empty and is refused")
        precondition(cmd("youtubemusic://track?bvid=%20BV1x%20") == .track(bvid: "BV1x", t: nil),
                     "bvid is trimmed of surrounding whitespace")
        precondition(cmd("youtubemusic://track?p=1&bvid=BV1FT30Orphan0") == .track(bvid: "BV1FT30Orphan0", t: nil),
                     "extra query params before bvid do not disturb the match")
        precondition(cmd("youtubemusic://track?bvid=BV1FT30Orphan0&vd_source=probe") == .track(bvid: "BV1FT30Orphan0", t: nil),
                     "extra query params after bvid do not disturb the match")
        precondition(cmd("youtubemusic://track?BVID=BV1FT30Orphan0") == .track(bvid: "BV1FT30Orphan0", t: nil),
                     "query item name is case-insensitive")
        precondition(cmd("youtubemusic://TRACK?bvid=BV1x") == .track(bvid: "BV1x", t: nil),
                     "host is case-insensitive")
        precondition(cmd("youtubemusic://track?bvid=bv1xyz") == .track(bvid: "bv1xyz", t: nil),
                     "bvid value keeps its original casing")
        precondition(cmd("youtubemusic://tracks?bvid=BV1x") == nil,
                     "near-miss host stays a foreground-only no-op")
        precondition(cmd("http://track?bvid=BV1x") == nil,
                     "foreign scheme is refused")
        precondition(TrackLink.url(for: "BV1FT30Orphan0").absoluteString == "https://www.bilibili.com/video/BV1FT30Orphan0",
                     "share URL is the bare watch page")
        precondition(TrackLink.url(for: "bv1abc").absoluteString == "https://www.bilibili.com/video/bv1abc",
                     "share URL passes the bvid through unchanged")
    }

    // feat 96: the remaining-view queue summary — count and wall clock of
    // everything after the playing row, rounded exactly like queueSummary
    // with the sub-half-minute honesty line and the non-finite clamps.
    static func queueRemainderChecks() {
        precondition(PlaybackState.queueRemainder(count: 0, totalSeconds: 120) == "",
                     "zero remaining tracks collapse to an empty label")
        precondition(PlaybackState.queueRemainder(count: 3, totalSeconds: 0) == "接下来 3 首 · 不足 1 分钟",
                     "zero seconds stay under the one-minute line")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: -5) == "接下来 1 首 · 不足 1 分钟",
                     "negative clock clamps to zero, not a negative line")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: 29) == "接下来 1 首 · 不足 1 分钟",
                     "29s rounds to zero minutes and admits it")
        precondition(PlaybackState.queueRemainder(count: 2, totalSeconds: 30) == "接下来 2 首 · 1 分钟",
                     "the 30s half rounds up into one minute")
        precondition(PlaybackState.queueRemainder(count: 2, totalSeconds: 59) == "接下来 2 首 · 1 分钟",
                     "59s still rounds into one minute")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: 60) == "接下来 1 首 · 1 分钟",
                     "exactly one minute stays a single minute")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: 90) == "接下来 1 首 · 2 分钟",
                     "the 90s half rounds up to two minutes")
        precondition(PlaybackState.queueRemainder(count: 2, totalSeconds: 89.6) == "接下来 2 首 · 1 分钟",
                     "89.6s rounds down to one minute")
        precondition(PlaybackState.queueRemainder(count: 2, totalSeconds: 90.4) == "接下来 2 首 · 2 分钟",
                     "90.4s rounds up to two minutes")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: 181) == "接下来 1 首 · 3 分钟",
                     "the seed track's 181s reads as three minutes")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: 3600) == "接下来 1 首 · 1 小时",
                     "a flat hour drops the zero-minute tail")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: 3661) == "接下来 1 首 · 1 小时 1 分钟",
                     "3661s spills one hour and one minute")
        precondition(PlaybackState.queueRemainder(count: 2, totalSeconds: 7200) == "接下来 2 首 · 2 小时",
                     "flat multi-hours drop the tail")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: .nan) == "接下来 1 首 · 不足 1 分钟",
                     "NaN seconds clamp to zero, never a crash at Int(NaN)")
        precondition(PlaybackState.queueRemainder(count: 1, totalSeconds: .infinity) == "接下来 1 首 · 不足 1 分钟",
                     "infinite seconds clamp to zero")
    }

    // feat 277: the playlist detail summary line — exact m:ss total (the
    // 165 label without the remainder segment), negatives filtered before
    // the sum, all-zero durations falling back to the bare count line and
    // the hour roll sharing clockText's source of truth.
    static func playlistDurationChecks() {
        precondition(PlaybackState.playlistDurationLabel(count: 0, durations: [60]) == "",
                     "zero tracks collapse to an empty label")
        precondition(PlaybackState.playlistDurationLabel(count: 3, durations: []) == "共 3 首",
                     "missing durations fall back to the bare count line")
        precondition(PlaybackState.playlistDurationLabel(count: 2, durations: [-5, -6]) == "共 2 首",
                     "an all-negative sum never invents a duration segment")
        precondition(PlaybackState.playlistDurationLabel(count: 1, durations: [65]) == "共 1 首 · 总时长 1:05",
                     "a single track reads as m:ss")
        precondition(PlaybackState.playlistDurationLabel(count: 2, durations: [125, 45]) == "共 2 首 · 总时长 2:50",
                     "two tracks sum before formatting")
        precondition(PlaybackState.playlistDurationLabel(count: 2, durations: [-10, 60]) == "共 2 首 · 总时长 1:00",
                     "negative entries filter out before the sum")
        precondition(PlaybackState.playlistDurationLabel(count: 2, durations: [3600, 1]) == "共 2 首 · 总时长 1:00:01",
                     "an hour rolls into h:mm:ss exactly like clockText")
        precondition(PlaybackState.playlistDurationLabel(count: 1, durations: [65.9]) == "共 1 首 · 总时长 1:05",
                     "fractional seconds truncate toward zero")
        precondition(PlaybackState.playlistDurationLabel(count: 2, durations: [.nan, 30]) == "共 2 首 · 总时长 0:30",
                     "NaN entries contribute nothing, never a crash")
        precondition(PlaybackState.playlistDurationLabel(count: 2, durations: [.infinity, 30]) == "共 2 首 · 总时长 0:30",
                     "infinite durations contribute nothing and never poison the total")
    }

    // The track command accepts a whole-second timestamp and ignores malformed values.
    static func trackTimestampChecks() {
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&t=130")!)
                     == .track(bvid: "BV1x", t: 130),
                     "a t query rides the track command")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x")!)
                     == .track(bvid: "BV1x", t: nil),
                     "no t query leaves the seek nil")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&t=")!)
                     == .track(bvid: "BV1x", t: nil),
                     "an empty t value drops the seek")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&t=2m")!)
                     == .track(bvid: "BV1x", t: nil),
                     "a non-integer t value drops the seek")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&t=abc")!)
                     == .track(bvid: "BV1x", t: nil),
                     "a garbage t value drops the seek")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&t=-5")!)
                     == .track(bvid: "BV1x", t: -5),
                     "negative parses honestly; the seek side clamps")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&t=+90")!)
                     == .track(bvid: "BV1x", t: 90),
                     "Int(String) accepts a leading plus, so the seek survives")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&t=%2090")!)
                     == .track(bvid: "BV1x", t: 90),
                     "t whitespace trims before the Int read, like bvid")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?t=130&bvid=BV1x")!)
                     == .track(bvid: "BV1x", t: 130),
                     "query order does not matter for the seek")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&t=1.5")!)
                     == .track(bvid: "BV1x", t: nil),
                     "a fractional t value drops the seek")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&foo=bar&t=3")!)
                     == .track(bvid: "BV1x", t: 3),
                     "stray queries do not disturb the seek")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://track?bvid=BV1x&TT=5")!)
                     == .track(bvid: "BV1x", t: nil),
                     "a TT near-name is not the seek")
    }

    /// feat 147's voice-search cleanup: the recognizer hands back padded
    /// transcripts with a trailing sentence punctuation; cleanup trims the
    /// padding, strips only the trailing run, collapses interior whitespace
    /// to single spaces, and yields an empty query for all-symbol noise.
    /// Interior punctuation survives — it is part of the spoken phrase.
    static func voiceQueryCleanupChecks() {
        precondition(VoiceQuery.cleanup("  晴天  ") == "晴天",
                     "outer whitespace trims")
        precondition(VoiceQuery.cleanup("播放晴天。") == "播放晴天",
                     "a trailing CJK period is stripped")
        precondition(VoiceQuery.cleanup("hello world!") == "hello world",
                     "trailing latin punctuation is stripped")
        precondition(VoiceQuery.cleanup("。。。") == "",
                     "all-punctuation noise yields an empty query")
        precondition(VoiceQuery.cleanup("周杰伦 晴天, 继续听") == "周杰伦 晴天, 继续听",
                     "interior punctuation survives")
        precondition(VoiceQuery.cleanup("晴天。\n\n ") == "晴天",
                     "newlines and padding trim together")
        precondition(VoiceQuery.cleanup("") == "",
                     "an empty transcript yields an empty query")
        precondition(VoiceQuery.cleanup("晴天！？") == "晴天",
                     "the trailing punctuation run strips to the last letter")
    }

    /// 131's browse deep links: season rides the same non-empty-only
    /// contract as track; source resolves through the ShortcutSource
    /// enum, so an unknown raw refuses rather than guessing a default (the
    /// unknownSource philosophy). Both commands carry the source layer's
    /// semantics — the URL layer never resolves names against the store.
    static func deepLinkBrowseParseChecks() {
        // feat 159 的合集深链: the bvid host keeps track's non-empty-only
        // contract (the anchor is ASCII, so no CJK pin rides along).
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://season?bvid=BV1abc")!)
                     == .openSeason(bvid: "BV1abc"),
                     "a plain bvid anchors the season command")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://season?bvid=%20BV1abc%20")!)
                     == .openSeason(bvid: "BV1abc"),
                     "season bvid whitespace trims before the command lands")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://season")!) == nil,
                     "a queryless season host is not a command")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://season?bvid=")!) == nil,
                     "an empty season bvid parses nil, like track")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://season?foo=BV1abc")!) == nil,
                     "a stray season query is not the bvid")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://source?raw=liked")!)
                     == .openSource(.liked),
                     "a known source raw lands the enum")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://source?raw=supermix")!)
                     == .openSource(.supermix),
                     "each ShortcutSource raw routes by its declared value")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://source?raw=LIKE")!) == nil,
                     "raw matching is case-sensitive — an unknown raw refuses")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://source?raw=playlist")!) == nil,
                     "a host-name as raw is not a source")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://source")!) == nil,
                     "a queryless source host is not a command")
        precondition(WidgetCommand.parse(URL(string: "youtubemusic://source?raw=")!) == nil,
                     "an empty raw parses nil, not a default source")
    }

    /// feat 132 outbound deep-link generators: AppDeepLink and
    /// WidgetCommand.parse must stay the same contract both ways — a
    /// generated URL reparses to the command the sender meant, without a
    /// parallel decoder.
    static func roundTripDeepLinkChecks() {
        precondition(WidgetCommand.parse(AppDeepLink.track("BV1abc")) == .track(bvid: "BV1abc", t: nil),
                     "a plain track link round-trips to the track command without a seek")
        precondition(WidgetCommand.parse(AppDeepLink.track("BV1abc", at: 204.7)) == .track(bvid: "BV1abc", t: 204),
                     "a fractional second floors to the integer seek")
        precondition(WidgetCommand.parse(AppDeepLink.track("BV1abc", at: 0)) == .track(bvid: "BV1abc", t: nil),
                     "a zero timestamp is omitted, same as TrackLink.timeStamped's gate")
        precondition(WidgetCommand.parse(AppDeepLink.source(.libraryShuffle)) == .openSource(.libraryShuffle),
                     "a source link round-trips through its raw value")
        // feat 159 的合集出站面: the season link round-trips like its
        // track sibling — the bvid anchor rides out verbatim and parses
        // back as the same command.
        let seasonURL = AppDeepLink.season("BV1abc")
        precondition(WidgetCommand.parse(seasonURL) == .openSeason(bvid: "BV1abc"),
                     "a season link round-trips to the season command")
        precondition(seasonURL.absoluteString.contains("season?bvid=BV1abc"),
                     "the outbound season URL keeps the bvid verbatim (ASCII)")
        precondition(WidgetCommand.parse(AppDeepLink.season("")) == nil,
                     "the generator does not pre-filter — the parse side keeps the empty-bvid refusal")
    }

    /// 98's playlist dedupe plan: first occurrence survives, later repeats
    /// drop. The queue template's keep-the-playing-row rule is absent — a
    /// playlist has no sounding row, so the plain first-occurrence rule is
    /// the whole story. Pure index math, one pin per rule scope.
    static func playlistDeduplicationChecks() {
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: []).isEmpty,
                     "an empty playlist has nothing to dedupe")
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: ["BV1x"]).isEmpty,
                     "a one-row playlist cannot repeat itself")
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: ["BV1x", "BV2y", "BV3z"]).isEmpty,
                     "a unique playlist plans no removals")
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: ["BV1x", "BV1x", "BV1x"])
                     == [1, 2],
                     "an all-same list keeps only its first row")
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: ["BV1x", "BV2y", "BV3z", "BV1x"])
                     == [3],
                     "a head-tail repeat drops the later twin")
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: ["BV1x", "BV2y", "BV1x", "BV3z", "BV1x"])
                     == [2, 4],
                     "mid-list repeats all fall past the first occurrence")
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: ["BV1x", "BV2y", "BV1x", "BV2y"])
                     == [2, 3],
                     "interleaved keys collapse independently")
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: ["BV1x", "BV2y", "BV3z", "BV2y", "BV1x"])
                     == [3, 4],
                     "non-adjacent repeats keep the original order otherwise")
        precondition(PlaybackState.playlistDeduplicationPlan(bvids: ["", "", "BV1x"])
                     == [1],
                     "a blank bvid is still a key; blank twins collapse")
        precondition(PlaybackState.deduplicationToast(count: 3) == "已去重 3 首",
                     "the playlist action reuses the queue sheet's dedupe wording")
    }

    /// feat 113 App Intents 参数化播放: the bridge carries prefix strings
    /// ("playlist:<名>" / "source:<raw>"), so the pure router folds each
    /// query into an executable route. Every branch plus the drift shapes
    /// (leading space, empty payload, dead raw) is pinned here.
    static func shortcutRouteChecks() {
        precondition(ShortcutRoute.route("海阔天空") == .plain(text: "海阔天空"),
                     "an unprefixed query stays the plain text path")
        precondition(ShortcutRoute.route("play") == .plain(text: "play"),
                     "playlist's substring is not a prefix; hasPrefix matches whole words")
        precondition(ShortcutRoute.route(" playlist:晨风") == .plain(text: " playlist:晨风"),
                     "a leading space breaks the prefix and stays plain text")
        precondition(ShortcutRoute.route("playlist:晨风歌单") == .playlist(name: "晨风歌单"),
                     "the playlist prefix folds to a playlist route")
        precondition(ShortcutRoute.route("playlist:") == .plain(text: "playlist:"),
                     "an empty playlist name folds back to plain text")
        precondition(ShortcutRoute.route("source:liked") == .source(.liked),
                     "a valid source raw folds to the enum case")
        precondition(ShortcutRoute.route("source:listenLater") == .unknownSource(raw: "listenLater"),
                     "a source removed from the enum becomes old-bridge residue, never a guessed default")
        precondition(ShortcutRoute.route("source:vanished") == .unknownSource(raw: "vanished"),
                     "a dead raw is listed as unknown, never guessed to a default source")
        precondition(ShortcutRoute.route("source:") == .plain(text: "source:"),
                     "an empty source payload folds back to plain text")
        precondition(ShortcutRoute.route("playlist:liked") == .playlist(name: "liked"),
                     "the first prefix wins; a source word inside playlist payload stays playlist")
    }
    static func keyboardRouteChecks() {
        precondition(KeyboardRoute.action(forKey: " ", shift: false) == .playPause,
                     "space toggles playback")
        precondition(KeyboardRoute.action(forKey: "k", shift: false) == .playPause,
                     "k is YTM's second toggle key")
        precondition(KeyboardRoute.action(forKey: "j", shift: false) == nil,
                     "unshifted j resolves to nothing — the seek arm is gone")
        precondition(KeyboardRoute.action(forKey: "l", shift: false) == nil,
                     "unshifted l resolves to nothing — the seek arm is gone")
        precondition(KeyboardRoute.action(forKey: "j", shift: true) == .skipPrevious,
                     "shift+j skips to the previous track")
        precondition(KeyboardRoute.action(forKey: "l", shift: true) == .skipNext,
                     "shift+l skips to the next track")
        precondition(KeyboardRoute.action(forKey: "r", shift: false) == .toggleRepeat,
                     "r cycles the repeat mode")
        precondition(KeyboardRoute.action(forKey: "s", shift: false) == .toggleShuffle,
                     "s toggles shuffle")
        precondition(KeyboardRoute.action(forKey: "q", shift: false) == .toggleQueue,
                     "q toggles the queue sheet")
        // Shifted glyphs arrive upper-case; the map folds case and lets the
        // flag — not the glyph — carry the distinction.
        precondition(KeyboardRoute.action(forKey: "J", shift: true) == .skipPrevious,
                     "an upper-case J still routes by the shift flag")
        precondition(KeyboardRoute.action(forKey: "L", shift: true) == .skipNext,
                     "an upper-case L still routes by the shift flag")
        // Unshifted j/l resolve to nil (the ±10s seek arms died with feat
        // 258); the shift flag now only gates skip on the shared letters.
        precondition(KeyboardRoute.action(forKey: "r", shift: true) == .toggleRepeat,
                     "shift+r keeps the repeat cycle")
        precondition(KeyboardRoute.action(forKey: "x", shift: false) == nil,
                     "an unmapped key resolves to nothing")
        precondition(KeyboardRoute.action(forKey: "", shift: false) == nil,
                     "an empty key resolves to nothing")
    }

    /// feat 119 Spotlight 曲库索引: the identifier scheme keeps feat 94's
    /// plain-bvid donations routing as tracks, routes the playlist prefix
    /// (the artist prefix left with the artist feature), and rejects
    /// malformed prefixes and blanks.
    static func spotlightRouteChecks() {
        precondition(SpotlightRoute.route("BV1FT30Orphan0") == .track(bvid: "BV1FT30Orphan0"),
                     "a plain identifier stays feat 94's track donation")
        precondition(SpotlightRoute.route(" 深夜电台 ") == .track(bvid: "深夜电台"),
                     "surrounding blanks trim before the track falls through")
        precondition(SpotlightRoute.route("playlist:深夜电台") == .playlist("深夜电台"),
                     "the playlist prefix names its list")
        precondition(SpotlightRoute.route("artist:ヨルシカ") == nil,
                     "the removed artist prefix rejects like any unknown prefix")
        precondition(SpotlightRoute.route("") == nil,
                     "an empty identifier routes to nothing")
        precondition(SpotlightRoute.route("playlist:") == nil,
                     "an empty playlist name routes to nothing")
        precondition(SpotlightRoute.route("junk:whatever") == nil,
                     "an unknown prefix rejects instead of starting a garbage search")
    }

    /// feat 119 Spotlight 曲库索引: the catalog builder's order (tracks,
    /// playlists, liked — the artist tail left with the artist feature),
    /// its dedupe (repeated bvids keep first), its blank filters, and
    /// the cap.
    static func spotlightCatalogChecks() {
        let base = DemoTrack.bilibiliSample
        func row(_ title: String, _ bvid: String) -> DemoTrack {
            DemoTrack(title: title, artist: base.artist, artworkURL: base.artworkURL,
                      lyrics: base.lyrics, bilibiliURL: base.bilibiliURL, bvid: bvid, cid: base.cid,
                      duration: base.duration, version: base.version, lyricsTranslation: base.lyricsTranslation)
        }
        let bareTrack = DemoTrack(title: "裸曲", artist: "浪人", artworkURL: base.artworkURL,
                                lyrics: base.lyrics, bilibiliURL: base.bilibiliURL, bvid: "BVbare0000001",
                                cid: base.cid, duration: base.duration, version: base.version,
                                lyricsTranslation: base.lyricsTranslation)
        let snapshot = SpotlightCatalog.Snapshot(
            tracks: [row("甲", "BVoNE000001"), row("甲", "BVoNE000001"), row("乙", "BVoNE000002"), bareTrack],
            playlists: [("深夜电台", 7), ("", 3), ("拉丁选集", 2)],
            likedCount: 12
        )
        let entries = SpotlightCatalog.entries(snapshot)
        precondition(entries.count == 6, "dupes and blanks drop before the order is fixed")
        precondition(entries[0].identifier == "BVoNE000001" && entries[0].kind == "audio",
                     "the first track wins the bvid dedupe")
        precondition(entries[0].subtitle == base.artist,
                     "a track's subtitle is its artist alone")
        precondition(entries[2].identifier == "BVbare0000001" && entries[2].subtitle == "浪人",
                     "a bare track's subtitle is the artist alone")
        precondition(entries[3] == SpotlightCatalog.Entry(identifier: "playlist:深夜电台", title: "深夜电台",
                                                          subtitle: "7 首", kind: "playlist"),
                     "playlists follow the tracks with their count line")
        precondition(entries[4].identifier == "playlist:拉丁选集" && entries[4].subtitle == "2 首",
                     "the blank playlist drops between its named siblings")
        precondition(entries[5].identifier == "playlist:喜欢的歌曲" && entries[5].subtitle == "12 首",
                     "the liked row closes the catalog and indexes only when it holds songs")
        // The cap: 600 unique tracks yield exactly maxEntries rows, all of
        // them tracks (the catalog tails never outrank the head).
        let flood = (0..<600).map { row("洪\($0)", String(format: "BVflood%06d", $0)) }
        let flooded = SpotlightCatalog.entries(SpotlightCatalog.Snapshot(tracks: flood))
        precondition(flooded.count == SpotlightCatalog.maxEntries, "the cap clamps the flood")
        precondition(flooded.last?.identifier == String(format: "BVflood%06d", SpotlightCatalog.maxEntries - 1),
                     "the cap keeps the head of the order")
    }

    /// feat 117 iPad 分栏侧栏: the sidebar's item list is the single
    /// source both presentations render — row order must equal tab order
    /// (the tab bar and the sidebar are the same navigation), titles and
    /// glyphs are the literals smoke screenshots and accessibility read,
    /// and MusicTab stays Hashable because TabView's selection binding
    /// and the sidebar's ForEach id both key on it.
    static func splitSidebarChecks() {
        precondition(SplitSidebar.items.count == 3,
                     "the sidebar carries exactly the three root tabs")
        precondition(SplitSidebar.items.map(\.tab) == [.home, .search, .library],
                     "sidebar rows keep the tab bar's order: home, search, library")
        precondition(SplitSidebar.items.map(\.title) == ["首页", "搜索", "曲库"],
                     "sidebar titles match the tab bar labels verbatim")
        precondition(SplitSidebar.items.map(\.icon) == ["house.fill", "magnifyingglass", "bookmark"],
                     "sidebar glyphs match the tab bar icons verbatim")
        precondition(Set([MusicTab.home, .search, .library]).count == 3,
                     "MusicTab stays Hashable and distinct for selection keys")
    }

    /// feat 120 锁屏/灵动岛播控: the ActivityCommand wire parse — same
    /// prefix discipline as SpotlightRoute, unknown prefixes and suffixes
    /// reject so a stale widget payload fires nothing.
    static func activityCommandChecks() {
        precondition(ActivityCommand.route("activity:playPause") == .playPause,
                     "the wire form routes to the play/pause command")
        precondition(ActivityCommand.route("activity:next") == .next,
                     "the wire form routes to the next-track command")
        precondition(ActivityCommand.route("activity:prev") == .prev,
                     "feat 121 the desktop widget's back button rides the same wire")
        precondition(ActivityCommand.route("activity:play") == .play,
                     "feat 124 the Siri resume command rides the same wire as the buttons")
        precondition(ActivityCommand.route("activity:pause") == .pause,
                     "feat 124 the Siri pause command routes to a distinct case, not the toggle")
        precondition(ActivityCommand.route("activity:like") == .like,
                     "feat 128 the Siri like command rides the same bus as the transport commands")
        precondition(ActivityCommand.route("activity:listenLater") == nil,
                     "the removed Siri listen-later suffix rejects like any unknown command")
        precondition(ActivityCommand.route("activity:shuffle") == nil,
                     "an unknown suffix rejects instead of firing a random command")
        precondition(ActivityCommand.route("activity:") == nil,
                     "a bare prefix routes to nothing")
        precondition(ActivityCommand.route("playPause") == nil,
                     "an unprefixed string stays unrouted — Spotlight's plain bvids live on another wire")
        precondition(ActivityCommand.route(nil) == nil,
                     "a nil object routes to nothing")
    }
}

/// Minimal HTTP origin for the proxy test: answers GET with a fixed body and
/// echoes the header values the proxy was supposed to inject.
private final class PlaybackFixture: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url, url.host == "api.bilibili.com", url.path == "/x/player/playurl",
              let query = url.query else { preconditionFailure("unexpected playback request") }
        precondition(request.cachePolicy == .reloadIgnoringLocalCacheData)
        precondition(request.value(forHTTPHeaderField: "Referer") == "https://www.bilibili.com/")
        precondition(request.value(forHTTPHeaderField: "User-Agent") == BiliDirectClient.browserUA)
        if query.contains("BVOffline") || (query.contains("BVDropped") && query.contains("fnval=16")) {
            let code: URLError.Code = query.contains("BVOffline") ? .notConnectedToInternet : .networkConnectionLost
            client?.urlProtocol(self, didFailWithError: URLError(code))
            return
        }
        let playable = (query.contains("BVFallback") || query.contains("BVDropped")) && query.contains("fnval=0")
        let status = playable ? 200 : (query.contains("BVLimited") ? 429 : 503)
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        let body = playable ? #"{"code":0,"data":{"durl":[{"url":"https://test.bilivideo.cn/a.mp4"}]}}"# : "{}"
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// All favorite reads and writes stay in this URLProtocol, including the initial account lookup.
private final class FavoriteRequestFixture: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        let cookie = request.value(forHTTPHeaderField: "Cookie") ?? ""
        let body: String
        switch url.path {
        case "/x/frontend/finger/spi":
            body = #"{"code":0,"data":{"b_3":"test","b_4":"test"}}"#
        case "/x/web-interface/nav":
            precondition(!cookie.contains("SESSDATA=explicit"))
            body = cookie.contains("SESSDATA=expired") ? #"{"code":-101}"# : #"{"code":0,"data":{"isLogin":true,"mid":"42"}}"#
        case "/x/v3/fav/folder/created/list-all":
            precondition(url.query?.contains("up_mid=42") == true && url.query?.contains("rid=80433022") == true)
            body = #"{"code":0,"data":null}"#
        case "/x/v3/fav/folder/created/list":
            if cookie.contains("SESSDATA=empty") {
                body = #"{"code":0,"data":{"count":0,"list":null}}"#
            } else if cookie.contains("SESSDATA=custom") {
                body = #"{"code":0,"data":{"count":1,"list":[{"id":66,"title":"自建"}]}}"#
            } else if url.query?.contains("pn=2") == true {
                body = #"{"code":0,"data":{"list":[{"id":77,"title":"默认收藏夹"}],"has_more":false}}"#
            } else {
                body = #"{"code":0,"data":{"list":[{"id":66,"title":"自建"}],"has_more":true}}"#
            }
        case "/x/v3/fav/resource/deal":
            precondition(request.httpMethod == "POST")
            precondition(cookie.contains("SESSDATA=paged") || cookie.contains("SESSDATA=explicit"))
            let fid = cookie.contains("SESSDATA=explicit") ? "55" : "77"
            var form = request.httpBody ?? Data()
            if form.isEmpty, let stream = request.httpBodyStream {
                stream.open()
                defer { stream.close() }
                var bytes = [UInt8](repeating: 0, count: 512)
                let n = stream.read(&bytes, maxLength: 512)
                if n > 0 { form = Data(bytes.prefix(n)) }
            }
            precondition(String(decoding: form, as: UTF8.self).contains("add_media_ids=\(fid)&"))
            body = #"{"code":0}"#
        default:
            preconditionFailure("Unexpected favorite request")
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

private final class RadioCIDFixture: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            preconditionFailure("Missing radio URL")
        }
        let body: String
        switch url.path {
        case "/x/web-interface/archive/related":
            body = #"{"code":0,"data":[{"bvid":"BVSeed","cid":1},{"bvid":"BVMulti","videos":2,"cid":2},{"bvid":"BVFail","title":"视频已失效","cid":3},{"bvid":"BVReady","cid":4}]}"#
        case "/x/web-interface/view" where url.query == "bvid=BVFallback":
            body = #"{"code":0,"data":{"cid":123}}"#
        default: preconditionFailure("Unexpected radio request: \(url)")
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

final class EchoOriginServer {
    let listener: NWListener
    let queue = DispatchQueue(label: "core.test.origin")

    var port: UInt16 { listener.port?.rawValue ?? 0 }

    private init(listener: NWListener) { self.listener = listener }

    static func start() async -> EchoOriginServer? {
        guard let listener = try? NWListener(using: .tcp, on: .any) else { return nil }
        let server = EchoOriginServer(listener: listener)
        listener.newConnectionHandler = { server.serve($0) }
        listener.start(queue: server.queue)
        for _ in 0..<40 {
            if server.port != 0 { return server }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        return nil
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveHead(connection, accumulated: Data())
    }

    private func receiveHead(_ connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] data, _, isComplete, error in
            guard let self, error == nil, !isComplete, let data else { connection.cancel(); return }
            let buffer = accumulated + data
            guard let headEnd = buffer.range(of: Data("\r\n\r\n".utf8)) else {
                if buffer.count > 32 * 1024 { connection.cancel() } else { self.receiveHead(connection, accumulated: buffer) }
                return
            }
            let head = String(decoding: buffer[..<headEnd.lowerBound], as: UTF8.self)
            var headers: [String: String] = [:]
            for line in head.components(separatedBy: "\r\n").dropFirst() {
                guard let colon = line.firstIndex(of: ":") else { continue }
                headers[String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()] =
                    String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            }
            let headOnly = head.hasPrefix("HEAD ")
            let body = Data("HELLO-DASH-SEGMENT".utf8)
            var response = "HTTP/1.1 200 OK\r\n"
            response += "Content-Type: application/octet-stream\r\n"
            response += "Content-Length: \(body.count)\r\n"
            response += "Accept-Ranges: bytes\r\n"
            response += "X-Echo-Method: \(headOnly ? "HEAD" : "GET")\r\n"
            response += "X-Echo-Referer: \(headers["referer"] ?? "MISSING")\r\n"
            response += "X-Echo-User-Agent: \(headers["user-agent"] ?? "MISSING")\r\n"
            response += "X-Echo-Range: \(headers["range"] ?? "MISSING")\r\n"
            response += "Connection: close\r\n\r\n"
            connection.send(content: Data(response.utf8) + (headOnly ? Data() : body), completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
        }

}
