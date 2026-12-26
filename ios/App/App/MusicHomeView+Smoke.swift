#if DEBUG
import SwiftUI
import UIKit
import AVKit

extension MusicHomeView {
    private var probePicker: PlaylistPicker {
        player.presentedSheet == nil ? mainPicker : sheetPicker
    }

    func startSmokeHarness(model: MusicPlayerModel) {
        print("HARNESS home task: player=\(ObjectIdentifier(model))"); fflush(stdout)
        // feat 99: the real app cold-boots to the home feed (YTM parity),
        // but the whole tour captures the player column as the 首页 tab's
        // pre-99 surface — present it before the chain's first marker so
        // every existing window keeps its pixels. Fires before
        // startIfRequested, so both the -autoSmoke chain and the
        // -autoIpadShot lane inherit the presented player.
        if ProcessInfo.processInfo.arguments.contains("-autoSmoke")
            || ProcessInfo.processInfo.arguments.contains("-autoIpadShot") {
            model.isPlayerPresented = true
        }
        TestHarness.startIfRequested(playbackRegression: { await model.runPlaybackRegression() }, presentLyrics: {
            print("HARNESS presentLyrics fired"); fflush(stdout)
            model.harnessPresentLyrics()
        }, openQueue: {
            print("HARNESS openQueue fired"); fflush(stdout)
            model.harnessOpenQueue()
        }, scrollHistory: {
            print("HARNESS scrollHistory fired"); fflush(stdout)
            model.harnessScrollToHistory()
        }, presentFullscreen: {
            print("HARNESS presentFullscreen fired"); fflush(stdout)
            isVideoFullscreen = true
        }, closeFullscreen: {
            print("HARNESS closeFullscreen fired"); fflush(stdout)
            isVideoFullscreen = false
        }, openFilteredQueue: {
            print("HARNESS openFilteredQueue fired"); fflush(stdout)
            model.harnessOpenFilteredQueue()
        }, openSearch: {
            print("HARNESS openSearch fired"); fflush(stdout)
            model.harnessOpenSearch()
        }, enqueueSearchHit: {
            print("HARNESS enqueueSearchHit fired"); fflush(stdout)
            model.harnessEnqueueSearchHit()
        }, playSearchHit: {
            print("HARNESS playSearchHit fired"); fflush(stdout)
            model.harnessPlaySearchHit()
        }, reopenSearch: {
            print("HARNESS reopenSearch fired"); fflush(stdout)
            model.harnessOpenSearch()
        }, presentComments: {
            print("HARNESS presentComments fired"); fflush(stdout)
            model.presentedSheet = .comments(model.track.bvid)
        }, quickActionProbe: {
            // 13-quickaction: 进程内模拟一次主屏快捷动作投递, 与真机
            // 长按图标同链 (deliver→notification→route→sheet)。
            print("HARNESS quickActionProbe fired"); fflush(stdout)
            QuickActionRoute.deliver("youtubemusic.search")
        }, dismissTop: { done in
            print("HARNESS dismissTop fired"); fflush(stdout)
            model.harnessDismissTop { done() }
        }, presentLibrary: {
            // 15-library: 与曲库按钮同链 (isLibraryPresented →
            // LibraryView sheet)。
            print("HARNESS presentLibrary fired"); fflush(stdout)
            model.isLibraryPresented = true
        }, restartTrack: {
            // 16-restart: 先关掉 15 留下的曲库 sheet (不然进度条被盖
            // 住), 播放头拨到 60% 再从头播放 (与行菜单同链是
            // restartTrack(), 这里进程内直调), 截图上进度条归零。
            print("HARNESS restartTrack fired"); fflush(stdout)
            model.isLibraryPresented = false
            model.seek(to: model.duration * 0.6)
            model.restartTrack()
        }, suppressVideo: {
            // 17-videotoggle: 先确保视频挂载 (开→reapply), 再关开关
            // (挂载门裁决视频流卸载), probe 打印前后硬数据——终态必须
            // 是 videoOn=false + mode=.audio + qualityLabel=nil, 截图
            // 显示音频态。
            print("HARNESS suppressVideo fired"); fflush(stdout)
            model.setVideoPlayback(true)
            let before = "videoOn=\(model.isVideoPlaybackOn) mode=\(model.mode) qualityLabel=\(model.qualityLabel ?? "nil")"
            model.setVideoPlayback(false)
            print("HARNESS videotoggle probe: before[\(before)] after[videoOn=\(model.isVideoPlaybackOn) mode=\(model.mode) qualityLabel=\(model.qualityLabel ?? "nil")]"); fflush(stdout)
            model.setVideoPlayback(true)
        }, removeHistory: {
            // 18-history-remove: 取时间戳最新一条历史 → removePlay
            // History 删单条 → probe 打印删后计数与是否还在 → 原时间戳
            // 回写还原 (recordPlay 会顺手 +1 播放计数, 走专用 restore),
            // 跨轮幂等。
            print("HARNESS removeHistory fired"); fflush(stdout)
            Task {
                let all = LocalPlayHistory.all()
                guard let newest = all.max(by: { $0.value < $1.value }) else {
                    print("HARNESS removeHistory probe: empty history, skip"); fflush(stdout)
                    return
                }
                let newestCID = model.recentParts[newest.key]
                let newestTitle = LocalPlayHistory.title(for: newest.key)
                let newestPic = LocalPlayHistory.pic(for: newest.key)
                print("HARNESS removeHistory probe: before[bvid=\(newest.key) ts=\(newest.value) count=\(all.count)]"); fflush(stdout)
                model.removePlayHistory(bvid: newest.key)
                let mid = LocalPlayHistory.all()
                print("HARNESS removeHistory probe: afterRemove[count=\(mid.count) hasBvid=\(mid.keys.contains(newest.key))]"); fflush(stdout)
                model.restorePlayHistory(bvid: newest.key, cid: newestCID, at: Date(timeIntervalSince1970: newest.value), title: newestTitle, pic: newestPic)
                print("HARNESS removeHistory probe: restored[count=\(LocalPlayHistory.all().count)]"); fflush(stdout)
            }
        }, lyricsImmersiveProbe: {
            // 22-lyrics-immersive: 沉浸歌词的净零探测——演练键种入 →
            // 歌词 sheet 呈现（onAppear 消费进沉浸态）→ probe 内自驱
            // marker（沉浸表面跨过截图窗口），ack 后键移出还原；本体
            // 在 runLyricsImmersiveProbe()（同悬崖契约）。
            print("HARNESS lyricsImmersiveProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLyricsImmersiveProbe() }
        }, recapProbe: {
            // 23-recap: 回顾 sheet 的净零探测——播放计数/历史种入
            // （bvid 从活队列解析，标题/时长随行渲染）→ 回顾 sheet
            // 呈现 → probe 内自驱 marker，ack 后两存储还原；本体在
            // runRecapProbe()（同悬崖契约）。
            print("HARNESS recapProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRecapProbe() }
        }, supermixProbe: {
            // 25-supermix: 超级混音的净零探测——like + 播放计数种入
            // (bvid 从活队列解析) → search sheet 呈现 (空 query 头部
            // 即 SupermixRow) → probe 内自驱 marker，ack 后 sheet 关
            // + like/计数还原；本体在 runSupermixProbe()（同悬崖
            // 契约）。
            print("HARNESS supermixProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSupermixProbe() }
        }, historyPageProbe: {
            // 26-history-page: 播放历史页的净零探测——按 今天/昨天/
            // 本周 分桶伪造播放时间戳（bvid 从活队列解析出标题）→
            // 曲库 sheet 呈现 → 其上的 History 页呈现（库内「播放
            // 历史」行驱动的用户路径）→ probe 内自驱 marker（种子
            // 页面跨过截图窗口），ack 后按呈现顺序关两层 + 存储净
            // 零还原；本体在 runHistoryPageProbe()（同悬崖契约，
            // 无网络腿，20s 外窗足够）。
            print("HARNESS historyPageProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryPageProbe() }
        }, searchHistoryProbe: {
            // 27-search-history: 搜索历史单条删除的净零探测——两个
            // 历史词条存入 sheet init 就读的存储 → 搜索 sheet 呈现
            // （空 query 头部即 最近搜索 行 + 行尾 ✕）→ probe 内自驱
            // marker，ack 后 sheet 关 + 词条表从保存的预态逐字还原
            // （前面的搜索步已留下真实词条）；本体在
            // runSearchHistoryProbe()（同悬崖契约，无网络腿，20s
            // 外窗足够）。
            print("HARNESS searchHistoryProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSearchHistoryProbe() }
        }, historySearchProbe: {
            // 28-history-search: 播放历史页内搜索过滤的净零探测——先
            // 按 26 同款种子铺历史（队列分桶 + 队列外孤儿快照行），
            // 再把 onAppear 就读的 query 预置上（06-queue-filter 模
            // 式，探针无法对已呈现 sheet 打字）→ 库 sheet 上叠历史页
            // （搜索框含查询词 + 扁平 结果 列表 + 分桶头消失，快照
            // 词只命中孤儿行）→ probe 内自驱 marker，ack 后按呈现顺
            // 序关两层 + 存储净零还原 + query 清位；本体在
            // runHistorySearchProbe()（同悬崖契约，无网络腿，20s
            // 外窗足够）。
            print("HARNESS historySearchProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistorySearchProbe() }
        }, colorSchemeProbe: {
            // 30-scheme: 外观切换的净零探测——存浅色前先留旧 tag，
            // @AppStorage 让已挂载根实时重着色（30 截图冻结浅色播放
            // 器面），ack 后原样写回（nil 即移除，存储净零）；本体在
            // runColorSchemeProbe()（无网络腿无导航，20s 外窗足够）。
            print("HARNESS colorSchemeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runColorSchemeProbe() }
        }, ipadPaneSeed: {
            print("HARNESS ipad pane seed fired"); fflush(stdout)
            model.harnessSeedIpadPane()
        }, playlistSelectProbe: {
            // 31-playlist-select: 歌单多选的净零探测——drill 键 +
            // harness sheet + 存储净零还原（本体在
            // runPlaylistSelectProbe()，同悬崖契约，无网络腿，20s
            // 外窗足够）。
            print("HARNESS playlistSelectProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistSelectProbe() }
        }, queueUndoProbe: {
            // 32-queue-undo: 队列移出撤销的净零探测——ipadPaneSeed 种
            // 5 行免挂流队列 + 队列 sheet + removeQueue 武装撤销 pill，
            // ack 后 undoQueueChange 插回原位还原（本体在
            // runQueueUndoProbe()，同悬崖契约，无网络腿，20s 外窗
            // 覆盖 marker→截图→ack→撤销整段）。
            print("HARNESS queueUndoProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueUndoProbe() }
        }, gravityProbe: {
            // 49-video-gravity: 画面比例的净零探测——先等 38 的 ack
            // 串行化，走 model 的持久化 setter（本特性本体）把 fill
            // 裁切填充写进 UserDefaults + 拉起全屏 cover（截图冻结
            // 画面 裁切填充 chip + 满铺画面，与默认 fit 的黑边成像素
            // 对照），ack 后同 setter 回 fit 关全屏还原（本体在
            // runVideoGravityProbe()，同悬崖契约，无网络腿）。
            print("HARNESS videoGravityProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runVideoGravityProbe() }
        }, backdropProbe: {
            // 50-backdrop: 封面主色渐变的净零探测——先等 49 的 ack
            // 串行化，走 model 的持久化 setter（本特性本体）把饱和橙
            // #ff6633 写进 UserDefaults 驱动 player column 的背景
            // 渐变层（截图冻结整列铺满主色，与品牌栗色的默认形态成
            // 像素对照；无演示栈改动，落在 16-18 同族的裸前景契约
            // 上），ack 后同 setter 回空串还原种子（本体在
            // runBackdropProbe()，同悬崖契约，无网络腿）。
            print("HARNESS backdropProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBackdropProbe() }
        }, abLoopProbe: {
            // 51-abloop: A-B 段落循环的净零探测——先等 50 的 ack 串行
            // 化，走 model 的 setter（本特性本体）按 chip 的真实两步
            // 路径武装 A=0.25 → B=0.75，拉起全屏 cover（截图冻结武装
            // 态的 A-B chip：白底黑字读 A-B 25-75%，与 画面 chip 并排
            // 成像素对照；tick 门本体由 core 纯函数钉住；会话态不落
            // 盘），ack 后 clearABLoop 关全屏还原（本体在
            // runABLoopProbe()，同悬崖契约，无网络腿）。
            print("HARNESS abLoopProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runABLoopProbe() }
        }, clearPlayedProbe: {
            // 52-clear-played: 清除已播的净零探测——先等 51 的 ack 串行
            // 化，快照队列预态（Any? 不重定型），种 5 行游标停 2，走
            // model 的 clearPlayed()（本特性本体）裁掉已播前缀，拉起
            // 队列 sheet（截图冻结裁后 3 行 + toolbar 新 清除已播
            // 按钮，与 04-queue 的单行队列成像素对照；裁剪数学由 core
            // 纯函数钉住），ack 后关 sheet 回写预态还原（本体在
            // runClearPlayedProbe()，同悬崖契约，无网络腿）。
            print("HARNESS clearPlayedProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runClearPlayedProbe() }
        }, bufferedBarProbe: {
            // 53-buffered-bar: 进度条缓冲段的净零探测——先等 52 的 ack
            // 串行化，armed 0.62 缓冲宽度通道后拉起全屏 cover 截图冻
            // 结进度条新缓冲段，ack 后关全屏回写还原（本体在
            // runBufferedBarProbe()，同悬崖契约，无网络腿——47819551512
            // 轮真挂流生产链在 CI CDN 掷骰失败，失败面污染了 55/56/57
            // 三个后续窗口，改走 harnessShowSampleHead 的免挂流契约：
            // 展示态镜像，算术归 core 钉测）。
            print("HARNESS bufferedBarProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBufferedBarProbe() }
        }, nerdStatsProbe: {
            // 56-nerdstats: 诊断 sheet 的净零探测——先等 55 的 ack 串行
            // 化, 拉起播放诊断 sheet（菜单项本体的 sheet, 无网络腿）,
            // 截图冻结等宽诊断行, ack 后关 sheet 还原（本体在
            // runNerdStatsProbe(), 同悬崖契约）。
            print("HARNESS nerdStatsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runNerdStatsProbe() }
        }, subtitleProbe: {
            // 57-captions: CC 字幕的净零探测——先等 56 的 ack 串行化,
            // 错峰 1.5s 等 56 的 sheet 还原窗收净, 置位字幕开关（模型
            // setter 持久化通道）+ 种 ASCII 字幕行（样例存档真实 CC
            // 清单为空, 无网络腿）, 拉起全屏 cover 截图冻结底部黑衬
            // 字幕行, ack 后清种子还原（本体在 runSubtitleProbe(), 同
            // 悬崖契约）; finishSmoke 单点兜底移到本 probe 的自身完成
            // 路径（dfef762）。
            print("HARNESS subtitleProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSubtitleProbe() }
        }, librarySelectProbe: {
            // 60-library-multiselect: 曲库多选的净零探测——先等 57 的
            // ack 串行化, 快照队列预态后种 5 行免挂流队列 (playing=2),
            // 拉起曲库 sheet, drill 旗让 onAppear 直接进多选并勾前两行
            // （截图冻结勾圈+批量 pills, 无网络腿）, ack 后
            // removeQueueIndices 移出 {0,1} 并还原预态（本体在
            // runLibrarySelectProbe(), 同悬崖契约）; finishSmoke 单点
            // 兜底从 57 移交到本 probe 的自身完成路径（dfef762）。
            print("HARNESS librarySelectProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLibrarySelectProbe() }
        }, multiselectDownloadProbe: {
            // 61-multiselect-download: 批量下载的净零探测——先等 60 的
            // ack 串行化, 复用 60 的 drill 种子 (5 行免挂流队列 playing=2,
            // 曲库 sheet 直入多选勾前两行), marker 冻结三 pills 后
            // downloadSelected 走漏斗: cid=0 行在 pending 表之前短路,
            // 断言 pendingDownloadCount 0->0 (零网络腿) + toast 入 note
            // 链; finishSmoke 单点兜底从 60 移交到本 probe 的自身完成
            // 路径（dfef762 契约）。本体在 runMultiselectDownloadProbe()。
            print("HARNESS multiselectDownloadProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMultiselectDownloadProbe() }
        }, shuffleAllProbe: {
            // 62-shuffle-all: 曲库全部随机播放的净零...真流探测——先等
            // 61 的 restored marker 串行化 (双门契约), 种 6 行真实 cid
            // 队列, 曲库 sheet 冻结「随机播放全部」按钮, ack 后
            // playLibraryShuffled 走真挂载 (真实 cid = 03-lyrics 同一
            // 挂载路由, 失败连跳不复现), 断言 queueIndex 0 + 行集合守恒
            // + roll 推进落 note 链; finishSmoke 单点兜底从 61 移交
            // 到本 probe 的自身完成路径（dfef762 契约）。本体在
            // runShuffleAllProbe()。
            print("HARNESS shuffleAllProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runShuffleAllProbe() }
        }, dedupeProbe: {
            // 63-dedupe: 队列去重的净零探测——等 62 的 restored marker
            // 串行化 (双门契约), 种 6 行免挂流队列 (row2 复用 row0 的
            // bvid, 唯一一处重复), 开队列 sheet 冻结「去重」按钮, ack
            // 后走 model 漏斗 deduplicateQueue (plan→removeQueueIndices,
            // 零网络腿), 断言 count-1 + 游标不动 + bvid 无重复落 note
            // 链; finishSmoke 单点兜底从 62 移交到本 probe 的自身完成
            // 路径（dfef762 契约）。本体在 runDedupeProbe()。
            print("HARNESS dedupeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDedupeProbe() }
        }, favImportProbe: {
            print("HARNESS favImportProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFavImportProbe() }
        }, likedProbe: {
            // 66-liked-page: 喜欢的歌曲集合页的净零探测——等 65 的 restored
            // marker 串行化 (双门契约), harnessClearLikes 清跨 launch 残留
            // 后种 3 行真 cid 免挂流队列, 逐条 toggleLike 留痕 (镜像 3 行 +
            // 存储序最新优先 + 标题快照, 零网络腿), 开曲库 sheet 再叠
            // LikedSongsPage 冻结集合页 marker, ack 后 playLikedSongs 走
            // 真挂载 (真 cid = 03-lyrics 同一挂载路由, like 序重排接管 +
            // queueIndex 0) + 移出/收回往返断言存储序重排镜像同步; 清 likes
            // + 快照还原 + finishSmoke 单点兜底从 65 移交到本 probe 的自身
            // 完成路径 (dfef762 契约)。本体在 runLikedProbe()。
            print("HARNESS likedProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLikedProbe() }
        }, coverProbe: {
            // 68-cover: 歌单自定义封面的净零探测——等 67 的 restored marker
            // 串行化 (双门契约), harnessClearPlaylistCovers 清跨 launch 残留
            // 后建 probe 歌单, 行菜单同款 setPlaylistCover 路径留痕 (镜像
            // 1 行 + file:// fixture 加载到 hero 的 PlaylistCover, 零网络
            // 腿), detail harness sheet 冻结 92pt 封面 marker, ack 后空值
            // 净零清除 + 删 probe 歌单; finishSmoke 单点兜底从 67 移交到
            // 本 probe 的自身完成路径 (dfef762 契约)。本体在 runCoverProbe()。
            print("HARNESS coverProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCoverProbe() }
        }, mergeProbe: {
            // 69-merge: 歌单合并的净零探测——等 68 的 restored marker 串行
            // 化 (双门契约), 删跨 launch 残留 probe 歌单后种 3 行真 cid 免
            // 挂流队列, LocalPlaylistStore 建两个 probe 歌单 (目标 2 行 +
            // 源 2 行带 1 重叠, 合并语义的钉测在 core), mergePlaylist 走
            // sheet 同款模型包装 (+1 join + 源摘除 + 镜像刷新, 零网络腿),
            // detail harness sheet 冻结合并后 3 行 marker; ack 后删两个
            // probe 歌单 + 快照还原; restored marker + finishSmoke 单点
            // 兜底从 68 移交到本 probe 的自身完成路径 (dfef762 契约)。
            // 本体在 runMergeProbe()。
            print("HARNESS mergeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMergeProbe() }
        }, pinProbe: {
            // 70-pin: 歌单置顶的净零探测——等 69 的 restored marker 串行
            // 化 (双门契约), 删跨 launch 残留 probe 歌单+显式摘残留 pin 后
            // 种 3 行真 cid 免挂流队列, LocalPlaylistStore 建 probe 置顶/
            // probe 电台两歌单 (置顶按码点序本在电台之后, 钉上即反转), 走
            // 行菜单同款 togglePlaylistPin 包装 (镜像刷新), 开队列 sheet
            // 底部爬到末节物化 歌单 区冻 70-pin marker (钉行领衔+徽标);
            // ack 后同包装取消置顶冻 70-unpin (顺序还原); 再 ack 后关
            // sheet+删两 probe 歌单+快照还原, restored marker + finishSmoke
            // 单点兜底从 69 移交到本 probe 的自身完成路径 (dfef762 契约)。
            // 本体在 runPinProbe()。
            print("HARNESS pinProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPinProbe() }
        }, queueSelectProbe: {
            // 72-select: 队列多选批量收藏探测——等 70 的 restored marker
            // 串行化 (双门契约), 种 3 行真 cid 免挂流队列, 第二行走行菜单
            // toggleLike 预藏 (UI 同路径), 开 harnessQueueSelectDrill 后
            // 唤起队列 sheet——drill 直落双勾多选态, 批量 pills + 勾选圈
            // 冻 72-select; ack 后走 likeQueueBvids (收藏 pill 同一漏斗),
            // note 报 liked +2 only (只加不减实证: 预藏行被计划剔除),
            // 退款 delta 后 restore 归还计数/历史/队列与镜像冻
            // 72-unselect; finishSmoke 单点兜底从 70 移交到本 probe 的
            // 自身完成路径 (dfef762 契约)。
            // 本体在 runQueueSelectProbe()。
            print("HARNESS queueSelectProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueSelectProbe() }
        }, doubleTapProbe: {
            // 73-dtap: 双击封面点赞净零探测——等 72 的 restored marker 串
            // 行化 (双门契约), 种 3 行真 cid 免挂流队列, harnessRestoreQueue
            // 同步展示第 0 行 (不落 play 路径), 播放基座页的 thumb chip 空
            // 心态冻 73-dtap; ack 后 doubleTapLike 走 artwork 双击手势的
            // 同一漏斗, 填充黄 thumb 冻 73-dtap-liked (只加不减实证);
            // 退款 + 残留回灌 + 快照还原冻 73-dtap-restored; finishSmoke
            // 单点兜底移交到 74 (dfef762 契约)。本体在 runDoubleTapProbe()。
            print("HARNESS doubleTapProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDoubleTapProbe() }
        }, m3uProbe: {
            // 74-m3u: m3u 歌单互通导出探测——等 73 的 restored marker
            // 串行化 (双门契约), LocalPlaylistStore 种 2 行歌单,
            // harnessRefreshPlaylists 后开缓存管理 sheet (歌单备份
            // section 列出 .m3u 导出行), 导出字节与纯函数
            // PlaybackState.playlistM3U 渲染逐字节比对 (E2E 往返跨
            // core 纯函数) 冻 74-m3u; teardown 删探针歌单 + 队列还原
            // 冻 74-m3u-restored; finishSmoke 单点兜底从 73 移交到本
            // probe 的自身完成路径 (dfef762 契约)。本体在 runM3UProbe()。
            print("HARNESS m3uProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runM3UProbe() }
        }, m3uImportProbe: {
            // 75-m3u-import: m3u 歌单导入探测——等 74 的 restored marker
            // 串行化 (双门契约), 手拼 m3u 文本 (2 队列行+1 重复+1 异库)
            // 喂 importM3U (视图导入行的同一模型漏斗, 选择器不可驱动),
            // 断言 matched/skipped/joined 与 #PLAYLIST 名优先, 开缓存
            // sheet 冻 75-m3u-import; ack 后导出文本经 m3uTrackKeys 回扫
            // 得同序 bvid (E2E 往返); teardown 删歌单 + 队列还原,
            // finishSmoke 单点兜底从 74 移交到本 probe 的自身完成路径
            // (dfef762 契约)。本体在 runM3UImportProbe()。
            print("HARNESS m3uImportProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runM3UImportProbe() }
        }, favSyncProbe: {
            print("HARNESS favSyncProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFavSyncProbe() }
        }, multiSaveProbe: {
            // 79-multi-save: the multiselect 加入歌单 window - waits for
            // 78's restored marker (two-gate contract), seeds the 3-row
            // liked queue (BVlike0-2, no mount leg), deletes any probe
            // playlist residue, drives addIndicesToPlaylist twice
            // (added=3 in queue order, then the same call idempotent +0)
            // and freezes 79-multi-save over the queue sheet's batch
            // pills (72's drill contract, the new 加入歌单 pill in the
            // row). Teardown closes the sheet, deletes the probe playlist
            // and restores the queue; finishSmoke's single finalizer
            // moved here from 78 (dfef762 contract). Body in
            // runMultiSaveProbe().
            print("HARNESS multiSaveProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMultiSaveProbe() }
        }, playlistGroupsProbe: {
            // 80-playlist-groups: the playlist-grouping window - waits for
            // 79's restored marker (two-gate contract), seeds the 3-row
            // liked queue (BVlike0-2, no mount leg), deletes any probe
            // list/binding residue, builds gA/gB/solo (1 row each), groups
            // gA+gB into probe 80 rock (names/mirror pinned), scrolls the
            // queue sheet's List to the bottom and freezes
            // 80-playlist-groups over the group block; the move leg then
            // reassigns gB into probe 80 jazz for the 80-groups-move
            // capture. Teardown closes the sheet, deletes the probe lists
            // and restores the queue; finishSmoke's single finalizer moved
            // to 81 (dfef762 contract). Body in
            // runPlaylistGroupsProbe().
            print("HARNESS playlistGroupsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistGroupsProbe() }
        }, groupPlaybackProbe: {
            // 81-group-playback: the group-playback window - waits for
            // 80's restored marker (two-gate contract), seeds the 3-row
            // liked queue (BVlike0-2, no mount leg), deletes any probe
            // list/binding residue, builds gA/gB (1 row each), groups
            // both into probe 81 rock, then plays the group for real —
            // the takeover flattens the members in page order and starts
            // at row 0 — and freezes 81-group-playback over the queue
            // sheet (62's real-mount precedent); the append leg
            // re-appends the same group for the 81-group-append capture.
            // Teardown closes the sheet, deletes the probe lists and
            // restores the queue; finishSmoke's single finalizer moved
            // to 82 (dfef762 contract). Body in
            // runGroupPlaybackProbe().
            print("HARNESS groupPlaybackProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupPlaybackProbe() }
        }, groupRenameProbe: {
            // 82-group-rename/82-group-merge: the group-rename window —
            // waits for 81's restored marker (two-gate contract), seeds
            // the 3-row liked queue (BVlike0-2, no mount leg), deletes
            // any probe list/binding residue, builds gA/gB (1 row each)
            // grouped into probe 82 rock/jazz, then presents the queue
            // sheet and crawls the 歌单 tail for the 82-group-rename
            // capture; the merge leg renames pop onto jazz for the
            // 82-group-merge capture. Teardown closes the sheet, deletes
            // the probe lists and restores the queue; finishSmoke's
            // single finalizer moved here from 81 (dfef762 contract).
            // Body in runGroupRenameProbe().
            print("HARNESS groupRenameProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupRenameProbe() }
        }, groupCollapseProbe: {
            // 83-group-collapse/83-group-expand: the group-collapse
            // window — waits for 82's restored marker (two-gate
            // contract), seeds the 3-row liked queue (BVlike0-2, no
            // mount leg), deletes any probe list/binding/collapsed-set
            // residue, builds gA/gB (1 row each) grouped into
            // probe 83 rock/jazz, then presents the queue sheet and
            // crawls the 歌单 tail for the 83-group-collapse capture;
            // the unfold leg restores rock's rows for the
            // 83-group-expand capture. Teardown closes the sheet,
            // deletes the probe lists and restores the queue;
            // finishSmoke's single finalizer moved here from 82
            // (dfef762 contract). Body in runGroupCollapseProbe().
            print("HARNESS groupCollapseProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupCollapseProbe() }
        }, groupReorderProbe: {
            // 84-group-reorder/84-group-reorder-back: the group-reorder
            // window — waits for 83's restored marker (two-gate
            // contract), seeds the 3-row liked queue (BVlike0-2, no
            // mount leg), deletes any probe list/binding/order/collapsed
            // residue, builds gA/gB (1 row each) grouped into probe 84
            // rock/jazz, then presents the queue sheet and crawls the
            // 歌单 tail for the 84-group-reorder capture; the move-down
            // leg restores the default arrangement for the
            // 84-group-reorder-back capture. Teardown closes the sheet,
            // deletes the probe lists and restores the queue;
            // finishSmoke's single finalizer moved on to 85
            // (dfef762 contract). Body in runGroupReorderProbe().
            print("HARNESS groupReorderProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupReorderProbe() }
        }, descriptionProbe: {
            // 85-description/85-description-edit: the description
            // window — waits for 84's restored marker (two-gate
            // contract), seeds the 3-row liked queue (BVlike0-2, no
            // mount leg), deletes any probe list residue, builds
            // probe 85 (1 row) and writes its description through the
            // model, then presents the detail sheet for the
            // 85-description capture (hero text under the name); the
            // re-present leg arms the description drill so onAppear
            // raises the 编辑描述 alert pre-filled from the store for
            // the 85-description-edit capture. Teardown closes the
            // sheet (the alert dies with it), deletes the probe list
            // (the description dies with it) and restores the queue;
            // finishSmoke's single finalizer moved here from 84
            // (dfef762 contract). Body in runDescriptionProbe().
            print("HARNESS descriptionProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDescriptionProbe() }
        }, brightnessProbe: {
            // 86-brightness/86-brightness-end: the brightness-drag
            // window — waits for 85's restored marker (two-gate
            // contract), seeds the 3-row liked queue (no mount leg),
            // drives one qualifying half-height stroke through the
            // model (the same call the view's onChanged makes) so the
            // leading indicator rides player.isBrightnessAdjusting for
            // the 86-brightness capture; the release leg drops it for
            // the 86-brightness-end capture. Teardown restores the
            // screen brightness (simulator brightness is not
            // persistent) and the queue; the single finalizer moved on
            // to 87 (dfef762 contract). Body in runBrightnessProbe().
            print("HARNESS brightnessProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBrightnessProbe() }
        }, volumeProbe: {
            // 87-volume/87-volume-end: the volume-drag window — waits
            // for 86's restored marker (two-gate contract), seeds the
            // 3-row liked queue (no mount leg), drives one qualifying
            // half-height stroke through the model (the same call the
            // view's onChanged makes) so the trailing indicator rides
            // player.isVolumeAdjusting for the 87-volume capture; the
            // release leg drops it for the 87-volume-end capture.
            // Teardown restores the user volume (the anchor is the
            // drag-start volume) and the queue; finishSmoke's single
            // finalizer moved here from 86 (dfef762 contract). Body in
            // runVolumeProbe().
            print("HARNESS volumeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runVolumeProbe() }
        }, zoomProbe: {
            // 88-zoom/88-zoom-end: the pinch-zoom window — waits for 87's
            // restored marker (two-gate contract), flips to video mode
            // (the pinch only ignites there; the direct mode write has no
            // seek/rate side effects, unlike toggleMode), seeds the 3-row
            // liked queue (no mount leg), then drives one 2.0 magnify
            // stroke through the model (the same call the view's gesture
            // makes) so the stage scaleEffect rides player.videoZoom and
            // the top-center indicator rides player.isVideoZooming for
            // the 88-zoom capture. The release leg drops the indicator
            // while zoom persists past the fingers (Bilibili semantics)
            // for the 88-zoom-end capture. Teardown restores the mode
            // (the audio didSet folds zoom to 1.0 — the fold-back is the
            // cleanup gate) and the queue; the single finalizer moved on
            // to 89 (dfef762 contract). Body in runZoomProbe().
            print("HARNESS zoomProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runZoomProbe() }
        }, scrubProbe: {
            print("HARNESS scrubProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runScrubProbe() }
        }, widgetProbe: {
            // 93-widget: the widget command window — waits for 92's
            // restored marker (two-gate contract), then drives the
            // WidgetCommand.parse → applyWidgetCommand chain the same way
            // onOpenURL does: asserts each parsed command in the note
            // chain, executes .openQueue (the queue sheet pops — the
            // widget button's own surface), closes it and finishes the
            // chain (dfef762 contract). Free-streaming contract: the
            // queue and player state stay untouched (82 rename
            // precedent). Body in runWidgetProbe().
            print("HARNESS widgetProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runWidgetProbe() }
        }, linkProbe: {
            // 94-link: the share-link window — waits for 93's restored
            // marker (two-gate contract), then drives the
            // WidgetCommand.parse track-host leg and TrackLink.url in the
            // note chain, and executes copyTrackLink (the pasteboard
            // round-trip assert is the evidence, the 链接已复制 toast is
            // the surface). Free-streaming contract: queue and player
            // state stay untouched (82 rename precedent). Body in
            // runLinkProbe().
            print("HARNESS linkProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLinkProbe() }
        }, remainProbe: {
            // 96-remain: the remaining-line window — waits for 92's
            // restored marker (two-gate contract), then drives the
            // queueRemainder shapes in the note chain, seeds the 5-row
            // free-streaming queue (1 playing + 4 following, 32's
            // harnessSeedIpadPane precedent) and presents the queue sheet
            // (the remaining line is the surface). Restores the seed
            // queue (the single finalizer moved on from 92, dfef762
            // contract). Body in runRemainProbe().
            print("HARNESS remainProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRemainProbe() }
        }, tsProbe: {
            // 97-ts: the timestamped-link window — waits for 96's
            // restored marker (two-gate contract), then drives the
            // TrackLink.timeStamped shapes in the note chain and
            // copyTrackLink clipboard assertions
            // (free-streaming: no stream mount, no queue state, the
            // clipboard is OS-transient). Restores nothing — 94's
            // contract. Body in runTsProbe().
            print("HARNESS tsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runTsProbe() }
        }, dedupPlaylistProbe: {
            // 98-dedup: the playlist-dedup window — waits for 97's
            // restored marker (two-gate contract), then seeds a probe
            // playlist with duplicate rows and drives the model wrapper
            // deduplicatePlaylist (store deduplicate, first occurrence
            // wins) with removal-count + mirror-order hard assertions,
            // freezing the harness detail sheet over the deduped rows
            // (free-streaming: no stream mount, no queue/playback
            // state, 82 rename precedent). Body in
            // runDedupPlaylistProbe().
            print("HARNESS dedupPlaylistProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDedupPlaylistProbe() }
        }, homeFeedProbe: {
            // 99-homefeed: the home-feed window — waits for 98's
            // restored marker (two-gate contract), then flips the
            // presentation flag down to freeze the YTM feed surface
            // (快乐开始 tiles + shelves + mini bar over the home tab,
            // leg A), hops to the search tab and drives the mini-bar
            // round trip back to the player column (leg B — the note
            // chain records both legs from the restored player, the
            // feed capture's pixels are the surface evidence).
            // Presentation-only: no queue or playback state (82 rename
            // precedent). Body in runHomeFeedProbe().
            print("HARNESS homeFeedProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHomeFeedProbe() }
        }, commentLikeProbe: {
            // 101-comment-like: the comments sheet's like button window —
            // waits for 100's restored marker (two-gate contract), flips
            // harnessCommentsSeeded so load(.first) skips the network and
            // shows the seed rows, presents the comments sheet and fires
            // the first visible row's like through TestHarness
            // .commentLikeTrigger: CI has no SESSDATA, so the not-logged-in
            // guard shows the inline hint synchronously and reports back —
            // net-zero, no API leg. The second seed row carries action=1,
            // putting the already-liked fill (thumb.fill + count) on the
            // same capture. Teardown closes the sheet and clears the seed
            // + registry; finishSmoke's single finalizer moved on from 100
            // to 102. Body in runCommentLikeProbe().
            print("HARNESS commentLikeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCommentLikeProbe() }
        }, commentPostProbe: {
            // 103-comment-post: the comment composer's send window —
            // waits for 102's restored marker (two-gate contract), flips
            // harnessCommentsSeeded and presents the comments sheet (101
            // shape), then prefills the draft through
            // TestHarness.commentPostTrigger and fires the real send
            // path: CI has no SESSDATA, so send's not-logged-in branch
            // shows the composer hint and reports back synchronously —
            // net-zero, no API leg. Teardown closes the sheet and clears
            // the seed + registry; finishSmoke's single finalizer moved on
            // from here to 104. Body in runCommentPostProbe().
            print("HARNESS commentPostProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCommentPostProbe() }
        }, followUpProbe: {
            // 106-follow-up (feat 106 关注 UP主): the space-videos follow
            // header window — waits for 103's restored marker (two-gate
            // contract), seeds the test-only mid and presents the
            // space-videos sheet directly (no resolve network leg), then
            // the header's registered followUpTrigger fires the real
            // follow path: CI has no SESSDATA, so submitFollow's
            // not-logged-in branch shows the inline hint and reports back
            // synchronously — net-zero, no follow API leg. Teardown
            // closes the sheet and clears the registry; finishSmoke's
            // single finalizer has since moved on down the chain (it
            // arrived here from 103) — done.txt is the chain tail's own
            // completion path. Body in runFollowUpProbe().
            print("HARNESS followUpProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFollowUpProbe() }
        }, queueSortProbe: {
            // 108-queue-sort (feat 108 队列自动排序): the queue sheet's
            // Sort by window — waits for 106's restored marker (two-gate
            // contract), snapshots the pre-state (52's snapshot pair),
            // seeds the 5-row free-stream queue (32 precedent) and fires
            // sortQueue(by: .title): rows re-order codepoint-wise and the
            // playing cursor migrates with them (the playing row lands
            // last); the note chain pins the playback order and index.
            // Restore writes the snapshot back and closes the sheet
            // net-zero; the single finalizer moved on to 110 (its
            // done.txt write is 110's own completion path). Body in
            // runQueueSortProbe().
            print("HARNESS queueSortProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueSortProbe() }
        }, historyBucketProbe: {
            // 110-history-bucket: 历史页粒度切换 (日/周/月聚合) 尾窗,
            // 26-history-page 的免挂流种子/还原契约 + 双拍 (day → week)。
            print("HARNESS historyBucketProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryBucketProbe() }
        }, favFolderPickerProbe: {
            // 111-fav-folder-picker (feat 111 账号收藏夹 picker) 尾窗:
            // 曲库 sheet → 绑定收藏夹 → picker sheet 的三层呈现双拍,
            // CI 无 SESSDATA 走 needLogin 提示面 (零网络腿), 净零还原。
            print("HARNESS favFolderPickerProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFavFolderPickerProbe() }
        }, accountProbe: {
            // 112-account (feat 112 账号页) 尾窗: 播放设置显示区入口 + 独立
            // sheet 呈现, CI 无 SESSDATA 走「未登录」降级面 (nav 网络腿,
            // 失败/挑战也是确定表面), 还原关 sheet 净零。
            print("HARNESS accountProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runAccountProbe() }
        }, shortcutSourceProbe: {
            // 113-shortcut-source (feat 113 快捷指令参数化播放) 尾窗: 桥
            // 路由的降级面双拍 (unknown source / missing playlist), 桥键
            // 消费即清, 无种子无存储改动, 净零还原。
            print("HARNESS shortcutSourceProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runShortcutSourceProbe() }
        }, playlistSuggestionProbe: {
            // 130-playlist-suggestion (feat 130 歌单推荐补全) 尾窗: 详情
            // sheet 尾部「猜你想加入」shelf 三拍 (呈现/逐行入单/全部加入),
            // 建议行走 harnessSetPlaylistSuggestions 直注 (免挂流), 入单
            // 走 store 追加零网络, 净零还原 (probe 单随拍随删)。
            print("HARNESS playlistSuggestionProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistSuggestionProbe() }
        }, searchDurationProbe: {
            // 133-search-duration (feat 133 搜索时长筛选) 尾窗: harness
            // 种子自驱双拍 (06-queue-filter 模式) — 全部时长缺省拍 +
            // 10分钟内带参拍, chips 激活态+行数经 harnessSearchResults
            // 侧门走 note 链, 净零还原; finishSmoke 终局自 130 移交。
            print("HARNESS searchDurationProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSearchDurationProbe() }
        }, searchRegionProbe: {
            // 135-search-region (feat 135 音乐区分区榜) 尾窗: harness
            // 种子自驱 (06-queue-filter 模式) — ranking/region 免签可达
            // 但 gaia 对该端点族形状未证 ("空成功"先例), 拍1 经
            // harnessRegionRankRows 侧门直注三行合成行, 验 seed 掀面
            // (probe 够不到视图本地 @State chip, 消费点 onAppear 直接翻
            // chartShowsRegion) + 行渲染 + 一次性消费, 净零还原;
            // finishSmoke 终局自 133 移交。
            print("HARNESS searchRegionProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSearchRegionProbe() }
        }, seasonSaveProbe: {
            // 136-season-save (feat 136 合集存为歌单) 尾窗: 135 移交链尾
            // 后走双拍——拍1 挂 .season sheet (合成三集, 走真实呈现链拍
            // 「存为歌单」按钮与集行), 拍2 用视图同款 createPlaylist 落表
            // (uniqueName 复算防撞名) 挂 .playlist sheet 拍新歌单全行,
            // 还原 deletePlaylist 净零; 本体纯 LocalPlaylistStore 域,
            // 无网络腿; finishSmoke 终局自 135 移交。
            print("HARNESS seasonSaveProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSeasonSaveProbe() }
        }, seasonSectionProbe: {
            // 137-season-section (feat 137 合集分节导航) 尾窗: 136 移交
            // 链尾后走单拍——双分节合成 BiliSeason (正片两集+花絮一集)
            // 挂 .season sheet, ≥2 非空分节切分节形态 (分节名 header 拆
            // List Section), 还原清 sheet 净零; 本体无网络腿; finishSmoke
            // 终局自 136 移交。
            print("HARNESS seasonSectionProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSeasonSectionProbe() }
        }, seasonShelfProbe: {
            // 138-space-shelf (feat 138 UP主合集货架) 尾窗: 137 移交链尾
            // 后走双拍——拍1 harnessSpaceSeasons 侧门直注两行合成货架,
            // seasonShelfTrigger 走真点开路径 (presentSeason) 拍 sheet;
            // 拍2 harnessSpaceSeason 直注单季走同一条 presentSeason 链
            // (点开必达, 免 seasons_list 网络腿); 还原清 sheet+种子净零;
            // finishSmoke 终局自 137 移交。
            print("HARNESS seasonShelfProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSeasonShelfProbe() }
        }, tagsProbe: {
            // 143-tags (feat 143 话题标签) 尾窗: 142 移交链尾后走单拍——
            // harnessSetArchiveDetailJSON 直注在播曲详情快照 (零网络腿),
            // 详情卡话题 chips 成稳定截图表面; done.txt 终局移交 143。
            print("HARNESS tagsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runTagsProbe() }
        }, descProbe: {
            // 145-desc-stamps (feat 145 简介时间戳) 尾窗: 144 移交链尾后走
            // 单拍——harnessSetArchiveDetailJSON 直注在播曲详情快照 (零网络腿),
            // 详情卡简介行时间戳染色成稳定截图表面。
            print("HARNESS descProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDescProbe() }
        }, voiceSearchProbe: {
            // 147-voice-search (feat 147 语音搜索) 尾窗: 145 移交链尾后走
            // 单拍——harnessVoiceTranscript 种子带首尾空白+句号, probe 经
            // 视图注册的 mic 触发闭包直进生产按钮路径 (106 同构, 零 UI 自动
            // 化), cleanup→真搜索→结果行三件同框; done.txt 终局移交 147。
            print("HARNESS voiceSearchProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runVoiceSearchProbe() }
        }, cacheQuotaProbe: {
            // 149-cache-quota (feat 149 缓存配额) 尾窗: 148 移交链尾后走
            // 单拍——CacheView 配额 Picker 空列表照渲染 (免挂流契约, 零网
            // 络腿), 缺省档 200 MB 先拍, setCacheQuota 换 1 GB 拍选后档位
            // (didSet 持久化+enforceQuota), 还原清 store 关 sheet; done.txt
            // 终局移交 149。
            print("HARNESS cacheQuotaProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCacheQuotaProbe() }
        }, offsiteBVProbe: {
            // 151-offsite-bv (feat 151 站外 BV 直达) 尾窗: 149 移交链尾后
            // 走单拍——零视图改动, harnessSearchQuery 种子走 MusicSearchView
            // onAppear 既有消费契约 (133 同构) 驱动 BV 分支; 页表注入侧门
            // 免网络腿, 真实 bvid+cid 挂载必成; done.txt 单点终局承接。
            print("HARNESS offsiteBVProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runOffsiteBVProbe() }
        }, shortCodeProbe: {
            // 152-short-code (feat 152 b23.tv 短码直达) 尾窗: 151 移交链
            // 尾后走单拍——零视图改动, 短码种子 "https://b23.tv/fZcXWbF"
            // 走 MusicSearchView onAppear 既有消费契约 (151 同构) 驱动
            // 短码分支; 重定向+页表双侧门免网络腿, 真 bvid+cid 挂载必成;
            // done.txt 单点终局承接。
            print("HARNESS shortCodeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runShortCodeProbe() }
        }, downloadQualityProbe: {
            // 154-download-quality (feat 154 Download quality) 尾窗: 153
            // 移交链尾后走双拍——CacheView 下载音质 Picker 同 149 配额
            // 面 (isCacheManagerPresented 呈现, 免挂流契约零网络腿);
            // 首拍缺省 nil, 选档拍 30216 固定档 (Picker 镜像重渲染走模
            // 型存储属性); done.txt 单点终局承接。
            print("HARNESS downloadQualityProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDownloadQualityProbe() }
        }, skipSilenceProbe: {
            // 155-skip-silence (feat 155 跳过静音) 尾窗: 154 移交链尾后走
            // 双拍——设置 sheet Toggle 面 (响度开关同位) + 抽出门体直驱
            // (种子窗 [0,5]+位置 0→target 5.25, 免挂流契约零网络腿);
            // done.txt 单点终局承接。
            print("HARNESS skipSilenceProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSkipSilenceProbe() }
        }, bestMatchProbe: {
            // 156-best-match (feat 156 搜索最佳匹配置顶卡) 尾窗: 155 移交
            // 链尾后走双拍——搜索 sheet 侧门直注三行免网络腿 (卡面截图,
            // 置顶卡行排列表中间验评分挑出) + topCard 纯函数种子直驱
            // note (评分面); done.txt 单点终局移交 159。
            print("HARNESS bestMatchProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBestMatchProbe() }
        }, seasonProbe: {
            // 159-season-detail (feat 159 合集详情页动作对齐) 尾窗: 156 移交
            // 链尾后走双拍——合集 sheet 面 (harnessSpaceSeason 侧门直注合成
            // 整季, 完成键+溢出菜单同位冻结) + AppDeepLink.season 生成→
            // parse→dispatch 全链重呈现 (深链腿同走 harnessSpaceSeason 侧门
            // 免 view 网络腿); done.txt 单点终局移交 161。
            print("HARNESS seasonProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSeasonProbe() }
        }, polishProbe: {
            // 161-polish (feat 161 打磨) 尾窗: 159 移交链尾后走双拍——
            // 播放页 repeat-one 队尾 canSkipForward 解锁面 (manualSkipAdvance
            // 门, .off 对照钉, 免挂流零 play) + .related 失败脸 (harness
            // 侧门 behavior fail 零网络, 人话文案+重试按钮同位冻结);
            // done.txt 单点终局承接。
            print("HARNESS polishProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPolishProbe() }
        }, aboutZoomProbe: {
            // 163-about-zoom (feat 163 片5) 尾窗: 161 移交链尾后走双拍——
            // 关于 sheet 面 (播放设置入口同一路径, 独立 sheet 旗) + 封面
            // 放大 viewer (单拍手势置的同一 model 旗, 全屏黑底 artwork);
            // done.txt 单点终局承接。
            print("HARNESS aboutZoomProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runAboutZoomProbe() }
        }, statsProbe: {
            // 164-library-stats (feat 164) 尾窗: 163 移交链尾后走双拍——
            // 统计页 hero 三卡 + 艺人榜 + 四行异 bvid 榜; 种子走
            // harnessSeedStatsQueue (免挂流零 play), 还原走
            // harnessRestoreQueue 净零; done.txt 单点终局承接。
            print("HARNESS statsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runStatsProbe() }
        }, queueDurationProbe: {
            // 165-queue-duration (feat 165) 尾窗: 164 移交链尾后走双拍——
            // 队列 sheet browse 头副行 (共 N 首 · 总时长 · 剩余); 种子走
            // harnessSeedStatsQueue (免挂流零 play) + harnessSetQueueIndex(2)
            // 让剩余侧减半; 还原走 harnessRestoreQueue 净零; done.txt
            // 单点终局承接 (165 承接 164)。
            print("HARNESS queueDurationProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueDurationProbe() }
        }, queueJumpProbe: {
            // 166-queue-jump (feat 166) 尾窗: 165 移交链尾后走双拍——
            // 队列 sheet 打开自动居中当前曲 + 游标推进 onChange 跟随;
            // 浮钮常显 (队列>1); 种子走 harnessSeedStatsQueue +
            // harnessSetQueueIndex (免挂流零 play), 还原走
            // harnessRestoreQueue 净零; done.txt 单点终局承接
            // (166 承接 165)。
            print("HARNESS queueJumpProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueJumpProbe() }
        }, hapticsToggleProbe: {
            // 167-haptics-toggle (feat 167) 尾窗: 166 移交链尾后走双拍——
            // 设置 sheet 触感反馈行默认开, 拍2 setHaptics(false) 关;
            // 还原 setHaptics(true)+关 sheet 净零; done.txt 单点终局
            // 承接 (167 承接 166)。
            print("HARNESS hapticsToggleProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHapticsToggleProbe() }
        }, audioCellularProbe: {
            // 171-audio-cellular (feat 171) 尾窗: 169 移交链尾后走双拍——
            // 蜂窝档开: resolvedStreamAudioID 镜像四形态+data saver 末位
            // 定谳 (拍1), 清档跟随 Wi-Fi 档 (拍2); chip Menu 无法编程呈现,
            // 证据走 note 链, 存储侧 LocalCellularQualityStore 同步落笔;
            // 还原清档净零; done.txt 单点终局承接 (171 承接 169)。
            print("HARNESS audioCellularProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runAudioCellularProbe() }
        }, qrLoginProbe: {
            // 177-qr-login (feat 177) 尾窗: 171 移交链尾后走双拍——账号页
            // sheet 内推 QR 页真跑 generate 腿 (拍1), 收页回账号页 (拍2);
            // 凭据零触碰; done.txt 单点终局承接 (177 承接 171)。
            print("HARNESS qrLoginProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQRLoginProbe() }
        }, commentSpaceProbe: {
            // 195-comment-space (feat 195) 尾窗: 192 移交链尾后开评论
            // sheet 常规页签, 头像块触发推入 UP 主空间页 (knownMID 直入免
            // resolve 网络腿) 拍空间页; 收 sheet 还原+链尾 finishSmoke
            // (195 承接 177)。
            print("HARNESS commentSpaceProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCommentSpaceProbe() }
        }, commentMentionProbe: {
            // 196-comment-mention (feat 196) 尾窗: 195 移交链尾后开评论
            // sheet 常规页签, @提及段触发推入 UP 主空间页 (种子行首个命中
            // 段 SmokeSeeder/mid=3, knownMID 直入免 resolve 网络腿) 拍空间
            // 页; 收 sheet 还原+链尾 finishSmoke (196 承接 195)。
            print("HARNESS commentMentionProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCommentMentionProbe() }
        }, replyThreadPagingProbe: {
            // 198-reply-thread-paging (feat 198) 尾窗: 196 移交链尾后注入
            // 两页楼内行 (楼主行 nestedCount=25, 页1 20 行+页2 5 行), 展开
            // 拍1 (20/25 药丸在) + 加载更多拍2 (25/25 药丸收敛消失, pn 走
            // ceil 折算); 还原净零+200 承接链尾。
            print("HARNESS replyThreadPagingProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runReplyThreadPagingProbe() }
        }, detailOwnerLinkProbe: {
            // 200-detail-owner-link (feat 200) 尾窗: 198 移交链尾后注入
            // view 详情 (owner=stamps mid=7), 详情卡 owner 名按钮触发真
            // action 开空间页 sheet (mid 直入免解析); 还原净零+201 承接
            // 链尾 (200 承接 198)。
            print("HARNESS detailOwnerLinkProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDetailOwnerLinkProbe() }
        }, playlistMoveProbe: {
            // 201-playlist-move (feat 201) 尾窗: 200 移交链尾后种 A=[b0,b1,
            // b2] B=[b3] 两个演练歌单, 详情 sheet 多选前 2 行走 move drill
            // 升 PlaylistPicker (target 预选 B), fire 消费与点行确认
            // 同一 confirm(transfer) (add 目标+remove 源=移动不复制); 拍1 批次
            // pills+sheet 表面, 拍2 A=1/B=3 回执; 还原净零+链尾 finishSmoke
            // (201 承接 200)。
            print("HARNESS playlistMoveProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistMoveProbe() }
        }, playlistAddProbe: {
            // 202-playlist-add (feat 202) 尾窗: 201 移交链尾后种 A=[b0,b1,
            // b2] B=[] 两演练歌单, 详情 sheet 多选前 2 行走 copy drill 升
            // PlaylistPicker (target 预选 B), fire 消费与点行确认同一
            // confirm(transfer) (只加不删); 拍1 批次 pills+sheet 表面, 拍2 A=3/
            // B=2 回执 (对照 move 终态 A=1/B=3, 复制不删源是本次差异判
            // 据); 还原净零+链尾 finishSmoke (202 承接 201)。
            print("HARNESS playlistAddProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistAddProbe() }
        }, historyBatchProbe: {
            // 203-history-batch-delete (feat 203) 尾窗: 202 移交链尾后种
            // 3 条合成键历史 (bucket 家族同构免挂流), history onAppear 消
            // 费 drill 进多选 (预选最近 2 行), fire 消费与删除按钮同一
            // removePlayHistoryBatch (3→1 回执, 未选行不动); 拍1 多选面,
            // 拍2 移除回执; 还原净零 (titles 表自还, harnessRestore 不盖)
            // +链尾 finishSmoke (203 承接 202)。
            print("HARNESS historyBatchProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryBatchDeleteProbe() }
        }, queueBatchUndoProbe: {
            // 204-queue-batch-undo (feat 204) 尾窗: 203 移交链尾后 32 的批量
            // 同构——ipadPaneSeed 种 5 行免挂流队列 + 队列 sheet +
            // removeQueueIndices{3,4} 武装撤销 pill (feat 204 给 60/72 批量
            // 漏斗接上 41/52 的 undoable 契约), ack 后 undoQueueChange 整段
            // 插回还原 (playing 游标不动); 门走 203 restored marker
            // (双门分离铁律, 不吃 203 的 ack)。
            print("HARNESS queueBatchUndoProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueBatchUndoProbe() }
        }, historyBatchLikeProbe: {
            // 205-history-batch-like (feat 205) 尾窗: 204 移交链尾后 203 的
            // 批量同构——钻取进多选 (预选最近 2 行) 预赞 row0 让批量走
            // only-add 计划 (已赞被剔出), fire 消费与底栏点赞按钮同一
            // likeHistoryBvids (只加 row1, 未选 row2 不沾); 拍1 多选面,
            // 拍2 净增回执; 还原净零 (likes/titles/history 三表快照回写)。
            print("HARNESS historyBatchLikeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryBatchLikeProbe() }
        }, queuePlayNextProbe: {
            // 206-queue-play-next (feat 206) 尾窗: 205 移交链尾后 204 的
            // 批量同构——ipadPaneSeed 种 5 行免挂流队列 + 队列 sheet +
            // playNextQueueIndices{3,4} 播放序空间整段换序 (count 不变,
            // feat 206 给 60 的批量漏斗接上 41/52 的 undoable 契约), ack
            // 后 undoQueueChange 整段复原; 门走 205 restored marker (双门
            // 分离铁律, 不吃 205 的 ack)。
            print("HARNESS queuePlayNextProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueuePlayNextProbe() }
        }, libraryPlayNextProbe: {
            // 207-library-play-next (feat 207) 尾窗: 206 移交链尾后曲库
            // 多选的批量下一首——61 multiselectDownloadProbe 同构:
            // harnessSeedQueue 种 5 行免挂流队列 + drill 侧门直入多选勾
            // 前两行 (title 序), appendToQueue(next: true) 落到 playing
            // 行之后 (count 5→7); 门走 206 restored marker (双门分离
            // 铁律, 不吃 206 的 ack)。
            print("HARNESS libraryPlayNextProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLibraryPlayNextProbe() }
        }, staffCreditsProbe: {
            // 208-staff-credits (feat 208) 尾窗: 207 移交链尾后 200 同构的
            // 净零双拍——直注 staff-bearing view 详情 (行2 mid 字符串+无
            // title 双证), 贡献者区块触发器走真按钮路径推空间页 sheet;
            // 门走 207 restored marker (双门分离铁律, 不吃 207 的 ack)。
            print("HARNESS staffCreditsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runStaffCreditsProbe() }
        }, subtitleLangProbe: {
            // 209-subtitle-lang (feat 209) 尾窗: 208 移交链尾后 171 同构的
            // note 链证据窗——字幕语言切换走 UI Picker 绑定的同一入口
            // setSubtitleLanguage, 合成 bvid=0/cid=0 轨触发 cid 门早退
            // (免挂流零重载); 门走 208 restored marker (双门分离铁律,
            // 不吃 208 的 ack)。
            print("HARNESS subtitleLangProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSubtitleLangProbe() }
        }, subtitleDualProbe: {
            // 210-subtitle-dual (feat 210 CC 字幕双语对照) 尾窗: 209 移交
            // 链尾后 209 同构的 note 链证据窗——对照轨吸附秒键+查表命中+
            // 开关存储腿, 合成 lyrics:[] 轨让双语门三腿齐; 门走 209
            // restored marker (双门分离铁律, 不吃 209 的 ack)。
            print("HARNESS subtitleDualProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSubtitleDualProbe() }
        }, libraryIndexProbe: {
            // 211-library-index (feat 211 曲库字母索引条) 尾窗: 210 移交
            // 链尾后 78 同构的曲库导航窗——索引条 tap 走 UI 侧真按钮路径
            // 触发 scrollTo 直达; 种子走 harness 名册行 (免挂流), 门走
            // 210 restored marker (双门分离铁律, 不吃 210 的 ack)。
            print("HARNESS libraryIndexProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLibraryIndexProbe() }
        }, favTargetProbe: {
            // 212-fav-target rides 211's restored marker; probe seeds
            // two loaded folders + pins pending bvid, double-shot Out
            // echo + fire real-callback path, restore to zero.
            print("HARNESS favTargetProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFavTargetProbe() }
        }, reorderProbe: {
            // 217-reorder (feat 217 歌单页拖动重排) 尾窗: 216 移交链尾后的
            // 免挂流列表窗——fire 消费走 reorderPlaylistPage 真路径 (页面
            // onMove 同门); 拍1 种两探针歌单证 Out 相对序 Alpha 在 Bravo
            // 前, 拍2 fire 现算下标证行面翻转。门走 216 restored marker
            // (双门分离铁律, 不吃 216 的 ack)。
            print("HARNESS reorderProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runReorderProbe() }
        }, favSyncsProbe: {
            // 218-favsyncs (feat 218 收藏夹订阅同步管理页) 尾窗: 217 移交链尾
            // 后的免挂流列表窗——fire 消费走 removeFavSubscription 真路径
            // (歌单菜单取消订阅同门); 拍1 种两绑定证 Out 行面, 拍2 fire 解绑
            // 证收缩。门走 217 restored marker (双门分离铁律, 不吃 217 的
            // ack)。
            print("HARNESS favSyncsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFavSyncsProbe() }
        }, gridProbe: {
            // 219-grid (feat 219 歌单页网格视图切换) 尾窗: 218 移交链尾后的
            // 免挂流呈现态窗——fire 消费走 togglePlaylistViewMode 真路径
            // (工具栏切换钮同门); 拍1 开页面证列表态 gridOut=list, 拍2
            // fire 切网格证 gridOut=grid2×2 并回显 Fired。门走 218 restored
            // marker (双门分离铁律, 不吃 218 的 ack)。
            print("HARNESS gridProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGridProbe() }
        }, smartDownloadsProbe: {
            // 221-smart (feat 221 智能下载) 尾窗: 219 移交链尾后的免挂流
            // 种子窗——fire 消费双门挂根层 (两腿真路径分属曲库行点赞与
            // 设置开关, 探针不开页): 拍1 fire「like:」走 toggleLike 真路径
            // →smartDownloadLiked 计划门→Out=计划行数, 拍2 fire「toggle」
            // 走开关 didSet 同门→Out=on/off。门走 220 restored marker
            // (双门分离铁律, 不吃 220 的 ack)。
            print("HARNESS smartDownloadsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSmartDownloadsProbe() }
        }, notifyProbe: {
            // 222-notify (feat 222 下载完成本地通知) 尾窗: 221 移交链尾后
            // 的免挂流火种窗——fire 消费门挂根层 (通知面无页可开, 探针不
            // 开页): 拍1 fire「2:3」走 notifyDownload 真路径→Out=posted:body
            // (downloadNotifyBody 纯函数出文案), 拍2 fire「1:1:smooth」证
            // 单行带题名面。门走 221 restored marker (双门分离铁律, 不吃
            // 221 的 ack)。
            print("HARNESS notifyProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runNotifyDownloadProbe() }
        }, libDlProbe: {
            // 223-libdl (feat 223 曲库已下载筛选) 尾窗: 222 移交链尾后的
            // 免挂流种子窗——fire 消费门挂 LibraryView (211 同门: 探针
            // 必须先 isLibraryPresented 才有 onChange), Out=
            // visibleLibraryIndices 计数。种子 libdl0(带 1 字节缓存文件,
            // directoryEntries 滤 0 字节)+libdl1(裸行): 拍1 fire「off」
            // 证基线全量 T, 拍2 fire「on」证 Out=T-1——恰 libdl1 被筛出
            // 等价于 libdl0 命中缓存。门走 222 restored marker (双门分离
            // 铁律, 不吃 222 的 ack)。
            print("HARNESS libDlProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLibDlProbe() }
        }, orphanProbe: {
            // 224-orphan (feat 224 缓存孤儿清理) 尾窗: 223 移交链尾后的
            // 免挂流种子窗——种子一枚孤儿缓存文件 BV1FT30Orph0-0.audio
            // (合成 BV 不在任何播放面 → keep 集必不含, 全缓存唯一孤儿;
            // 网络窗污染行全在 keep 集), fire 消费挂根层 (清理面无页可
            // 开, 不开页也命中)。拍1 fire「orphans」证 Out=orphans:1,
            // 拍2 fire「clean」证 Out=cleaned:1 且种子被摘。门走 223
            // restored marker (双门分离铁律, 不吃 223 的 ack)。
            print("HARNESS orphanProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runOrphanProbe() }
        }, lyricsProbe: {
            // 225-lyrics (feat 225 库内歌词全文搜索) 尾窗: 224 移交链尾后的
            // 免挂流种子窗——种子两条 ASCII 歌词 (合成 BV1FT30Ly2250 不在
            // 任何播放面; 词根 Quartz/Tide 独特, 其他烟窗真词目不会混入
            // 命中数)。拍1 小写 quartz 证 Out=hits:1 (大小写折叠), 拍2 全
            // 大写 COLLIDES 证 Out=hits:1 (命中第二行, 恰一行差分互斥)。
            // 门走 224 restored marker (双门分离铁律, 不吃 224 的 ack)。
            print("HARNESS lyricsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLyricsProbe() }
        }, csvProbe: {
            // 226-csv (feat 226 统计 CSV 导出) 尾窗: 225 移交链尾后的免挂流
            // 种子窗——种子两枚合成播放计数 (3/1 两档差分, 内存直入不落
            // LocalPlayCounter: 落盘会进播放同步上报链, 烘焙凭据下探针变
            // 真账号写操作)。fire 消费门挂根层 (导出面无页可开): 拍1 fire
            // 「csvplain」证 Out=plain:1 (a1 行 CSV 形状逐字 contains), 拍2
            // fire「csvesc」证 Out=esc:1 (b2 行计数 1 差分)。门走 225
            // restored marker (双门分离铁律, 不吃 225 的 ack)。
            print("HARNESS csvProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCSVProbe() }
        }, heatmapProbe: {
            // 227-heatmap (feat 227 收听时段热力图) 尾窗: 226 移交链尾后的
            // 免挂流种子窗——种子把 LocalPlayHistory 整库换成同小时格合成
            // 两枚 (真历史快照进 capture 键, restore 原样写回; 直写
            // storageKey 绕 record 的 isPaused 门)。fire 消费门挂根层
            // (统计页面无页可开): 拍1 fire「heathot」证 Out=hh:1:2 (恰一
            // 格计数 2), 拍2 摘 b2 重种 fire「heatone」证 Out=hh:1:1 (计数
            // 跟随非粘连)。门走 226 restored marker (双门分离铁律, 不吃
            // 226 的 ack)。
            print("HARNESS heatmapProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHeatmapProbe() }
        }, trendProbe: {
            // 228-trend (feat 228 收听趋势连听) 尾窗: 227 移交链尾后的
            // 免挂流种子窗——种子把 LocalPlayHistory 整库换成今天+昨天
            // 两枚 (startOfDay+10h 锚日期格跨时区零漂移; 真历史快照进
            // capture 键, restore 原样写回; 直写 storageKey 绕 record
            // 的 isPaused 门)。fire 消费门挂根层 (统计页面无页可开):
            // 拍1 fire「trendhot」证 Out=dd:2:2:2 (恰两日连听 2), 拍2 摘
            // 昨日重种 fire「trendone」证 Out=dd:1:1:1 (连听断裂跟随)。
            // 门走 227 restored marker (双门分离铁律, 不吃 227 的 ack)。
            print("HARNESS trendProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runTrendProbe() }
        }, weekdayProbe: {
            // 229-weekday (feat 229 收听星期分布) 尾窗: 228 移交链尾后的
            // 免挂流种子窗——种子复用 228 的 harnessSeedTrend (今天+昨天
            // 两枚, 恒落两个不同星期格, capture 键同源 restore 共面)。
            // fire 消费门挂根层 (统计页面无页可开): 拍1 fire
            // 「weekdayhot」证 Out=wd:2:2 (恰两格各一枚), 拍2 摘昨日重种
            // fire「weekdayone」证 Out=wd:1:1 (单格跟随非粘连)。门走 228
            // restored marker (双门分离铁律, 不吃 228 的 ack)。
            print("HARNESS weekdayProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runWeekdayProbe() }
        }, monthProbe: {
            // 230-month (feat 230 收听月度趋势) 尾窗: 229 移交链尾后的免
            // 挂流种子窗——种子复用 228 的 harnessSeedTrend (今天+昨天两
            // 枚, 同一自然月恒聚同格, capture 键同源 restore 共面)。fire
            // 消费门挂根层 (统计页面无页可开): 拍1 fire「monthhot」证
            // Out=mm:1:2 (恰一格计数 2), 拍2 摘昨日重种 fire「monthone」
            // 证 Out=mm:1:1 (计数跟随非粘连)。门走 229 restored marker
            // (双门分离铁律, 不吃 229 的 ack)。
            print("HARNESS monthProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMonthProbe() }
        }, recordsProbe: {
            // 231-records (feat 231 收听纪录) 尾窗: 230 移交链尾后的免挂流
            // 种子窗——种子复用 228 整库两枚, busiestDay/busiestMonth 同真
            // 源双判。fire 消费门挂根层: 拍1「recordshot」证 rr:d1m2, 拍2
            // 摘昨日重种「recordone」证 rr:d1m1。门走 230 restored marker。
            print("HARNESS recordsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRecordsProbe() }
        }, overviewProbe: {
            // 232-overview (feat 232 收听概览) 尾窗: 231 移交链尾后的免挂
            // 流种子窗——历史腿复用 228 种子, 曲种腿走内存 playCounts 整
            // 库替换 (23-recap 同门)。fire 消费门挂根层: 拍1「ovshot」证
            // ov:d2u2a1, 拍2「ovone」证 ov:d1u1a2。门走 231 restored
            // marker。
            print("HARNESS overviewProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runOverviewProbe() }
        }, firstListenProbe: {
            // 233-firstlisten (feat 233 首听日期) 尾窗: 232 移交链尾后的免
            // 挂流种子窗——复用 228 历史种子, listenStatsFirstListen 最早
            // 一条=昨天。fire 消费门挂根层: 拍1「flshot」证 fl:1, 拍2
            // 摘昨日重种「flone」证 fl:0。门走 232 restored marker。
            print("HARNESS firstListenProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFirstListenProbe() }
        }, countBucketsProbe: {
            // 235-count (feat 235 收听次数分布) 尾窗: 233 移交链尾后的免挂
            // 流纯种子窗——playCounts 五键整库替换四桶各有其种。fire 消费
            // 门挂根层: 拍1「cbshot」证 cb:1:1:2:1, 拍2 缩两键「cbone」证
            // cb:1:1:0:0。门走 234 restored marker。
            print("HARNESS countBucketsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCountBucketsProbe() }
        }, lastListenProbe: {
            // 236-lastlisten (feat 236 最近收听) 尾窗: 235 移交链尾后的免挂
            // 流种子窗——复用 228 历史种子, listenStatsLastListen 最新一条
            // =今天。fire 消费门挂根层: 拍1「llshot」证 ll:0, 拍2 摘今天
            // 重种仅昨天「llone」证 ll:1。门走 235 restored marker。
            print("HARNESS lastListenProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLastListenProbe() }
        }, gapProbe: {
            // 237-gap (feat 237 最长空窗) 尾窗: 236 移交链尾后的免挂流种子
            // 窗——复用 228 历史种子, 今昨相邻空窗 0/摘今天仅昨天空窗 1。
            // fire 消费门挂 SmokeFireGates: 拍1「gpshot」证 gap:0, 拍2
            // 「gpone」证 gap:1。门走 236 restored marker。
            print("HARNESS gapProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGapProbe() }
        }, streakProbe: {
            // 238-streak (feat 238 最长连听) 尾窗: 237 移交链尾后的免挂流种
            // 子窗——复用 228 历史种子, 今昨相邻连听 2/摘今天仅昨天连听 1。
            // fire 消费门挂 SmokeFireGates lateGates: 拍1「stshot」证
            // streak:2, 拍2「stone」证 streak:1。门走 237 restored marker。
            print("HARNESS streakProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runStreakProbe() }
        }, lowPowerProbe: {
            // 243-lowpower (feat 243 低电量自动省流) 尾窗: 238 移交链尾后的
            // 免挂流镜像位窗——harnessSetLowPower 直写模型低电量位, 判据走
            // dataSaverArmed 活旗组合, 播放设置 sheet 截图照只读行。门走
            // 242 restored marker。
            print("HARNESS lowPowerProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLowPowerProbe() }
        }, sleepTimerProbe: {
            // 244-sleeptimer (feat 244 睡眠定时器剩余时间) 尾窗: 243 移交链
            // 尾后的免挂流指示行窗——两拍武装面 (30 分钟 deadline / 播完本
            // 曲旗) 各照一张指示行, 判据走 SleepTimer.caption 文案, 还原双
            // 臂全摘。门走 243 restored marker。
            print("HARNESS sleepTimerProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSleepTimerProbe() }
        }, playlistBatchProbe: {
            // 245-playlist-batch (feat 245 歌单多选批量下一首+批量点赞) 尾
            // 窗: 244 移交链尾后的免挂流歌单窗——队列本尊种成演练歌单,
            // drill 进多选勾前 2 行, 双 fire 消费走菜单钮同管路
            // (appendToQueue next:/likeTrackRows), 还原净零。门走 244
            // restored marker。
            print("HARNESS playlistBatchProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistBatchProbe() }
        }, remainingClockProbe: {
            // 246-remaining (feat 246 进度条右标剩余/总时长切换) 尾窗: 245
            // 移交链尾后的免挂流指示行窗——展示态曲种成已知时长, 点右标两拍
            // (总时长→剩余) 各照进度条区, 判据走 scrubTail 文案, 还原净零。
            // 门走 245 restored marker。
            print("HARNESS remainingClockProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRemainingClockProbe() }
        }, seasonSortProbe: {
            // 249-season-sort (feat 249 合集详情页歌曲排序) 尾窗: 246 承接链尾
            // 后的免挂流合集 sheet 窗 (原 247 已随艺人功能整体砍除)——合成
            // BiliSeason 六行 (bvid b0..b5,
            // cid 0 零网络挂载门, 行数据走 entry.item 库零触碰), 点排序 pill
            // 两拍 (默认→按标题) 各照歌曲 section, 判据走 note 首行/尾行标
            // 题, 还原净零。门走 248 restored marker。
            print("HARNESS seasonSortProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSeasonSortProbe() }
        }, queueMoveProbe: {
            // 250-queue-move (feat 250 队列批量移到底部) 尾窗: 249 移交链尾
            // 后的免挂流队列 sheet 窗——206 同构: harnessSeedIpadPane 种 5 行
            // (playing=0), moveQueueIndicesToEnd{1,3} 相对序整段沉到队尾,
            // 拍1 冻结换序面; ack 后 undoQueueChange 整段复原, 拍2 冻结复原
            // 面; 还原走 harnessRestoreQueue 净零。门走 249 restored marker。
            print("HARNESS queueMoveProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueMoveProbe() }
        }, playlistUndoProbe: {
            // 251-playlist-undo (feat 251 歌单移除撤销 pill) 尾窗: 250 移交链
            // 尾后的免挂流歌单 sheet 窗——245 种子法: harnessSeedLikedQueue
            // 种 3 行真 cid 队列 → saveQueueAsPlaylist 种"移除撤销演练"歌
            // 单, 呈现详情 sheet 后 removePlaylistTracks 前两行 (与行内滑
            // 删同一入口, 撤销 pill 就地武装), 拍1 冻结 pill 武装面 (store
            // 3→1); ack 后 undoPlaylistChange 整段插回, 拍2 冻结复原面;
            // 还原净零 (删演练歌单+队列回写)。门走 250 restored marker。
            print("HARNESS playlistUndoProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistUndoProbe() }
        }, signOutProbe: {
            // 252-signout (feat 252 退出登录) 尾窗: 251 移交链尾后的免挂流
            // 账号页窗——harnessSignInCredentials 回种凭据 (非空 save 顺带
            // 证清旗路径) → 开账号页拍凭据行+退出按钮 (拍1); ack 后
            // signOutBiliCredentials 清两键+落旗, 收页再开页重读翻面拍
            // 未登录形状 (拍2); 还原净零 (键归 absent+旗清, 回 smoke 车道
            // 无凭据无旗的出厂形状)。门走 251 restored marker, finishSmoke
            // 单点兜底随本 probe 完成路径。
            print("HARNESS signOutProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSignOutProbe() }
        }, mixRefreshProbe: {
            // 253-mixrefresh (feat 253 换一批) 尾窗: 252 移交链尾后的免挂流
            // 首页卡窗——25 窗 supermix 种子法 (点赞+计数两镜像+曲库 fixture),
            // 拍1 关 player cover 回 home tab 冻结两张混播卡换一批按钮就位;
            // ack 后重排两池+开 QuickActionRoute.route("youtubemusic.open")
            // 前台化正在播放 cover 拍路由面 (拍2); 还原净零 (open 旗归 false、
            // tally 回快照、镜像走 harnessRestoreSupermix)。门走 252 restored
            // marker, finishSmoke 单点兜底随本 probe 完成路径。
            print("HARNESS mixRefreshProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMixRefreshProbe() }
        }, playSelectedProbe: {
            // 254-play-selected (feat 254 多选播放选中) 尾窗: 253 移交链尾后
            // 的双面窗——62 真挂载种子法 (6 行共享 bilibiliSample 真 cid,
            // mount 必成走 03-lyrics 已证路由), 拍1 曲库 drill 进多选冻结
            // 勾圈+批量 pills (播放选中住菜单首位); ack 后按 61 同源契约
            // 重算前两行 playTracks 接管队列判 count=2/index=0 (真挂载),
            // 关曲库再走 31 歌单 drill 拍歌单面 (拍2); 还原净零 (歌单删、
            // 双 drill 归 false、tab/队列回 253 快照)。门走 253 restored
            // marker, finishSmoke 单点兜底随本 probe 完成路径。
            print("HARNESS playSelectedProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaySelectedProbe() }
        }, libraryLikeProbe: {
            // 255-library-like (feat 255 曲库多选批量点赞) 尾窗: 254 移交
            // 链尾。拍面走 60 drill 冻结曲库多选面 (点赞住菜单), fire 门经
            // LibraryView 消费侧走 likeTrackRows 只加管道 (Menu 无法被 probe
            // 强开, 205/245 同门); 断据走 72 同构 (liked 恰 = oldLiked ∪
            // 目标 bvids); 还原 unlike+drill 归 false, 零队列腿。门走 254
            // restored marker, finishSmoke 单点兜底随本窗完成路径。
            print("HARNESS libraryLikeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLibraryLikeProbe() }
        }, selectionBarProbe: {
            // 256-selection-bar (feat 256 多选底栏统一) 尾窗: 255 移交链尾。
            // 三面同构 (曲库/歌单/队列) 已搬 .safeAreaInset 底栏, 拍面走 60
            // drill 冻结曲库多选面拍底栏 (已选计数+全选+批量操作 Menu),
            // 关曲库重开拍普通面 (songControls 回节头、底栏净零); 还原
            // drill 归 false+tab 回快照, 零数据腿 (纯呈现改动)。门走 255
            // restored marker; 链尾 finishSmoke 移交 257-playlist-sort。
            print("HARNESS selectionBarProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSelectionBarProbe() }
        }, playlistSortProbe: {
            // 257-playlist-sort (feat 257 歌单排序持久化) 尾窗: 256 移交链尾。
            // 净零双拍——合成歌单 probeSortSet (三行标题插入序 zebra/mango/
            // lemon, 标题序 lemon/mango/zebra 两两不同), 呈现 .playlist sheet
            // 后经 setPlaylistSort (.title) 走菜单 Binding 同一真路径; 拍2 关
            // sheet 重开 (模拟离开再回来), sortKey 仍 = title 即持久化证据。
            // 还原 = harnessClearPlaylistSorts+删歌单+sheet 关, 零队列腿。
            // 门走 256 restored marker, finishSmoke 单点兜底随本窗完成路径。
            print("HARNESS playlistSortProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistSortProbe() }
        }, groupResetProbe: {
            // 259-group-reset (feat 259 分组顺序恢复默认) 尾窗: 258 承接链尾。
            print("HARNESS groupResetProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupResetProbe() }
        }, appendDupProbe: {
            // 260-append-dup (feat 260 加歌重复反馈) 尾窗: 259 承接链尾;
            // finishSmoke 单点兜底已移交 261 (摘调用不是写注释)。
            print("HARNESS appendDupProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runAppendDupProbe() }
        }, radioSourceProbe: {
            // 261-radio-source (feat 261 接续播放来源行) 尾窗: 260 承接
            // 链尾, finishSmoke 单点兜底随本窗完成路径(免挂流种子窗,
            // 无停车分支, 单点兜底铁律)。
            print("HARNESS radioSourceProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRadioSourceProbe() }
        }, queueOriginProbe: {
            // 262-queue-origin (feat 262 队列来源行) 尾窗: 261 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流种子窗, 单点兜底
            // 铁律)。
            print("HARNESS queueOriginProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueOriginProbe() }
        }, queueTopProbe: {
            // 263-queue-top (feat 263 队列批量移到顶部) 尾窗: 262 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(250 移到底部同构, 免挂流
            // 种子窗, 单点兜底铁律)。
            print("HARNESS queueTopProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueTopProbe() }
        }, queueShuffleProbe: {
            // 264-queue-shuffle (feat 264 队列头随机播放切换) 尾窗: 263 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(播放页 shuffle 钮同族, 免挂流
            // 种子窗, 单点兜底铁律)。
            print("HARNESS queueShuffleProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueShuffleProbe() }
        }, volumeMuteProbe: {
            // 265-volume-mute (feat 265 静音 toggle) 尾窗: 264 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(音量行按钮同族, 免挂流
            // 种子窗, 单点兜底铁律)。
            print("HARNESS volumeMuteProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runVolumeMuteProbe() }
        }, queuePlayedDimProbe: {
            // 266-queue-played-dim (feat 266 已播行淡显) 尾窗: 265 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(队列行同族, 免挂流
            // 种子窗, 单点兜底铁律)。
            print("HARNESS queuePlayedDimProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueuePlayedDimProbe() }
        }, relatedProbe: {
            // 267-related-shelf (feat 267 播放页相关歌曲) 尾窗: 266 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流注入窗, 单点兜底铁律)。
            print("HARNESS relatedShelfProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRelatedShelfProbe() }
        }, queueAddProbe: {
            // 268-queue-add (feat 268 曲库加歌到队列) 尾窗: 267 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流注入窗, 单点兜底铁律)。
            print("HARNESS queueAddProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueAddProbe() }
        }, queueSearchAddProbe: {
            // 269-queue-search-add (feat 269 队列页搜索加歌) 尾窗: 268 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流注入窗, 单点兜底铁律)。
            print("HARNESS queueSearchAddProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueSearchAddProbe() }
        }, historyPlayAllProbe: {
            // 270-history-play-all (feat 270 最近页播放全部) 尾窗: 269 承接链尾。
            print("HARNESS historyPlayAllProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryPlayAllProbe() }
        }, routeResumeProbe: {
            // 272-route-resume (feat 272 耳机/蓝牙回连自动恢复) 尾窗: 270 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS routeResumeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRouteResumeProbe() }
        }, networkResumeProbe: {
            // 273-network-resume (feat 273 断网恢复自动续播) 尾窗: 272 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS networkResumeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runNetworkResumeProbe() }
        }, homeFeedRefreshProbe: {
            // 274-home-refresh (feat 274 首页下拉刷新) 尾窗: 273 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS homeFeedRefreshProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHomeFeedRefreshProbe() }
        }, downloadQueueProbe: {
            // 275-download-queue (feat 275 下载队列管理) 尾窗: 274 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS downloadQueueProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDownloadQueueProbe() }
        }, historyCSVProbe: {
            // 276-history-csv (feat 276 播放历史导出 CSV) 尾窗: 275 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS historyCSVProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryCSVProbe() }
        }, playlistDurationProbe: {
            // 277-playlist-duration (feat 277 歌单详情总时长) 尾窗: 276 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS playlistDurationProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistDurationProbe() }
        }, playlistSortStatsProbe: {
            // 278-playlist-sort-stats (feat 278 歌单统计排序) 尾窗: 277 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS playlistSortStatsProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistSortStatsProbe() }
        }, playlistPickerProbe: {
            // 279-playlist-picker (feat 279 选歌单面板统一搜索) 尾窗: 278 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS playlistPickerProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistPickerProbe() }
        }, seasonShelfMoreProbe: {
            // 280-season-shelf-more (feat 280 货架翻页) 尾窗: 279 承接链尾,
            // finishSmoke 单点兜底随本窗完成路径(免挂流零网络窗, 单点兜底铁律)。
            print("HARNESS seasonShelfMoreProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSeasonShelfMoreProbe() }
        }, lyricsCacheProbe: {
            // 281-lyrics-cache (feat 281 歌词载荷缓存) 尾窗: 280 承接,
            // 链尾移交 282-sleep-queue (摘调用不是写注释)。
            print("HARNESS lyricsCacheProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLyricsCacheProbe() }
        }, sleepQueueProbe: {
            // 282-sleep-queue (feat 282 睡眠定时第三档播完队列停止) 尾窗:
            // 281 承接链尾, finishSmoke 单点兜底随本窗 (免挂流零网络窗)。
            print("HARNESS sleepQueueProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSleepQueueProbe() }
        }, cacheMeterProbe: {
            // 283-cache-meter (feat 283 缓存用量仪表) 尾窗: 282 承接,
            // finishSmoke 单点已移交 284 (本地种子零网络窗)。
            print("HARNESS cacheMeterProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCacheMeterProbe() }
        }, cacheWipeProbe: {
            // 284-cache-wipe (feat 284 缓存清除二次确认) 尾窗: 283 承接,
            // finishSmoke 单点已移交 285 (本地种子零网络窗)。
            print("HARNESS cacheWipeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCacheWipeProbe() }
        }, queueUndoTripleProbe: {
            // 285-queue-undo (feat 285 队列三破坏动作可撤销) 尾窗: 284 承接,
            // finishSmoke 单点已移交 286 (本地种子零网络窗)。
            print("HARNESS queueUndoTripleProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueUndoTripleProbe() }
        }, historyClearGateProbe: {
            // 286-history-gate (feat 286 清除播放历史二次确认) 尾窗: 285 承接链尾,
            // finishSmoke 单点兜底随本窗 (本地种子零网络窗)。
            print("HARNESS historyClearGateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryClearGateProbe() }
        }, playlistDeleteGateProbe: {
            // 287-playlist-delete-gate (feat 287 删除歌单二次确认) 尾窗: 286 承接链尾,
            // finishSmoke 单点兜底随本窗 (本地种子零网络窗)。
            print("HARNESS playlistDeleteGateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistDeleteGateProbe() }
        }, groupDeleteGateProbe: {
            // 288-group-delete-gate (feat 288 删除分组二次确认) 尾窗: 承接 287,
            // finishSmoke 已移交 289 窗 (摘调用不是写注释, fa90ceb 判例)。
            print("HARNESS groupDeleteGateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runGroupDeleteGateProbe() }
        }, searchHistoryClearGateProbe: {
            // 289-search-history-clear-gate (feat 289 清除搜索记录二次确认) 尾窗:
            // 承接 288, finishSmoke 已移交 290 窗 (摘调用不是写注释, fa90ceb 判例)。
            print("HARNESS searchHistoryClearGateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSearchHistoryClearGateProbe() }
        }, downloadQueueClearProbe: {
            // 290-download-queue-clear-gate (feat 290 清空下载队列二次确认) 尾窗:
            // finishSmoke 已移交 291 窗 (摘调用不是写注释, fa90ceb 判例)。
            print("HARNESS downloadQueueClearProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDownloadQueueClearGateProbe() }
        }, downloadFailureRetryProbe: {
            // 291-download-failure-retry (feat 291 下载失败清单与重试) 尾窗:
            // finishSmoke 已移交 292 窗 (摘调用不是写注释, fa90ceb 判例)。
            print("HARNESS downloadFailureRetryProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDownloadFailureRetryProbe() }
        }, mergeDeleteGateProbe: {
            // 292-merge-delete-gate (feat 292 合并歌单删除确认) 尾窗:
            // finishSmoke 已移交 293 窗 (摘调用不是写注释, fa90ceb 判例)。
            print("HARNESS mergeDeleteGateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runMergeDeleteGateProbe() }
        }, failureManualClearProbe: {
            // 293-failure-manual-clear (feat 293 下载失败清单手动清除) 尾窗:
            // 292 承接链尾, finishSmoke 单点兜底随本窗 (纯 model 域本地窗, 零网络腿)。
            print("HARNESS failureManualClearProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFailureManualClearProbe() }
        }, likedBatchUnlikeProbe: {
            // 294-liked-batch-unlike (feat 294 喜欢页搜索+批量移出) 尾窗:
            // 293 承接链尾, finishSmoke 单点兜底随本窗 (纯 model 域本地窗, 零网络腿)。
            print("HARNESS likedBatchUnlikeProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLikedBatchUnlikeProbe() }
        }, cacheBatchDeleteProbe: {
            // 295-cache-batch-delete (feat 295 缓存页多选+批量删除) 尾窗:
            // 294 承接链尾, finishSmoke 单点兜底随本窗 (纯 model 域本地窗, 零网络腿)。
            print("HARNESS cacheBatchDeleteProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCacheBatchDeleteProbe() }
        }, cacheSearchSortProbe: {
            // 296-cache-search-sort (feat 296 缓存页搜索+排序) 尾窗:
            // 295 承接链尾 (纯 model 域本地窗, 零网络腿)。
            print("HARNESS cacheSearchSortProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCacheSearchSortProbe() }
        }, cachePlayAllProbe: {
            // 297-cache-play-all (feat 297 缓存页播放全部+随机播放) 尾窗:
            // 296 承接链尾, finishSmoke 单点兜底随本窗 (免挂流播种窗)。
            print("HARNESS cachePlayAllProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCachePlayAllProbe() }
        }, cachePersistProbe: {
            // 298-cache-persist (feat 298 缓存页查询持久化+按时间档) 尾窗:
            // 297 承接链尾, finishSmoke 单点兜底移交 299 (免挂流持久化窗)。
            print("HARNESS cachePersistProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCachePersistProbe() }
        }, cacheRowPlayProbe: {
            // 299-cache-row (feat 299 缓存页行级播放接管队列) 尾窗: 298 承接
            // 链尾, finishSmoke 单点兜底随本窗 (免挂流行点击窗, 行镜像走
            // cacheListPlan/cachePlaybackPlan 只播可播行)。
            print("HARNESS cacheRowPlayProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCacheRowPlayProbe() }
        }, historyDeleteGateProbe: {
            // 300-hist-del (feat 300 历史批量删除二次确认) 尾窗: 299 承接
            // 链尾, finishSmoke 单点兜底移交 301 (纯 model 域闸门双拍窗)。
            print("HARNESS historyDeleteGateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHistoryDeleteGateProbe() }
        }, favUnsubGateProbe: {
            // 301-favunsub (feat 301 收藏夹退订二次确认) 尾窗: 300 承接
            // 链尾, finishSmoke 单点兜底移交 302 (286 闸门家族同构)。
            print("HARNESS favUnsubGateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runFavUnsubGateProbe() }
        }, shazamClearGateProbe: {
            // 302-shazam-clear (feat 302 识曲历史清空二次确认) 尾窗:
            // 301 承接链尾, finishSmoke 单点兜底移交 303 (286 家族)。
            print("HARNESS shazamClearGateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runShazamClearGateProbe() }
        }, dedupeUndoProbe: {
            // 303-dedupe-undo (feat 303 歌单去重撤销 5 秒窗口) 尾窗:
            // 302 承接链尾, finishSmoke 单点兜底移交 304 (纯 store 域)。
            print("HARNESS dedupeUndoProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDedupeUndoProbe() }
        }, biliOpenProbe: {
            // 304-bili-open (feat 304 站外出站链接在B站打开) 尾窗:
            // 303 承接链尾, finishSmoke 单点兜底移交 305 (URL 形状镜像窗,
            // 不驱动 UIApplication.open)。
            print("HARNESS biliOpenProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runBiliOpenProbe() }
        }, downloadNotifyProbe: {
            // 305-notify (feat 305 下载完成通知开关) 尾窗: 304 承接链尾,
            // finishSmoke 单点兜底移交 306 (store 静态门镜像窗)。
            print("HARNESS downloadNotifyProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDownloadNotifyProbe() }
        }, subtitleOverlayProbe: {
            // 306-subtitle-overlay (feat 332 字幕原文优先+翻译开关) 尾窗:
            // 305 承接链尾, finishSmoke 单点兜底随本窗 (overlay 双拍镜像窗)。
            print("HARNESS subtitleOverlayProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSubtitleOverlayProbe() }
        }, commentDeleteProbe: {
            // 307-comment-delete (feat 333 删除自己的评论) 尾窗: 306 承接
            // 链尾, finishSmoke 单点兜底移交 334 (未登录回执镜像窗)。
            print("HARNESS commentDeleteProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCommentDeleteProbe() }
        }, statsResetProbe: {
            // 334-stats-reset (feat 334 重置收听统计) 尾窗: 307 承接链尾,
            // finishSmoke 单点兜底移交 335 (计数清零+撤销双拍镜像窗)。
            print("HARNESS statsResetProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runStatsResetProbe() }
        }, shazamPlayProbe: {
            // 335-shazam-play (feat 335 识曲历史行「播放」) 尾窗: 334 承接
            // 链尾, finishSmoke 单点兜底随本窗 (识别词直放镜像窗, 零网络腿)。
            print("HARNESS shazamPlayProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runShazamPlayProbe() }
        }, likedRowMenuProbe: {
            // 336-liked-row-menu (feat 336 喜欢页行菜单补全) 尾窗: 335 过继
            // 链尾, finishSmoke 单点兜底随本窗 (294/66 种子样板镜像窗)。
            print("HARNESS likedRowMenuProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLikedRowMenuProbe() }
        }, cacheRowMenuProbe: {
            // 337-cache-row-menu (feat 337 缓存页行菜单) 尾窗: 336 过继链尾,
            // finishSmoke 单点兜底移交 338 (299/336 混合样板镜像窗)。
            print("HARNESS cacheRowMenuProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runCacheRowMenuProbe() }
        }, searchRowMenuProbe: {
            // 338-search-row-menu (feat 338 搜索行菜单) 尾窗: 337 过继链尾,
            // finishSmoke 单点兜底移交 339 (156/337 混合样板镜像窗)。
            print("HARNESS searchRowMenuProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSearchRowMenuProbe() }
        }, libraryRowMenuProbe: {
            // 339-library-row-menu (feat 339 曲库行菜单) 尾窗: 338 过继链尾,
            // finishSmoke 单点兜底移交 340 (337/338 混合样板镜像窗)。
            print("HARNESS libraryRowMenuProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runLibraryRowMenuProbe() }
        }, playlistRowMenuProbe: {
            // 340-playlist-row-menu (feat 340 歌单详情行菜单) 尾窗: 339 过继
            // 链尾, finishSmoke 单点兜底移交 341 (338/339 混合样板镜像窗)。
            print("HARNESS playlistRowMenuProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlaylistRowMenuProbe() }
        }, relatedRowMenuProbe: {
            // 341-related-row-menu (feat 341 相关歌曲行菜单八项) 尾窗: 340
            // 过继链尾, finishSmoke 单点兜底随本窗 (267/338 混合样板镜像窗)。
            print("HARNESS relatedRowMenuProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runRelatedRowMenuProbe() }
        }, homeFeedCardMenuProbe: {
            // 342-homefeed-card-menu (feat 342 首页 shelf 卡片菜单八项) 尾窗:
            // 341 过继, finishSmoke 单点兜底移交 344 (339/341 混合样板镜像窗)。
            print("HARNESS homeFeedCardMenuProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runHomeFeedCardMenuProbe() }
        }, playerMenuAddProbe: {
            // 344-player-menu (feat 344 播放页菜单当前曲目域) 尾窗: 342 过继
            // 链尾, finishSmoke 单点兜底移交 348 (341/342 混合样板镜像窗)。
            print("HARNESS playerMenuAddProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runPlayerMenuAddProbe() }
        }, trackVideoMemoryProbe: {
            // 348-track-video-memory (feat 348 每曲音视频偏好记忆) 尾窗:
            // 344 过继链尾, finishSmoke 单点兜底移交本窗 (免挂流缓存窗)。
            print("HARNESS trackVideoMemoryProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runTrackVideoMemoryProbe() }
            // 349 播放页菜单家族收官窗: 摘 348 链尾 finishSmoke 后在此接棒。
            print("HARNESS queueRowMenuProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueRowMenuProbe() }
            // 350 搜索查询面持久化窗: 摘 349 链尾 finishSmoke 后在此接棒。
            print("HARNESS searchFacePersistProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runSearchFacePersistProbe() }
            // 351 智能下载失败自动重试窗: 摘 350 链尾 finishSmoke 后在此接棒。
            print("HARNESS downloadAutoRetryProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runDownloadAutoRetryProbe() }
            // 352 打开队列自动定位当前曲目窗: 摘 351 链尾 finishSmoke 后在此接棒。
            print("HARNESS queueOpenLocateProbe fired"); fflush(stdout)
            Task<Void, Never> { await self.runQueueOpenLocateProbe() }
        })
    }



    /// 22-lyrics-immersive 的 probe 本体：切回队列头样例曲
    /// （前面的搜索演练把当前播放留在 lyrics:[] 的搜索结果上——
    /// 沉浸行视图只在自带 LRC 的样例曲上可见）→ presentLyrics
    /// 呈现 sheet（歌词面恒沉浸）→ 自驱 marker（沉浸表面
    /// 必须跨过截图窗口，还原-后截图拍不到）→ ack → 还原（收起 sheet，
    /// 留至 finish 进程终止，链尾无后续呈现）。时序沿用 03 的
    /// 2.5s 呈现 settle；切头走 harnessShowSampleHead 的纯同步侧（47609266479
    /// 铁证: play 的流 mount 在 CI 门禁下 item failed → failureAdvance 连跳
    /// 出样例曲），歌词是 track 上的同步属性，呈现即有词。本体抽离 body 同
    /// 悬崖契约（2823 failed to produce diagnostic, CI 47562661459）。
    private func runLyricsImmersiveProbe() async {
        print("HARNESS lyricsImmersiveProbe probe: start"); fflush(stdout)
        // 队列头也不可靠：前面的搜索演练让 index 0 停在 lyrics:[] 的
        // 搜索结果上（47603161461 铁证 TRÍ KHÔN lyrics=0）。直接把自带 LRC
        // 的样例曲塞回队列头再播——队列无需净零还原（23 的 probe 恰恰从
        // 活队列种回顾数据），但歌词 sheet 必须收起：23 会在它之上再呈现
        // 回顾 sheet，叠层呈现会让截图面混入歌词残留。
        print("HARNESS lyricsImmersiveProbe probe: player=\(ObjectIdentifier(player))"); fflush(stdout)
        player.harnessShowSampleHead()
        print("HARNESS lyricsImmersiveProbe probe: reset head track=\(player.track.title) lyrics=\(player.track.lyrics.count)"); fflush(stdout)
        player.harnessPresentLyrics()
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        print("HARNESS lyricsImmersiveProbe: awake=\(UIApplication.shared.isIdleTimerDisabled) playing=\(player.isPlaying)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "22-lyrics-immersive")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("22-lyrics-immersive") { cont.resume() }
        }
        // 收起歌词 sheet，把呈现面还给播放器：23 的回顾 sheet 从这里
        // 之后约 15-18s 才呈现，dismissal 动画早已结束，无呈现竞态。
        player.isLyricsPresented = false
        try? await Task.sleep(for: .milliseconds(600))
        print("HARNESS lyricsImmersiveProbe restored: awake=\(UIApplication.shared.isIdleTimerDisabled) videoPlaying=\(player.mode == .video && player.isPlaying)"); fflush(stdout)
        player.note("lyrics immersive probe restored")
    }

    /// 23-recap: self-driven probe on the recap sheet (YouTube Music's
    /// Recap). Seeds the play tally and history with queue-resolvable
    /// bvids (so the rows render real titles, artists and durations, and
    /// the minutes card counts up), presents the sheet, writes its own
    /// marker so the capture freezes the seeded sheet, polls the ack, then
    /// restores both stores net-zero. Same no-reactivation sheet contract
    /// as 03/14/15: presenting after an in-flight re-activation would tear
    /// the sheet's composited surface (865df98), so the runner never
    /// re-launches for this round and the probe owns its marker window.
    func runRecapProbe() async {
        print("HARNESS recapProbe probe: seeding tally + history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldCounts = player.playCounts
        let oldRecent = player.recentBvids
        // Seed the tally from the live queue: 12/5/2 plays across up to
        // three distinct queued bvids. Queue-resolvable ids keep every
        // card meaningful — titles resolve, durations count into the
        // minutes estimate (12*duration + 5*duration + 2*duration > 0),
        // and nothing here depends on which tracks the runner's network
        // legs left in the queue. Stores and their private(set) mirrors
        // both go through the model's test-only entries — the view cannot
        // assign the mirrors directly, and store writes must land through
        // the same paths recordPlay maintains.
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(3)
        guard !seedBvids.isEmpty else {
            print("HARNESS recapProbe probe: empty queue, aborting seed"); fflush(stdout)
            return
        }
        let seedCounts: [Int] = [12, 5, 2]
        var tally: [String: Int] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            tally[bvid] = seedCounts[index]
        }
        // History stamps: today, yesterday, three days back — three
        // distinct calendar days inside the 7-day activity window.
        let now = Date()
        var history: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            history[bvid] = now.addingTimeInterval(Double(index) * -86400).timeIntervalSince1970
        }
        player.harnessSeedRecap(tally: tally, history: history)
        print("HARNESS recapProbe probe: seeded \(tally.count) tracks total=\(player.listenStatsTotal) minutes=\(player.listenStatsMinutes)"); fflush(stdout)
        // Present over the foreground player and freeze the seeded sheet.
        player.isRecapPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        print("HARNESS recapProbe probe: sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "23-recap")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("23-recap") { cont.resume() }
        }
        player.isRecapPresented = false
        // Net-zero restore of both stores plus the captured mirror
        // snapshot, all through the model's test-only entry, so the probe
        // leaves zero residue on either layer.
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: oldCounts, mirrorRecent: oldRecent)
        print("HARNESS recapProbe probe: restored tally exists=\(defaults.object(forKey: LocalPlayCounter.storageKey) != nil) history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil)"); fflush(stdout)
        player.note("recap probe restored")
    }

    /// 25-supermix: probe self-driven — seeds a like and a play tally
    /// from the live queue through the same stores the UI reads, opens
    /// the search sheet whose empty-query head shows the SupermixRow,
    /// writes the now- marker itself so the capture freezes the seeded
    /// row, polls the ack, then closes the sheet and restores the like
    /// + tally net-zero inside the probe (a like is its own inverse —
    /// toggle only if the seed added it; the tally reverts from the
    /// saved pre-state). No network legs run here, so 20s is the outer
    /// deadline before the result write.
    func runSupermixProbe() async {
        let defaults = UserDefaults.standard
        let likedBvid = player.queue.first?.bvid ?? ""
        let tallyBvid = player.queue.count > 1 ? player.queue[1].bvid : likedBvid
        guard !likedBvid.isEmpty else {
            print("HARNESS supermixProbe probe: empty queue, aborting seed"); fflush(stdout)
            return
        }
        let wasLiked = player.likedBvids.contains(likedBvid)
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldCounts = player.playCounts
        print("HARNESS supermixProbe probe: pre-state wasLiked=\(wasLiked) tally key=\(oldTally != nil) queue=\(player.queue.count)"); fflush(stdout)
        player.harnessSeedSupermix(likedBvid: likedBvid, tallyBvid: tallyBvid, tallyCount: 7)
        print("HARNESS supermixProbe probe: seeded liked=\(likedBvid) tally=\(tallyBvid)x7 pool=\(player.supermixBvids.count) rolls=\(player.supermixRolls)"); fflush(stdout)
        // 换一批 without UI: the roll counter bumps and the pool stays
        // non-empty — the model path SupermixRow's context menu drives.
        player.rerollSupermix()
        print("HARNESS supermixProbe probe: rerolled rolls=\(player.supermixRolls) pool=\(player.supermixBvids.count)"); fflush(stdout)
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS supermixProbe probe: search sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "25-supermix")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("25-supermix") { cont.resume() }
        }
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Net-zero restore: the tally reverts from the saved pre-state in
        // the store first, then the mirrors revert through the model's
        // harness method — the view cannot write the private(set) mirrors
        // directly (CI 47618376981).
        if let oldTally { defaults.set(oldTally, forKey: LocalPlayCounter.storageKey) }
        else { defaults.removeObject(forKey: LocalPlayCounter.storageKey) }
        player.harnessRestoreSupermix(likedBvid: likedBvid, wasLiked: wasLiked,
                                      mirrorCounts: oldCounts)
        print("HARNESS supermixProbe probe: restored liked contains=\(player.likedBvids.contains(likedBvid)) tally key=\(defaults.object(forKey: LocalPlayCounter.storageKey) != nil) rolls=\(player.supermixRolls)"); fflush(stdout)
        player.note("supermix probe restored")
    }

    /// 26-history-page: probe self-driven — seeds the play-history store
    /// with forged timestamps across the 今天/昨天/本周 buckets (from the
    /// live queue so titles resolve), opens the library sheet then the
    /// History page over it (the user path the library's 播放历史 row
    /// drives), writes the now- marker itself so the capture freezes the
    /// seeded page, polls the ack, then dismisses in presentation order
    /// and restores the store net-zero through the model's harness method.
    /// No network legs run here, so 20s is the outer deadline before the
    /// result write.
    func runHistoryPageProbe() async {
        print("HARNESS historyPageProbe probe: seeding history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(4)
        guard seedBvids.count >= 2 else {
            print("HARNESS historyPageProbe probe: queue too small, aborting seed"); fflush(stdout)
            return
        }
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -86400 - 3600, -3 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        // One queue-orphan entry with a record-time snapshot title AND
        // cover, so the capture freezes the 快照 branch of historyRow too —
        // the stored title/pic a track keeps after leaving the queue
        // (feature 28/29/30). The bvid must stay OFF the queue: BV1d6Et6WE8E
        // is the sample track's own id, and seeding it here only overwrote
        // that queue row's timestamp — historyRow kept resolving the entry
        // through the queue and the snapshot branch never rendered.
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        player.harnessSeedHistoryPage(entries: entries)
        let buckets = LocalPlayHistory.groups(from: player.lastPlayedTable)
        print("HARNESS historyPageProbe probe: seeded \(entries.count) entries buckets=\(buckets.map(\.label))"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS historyPageProbe probe: history page settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "26-history-page")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("26-history-page") { cont.resume() }
        }
        // Dismiss in presentation order (history over library) before the
        // restore, so the seeded page is never up while its store reverts.
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        print("HARNESS historyPageProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) recent=\(player.recentBvids.count)"); fflush(stdout)
        player.note("history page probe restored")
    }

    /// 27-search-history: probe self-driven — saves two recent-search terms
    /// into the store the search sheets read at init, presents the search
    /// sheet whose empty-query head freezes the 最近搜索 rows with their
    /// per-row ✕ buttons (feature 31), polls the ack, then closes the
    /// sheet and restores the store net-zero from the saved pre-state
    /// (the earlier search steps leave real terms behind, so the restore
    /// must put them back verbatim). No network legs run in the probe
    /// body, so 20s is the outer deadline before the result write.
    func runSearchHistoryProbe() async {
        let oldHistory = searchHistory.terms
        print("HARNESS searchHistoryProbe probe: pre-state terms=\(LocalSearchHistory.all().count)"); fflush(stdout)
        searchHistory.terms = ["周杰伦 晴天", "陈奕迅 十年"]
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS searchHistoryProbe probe: search sheet settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "27-search-history")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("27-search-history") { cont.resume() }
        }
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        searchHistory.terms = oldHistory
        print("HARNESS searchHistoryProbe probe: restored terms=\(LocalSearchHistory.all().count)"); fflush(stdout)
        player.note("search history probe restored")
    }

    /// 28-history-search: probe self-driven — arms the query string the
    /// History page's onAppear reads into its local search field (the
    /// 06-queue-filter pattern — the probe can't type into the presented
    /// sheet), so the capture freezes YTM's flat 结果 list instead of the
    /// bucketed mode: the search field holding the query, the matching
    /// rows, the bucket headers gone. Seeding mirrors 26 (bucketed
    /// history from the queue + the orphan snapshot row, so the filter
    /// must see the stored snapshot title too — the query 快照 matches
    /// only that row), polls the ack, then restores net-zero and clears
    /// the query flag. No network legs, 20s outer window.
    func runHistorySearchProbe() async {
        print("HARNESS historySearchProbe probe: seeding history from queue"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let seedBvids = Array(Dictionary(player.queue.map { ($0.bvid, true) }, uniquingKeysWith: { first, _ in first }).keys).sorted().prefix(4)
        guard seedBvids.count >= 2 else {
            print("HARNESS historySearchProbe probe: queue too small, aborting seed"); fflush(stdout)
            return
        }
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -86400 - 3600, -3 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        player.harnessSeedHistoryPage(entries: entries)
        player.harnessHistorySearchQuery = "快照"
        print("HARNESS historySearchProbe probe: seeded \(entries.count) entries, query armed"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS historySearchProbe probe: history page settle elapsed, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "28-history-search")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("28-history-search") { cont.resume() }
        }
        // Dismiss in presentation order (history over library) before the
        // restore, so the seeded page is never up while its store reverts.
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        player.harnessHistorySearchQuery = nil
        print("HARNESS historySearchProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) query=\(player.harnessHistorySearchQuery ?? "nil")"); fflush(stdout)
        player.note("history search probe restored")
    }

    // 30-scheme: 外观切换的净零探测——setAppearance 存浅色（模型驱动重着色,
    // 34 的 @AppStorage 版在已挂载面上失活, 30 截图冻在深色）→ probe 内自驱
    // marker, ack 后把 tag 原样写回并把 player.appearance 拨回同款（nil 即
    // 移除, 存储净零, 后续快照保持 dark 基线）; 本体无网络腿无导航, 20s 外窗
    // 足够。浅色是否真的落到像素上由截图目检裁决, 这里先钉模型态。
    func runColorSchemeProbe() async {
        print("HARNESS colorSchemeProbe probe: saving old tag, flipping to light"); fflush(stdout)
        let oldTag = UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey)
        player.setAppearance(.light)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // feat 36: the tag alone is not the acceptance — the chrome sheet
        // must REPAINT. Present the queue sheet while light is live so the
        // capture freezes its light surface (the same sheet 04 freezes in
        // the default dark).
        print("HARNESS colorSchemeProbe probe: light settled model=\(player.appearance.label) tag=\(UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey) ?? "nil"), presenting queue sheet"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS colorSchemeProbe probe: queue sheet presented, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "30-scheme")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("30-scheme") { cont.resume() }
        }
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        if let oldTag {
            UserDefaults.standard.set(oldTag, forKey: LocalColorSchemeStore.storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: LocalColorSchemeStore.storageKey)
        }
        player.appearance = LocalColorSchemeStore.option(fromTag: oldTag ?? "")
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS colorSchemeProbe probe: restored tag=\(UserDefaults.standard.string(forKey: LocalColorSchemeStore.storageKey) ?? "nil") model=\(player.appearance.label)"); fflush(stdout)
        player.note("scheme probe restored")
    }

    // 31-playlist-select: 歌单多选的净零探测——saveQueueAsPlaylist 种"多选演练"
    // (队列本尊, 碰不到存储里的既有歌单), drill 键让 PlaylistDetailView 的
    // onAppear 直接进入多选并勾前两行 (31 截图冻结 勾圈+批量 pills+已选 2
    // 工具栏), ack 后移除前两首并删除演练歌单。
    func runPlaylistSelectProbe() async {
        let seedName = "多选演练"
        print("HARNESS playlistSelectProbe probe: arming drill, seeding playlist"); fflush(stdout)
        player.harnessPlaylistSelectDrill = true
        player.harnessPlaylistDetailName = seedName
        player.saveQueueAsPlaylist(named: seedName)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS playlistSelectProbe probe: playlist \(seedName) rows=\(player.playlistTracks(name: seedName).count), presenting detail"); fflush(stdout)
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS playlistSelectProbe probe: detail presented drill=\(player.harnessPlaylistSelectDrill), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "31-playlist-select")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("31-playlist-select") { cont.resume() }
        }
        let checked = Set(player.playlistTracks(name: seedName).prefix(2).map(\.bvid))
        let removed = player.removePlaylistTracks(name: seedName, ids: checked)
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.deletePlaylist(seedName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS playlistSelectProbe probe: removed=\(removed) expected=2, playlist deleted, drill=\(player.harnessPlaylistSelectDrill)"); fflush(stdout)
        player.note("select probe restored")
    }

    // 60-library-multiselect: 曲库多选的净零探测——快照预态后 harnessSeedQueue
    // 种 5 行免挂流队列 (playing=2), 开曲库 sheet, drill 键让 LibraryView 的
    // onAppear 直接进入多选并勾前两行 (60 截图冻结 勾圈+批量 pills), ack 后
    // removeQueueIndices 移出 {0,1} (playing=2 剔除保护, count 5→3, 游标
    // 2→0), harnessRestoreQueue 还原预态, finishSmoke 随单点兜底铁律移到本
    // probe 的自身完成路径 (dfef762, 57 的终写移交); 本体无网络腿。
    func runLibrarySelectProbe() async {
        // Same serialization contract as 61/49: the +3s dispatch fires while
        // 57 still runs, so the probe gates on 57 before touching the
        // queue. 47928957776 proved the wait is load-bearing: without it
        // 60+61 raced ahead of the 49-57 chain, done.txt landed early and
        // exit(0) killed the eight in-flight tail windows (41/49
        // screenshots, missing 49-video-gravity .. 57-captions).
        // Two-gate handoff (CI 47941000118): the capture ack
        // ack-57-captions is the same file 57's own waitForAck polls, so
        // gating on it resumed 60 at the same instant 57's restore leg
        // started — 60's seed raced 57's restore across await points. 57
        // writes the 57-captions-restored marker after its restore, and
        // this probe gates on that instead.
        print("HARNESS librarySelectProbe probe: waiting for 57 restored"); fflush(stdout)
        // Budget: all three tail windows anchor at 56's +3 dispatch, so this
        // wait starts while the whole 37→56 middle chain (~60s and growing
        // with chain length) is still draining — the default 240-retry (60s)
        // budget expired marginally in CI 47933830335 and 60/61 degraded
        // into parallel queue mutation at the same instant (Index out of
        // range, done.txt never landed). 960s (3840×0.25s) outruns the
        // runner's 900s loop, so degradation is unreachable within a run; a
        // true stall fails cleanly via done.txt-never-appeared forensics.
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("57-captions-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS librarySelectProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), arming drill"); fflush(stdout)
        player.harnessLibrarySelectDrill = true
        player.harnessSeedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS librarySelectProbe probe: queue seeded count=\(player.queue.count) playing=\(player.queueIndex), presenting library"); fflush(stdout)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS librarySelectProbe probe: library presented drill=\(player.harnessLibrarySelectDrill), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "60-library-multiselect")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("60-library-multiselect") { cont.resume() }
        }
        player.removeQueueIndices(indices: [0, 1])
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLibrarySelectDrill = false
        let finalCount = player.queue.count
        print("HARNESS librarySelectProbe probe: removed=2 expected=2, restored rows=\(finalCount) expected=\(preRows.count), drill=\(player.harnessLibrarySelectDrill)"); fflush(stdout)
        player.note("library select probe restored")
        // Gate 1 of the two-gate handoff (see runSubtitleProbe): 61 gates on
        // this restored marker, not on ack-60-library-multiselect, which
        // would resume both windows at once (61's gate vs this restore leg).
        TestHarness.writeMarker(mode: "smoke", name: "60-library-multiselect-restored")
        // 61's tail window owns done.txt now (smoke-tail-window rule:
        // single-point finalizer) — this probe just reports its restore.
    }

    // 61-multiselect-download: 批量下载 pill 的净零探测——复用 60 的 drill
    // 种子 (harnessSeedQueue 种 5 行免挂流队列 playing=2 → 曲库 sheet 直入
    // 多选勾前两行), marker 冻结三 pills 后 probe 调 player.downloadSelected
    // ([0,1]):下载漏斗 downloadAudio 对 cid=0 行 has=false→惰性 false, 在
    // pendingAudioDownloads 之前短路, 断言 pendingDownloadCount 全程 0
    // (net-zero 网络证据) + toast 计尝试数入 note 链; 还原预态后 finishSmoke
    // 从 60 移交 (TestHarness 三签名契约, 单点兜底)。
    func runMultiselectDownloadProbe() async {
        // Serializes with 60's probe: both tail windows fight over the
        // same drill sheet, and rewriting the queue under 60's live drill
        // left the earlier probe's restore leg fighting a shifted queue
        // (CI 47671551568's cross-probe race). Waiting for 60's restored
        // marker makes the tail probes strictly sequential.
        print("HARNESS multiselectDownloadProbe probe: waiting for 60 restored"); fflush(stdout)
        // Same deep-drain budget as 60 (see runLibrarySelectProbe): this
        // wait also anchors at 56's block, and both tail waits expiring
        // together is what ran the two probes in parallel in
        // CI 47933830335 (Index out of range crash). Two-gate handoff
        // (CI 47941000118): the capture ack would resume 61 at the same
        // instant 60's restore leg starts — gate on 60's restored marker
        // instead so the seed below never races it.
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("60-library-multiselect-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS multiselectDownloadProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), arming drill"); fflush(stdout)
        player.harnessLibrarySelectDrill = true
        player.harnessSeedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let pendingBefore = player.pendingDownloadCount
        print("HARNESS multiselectDownloadProbe probe: library presented drill=\(player.harnessLibrarySelectDrill), pending=\(pendingBefore), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "61-multiselect-download")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("61-multiselect-download") { cont.resume() }
        }
        // The funnel over the drill's checked rows: both are cid=0 seeded
        // rows, so each downloadAudio call returns false lazily before the
        // pending table — the batch must not grow it (zero network legs).
        player.downloadTracks(player.selectedQueueTracks(Set(player.queueRowIDs.prefix(2))))
        try? await Task.sleep(nanoseconds: 800_000_000)
        let pendingAfter = player.pendingDownloadCount
        print("HARNESS multiselectDownloadProbe probe: downloaded 2, pending \(pendingBefore)->\(pendingAfter) expected 0->0, toast=已加入 2 首下载"); fflush(stdout)
        player.note("download probe pending \(pendingBefore)->\(pendingAfter)")
        player.removeQueueIndices(indices: [0, 1])
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLibrarySelectDrill = false
        let finalCount = player.queue.count
        print("HARNESS multiselectDownloadProbe probe: removed=2 expected=2, restored rows=\(finalCount) expected=\(preRows.count), drill=\(player.harnessLibrarySelectDrill)"); fflush(stdout)
        player.note("download probe restored")
        // Gate 1 of the two-gate handoff (see runLibrarySelectProbe): 62
        // gates on this restored marker, not on ack-61-multiselect-download,
        // which would resume both windows at once (61's gate vs this restore
        // leg).
        TestHarness.writeMarker(mode: "smoke", name: "61-multiselect-download-restored")
        // 62's tail window owns done.txt now (smoke-tail-window rule:
        // single-point finalizer) — this probe just reports its restore.
    }

    // 62-shuffle-all: 曲库「随机播放全部」按钮的真流探测——种 6 行同真实
    // cid 的种子队列 (同 03-lyrics 的挂载路由, 首行挂载必成, 无曲终无失败
    // 连跳), 曲库 sheet 冻结按钮 marker 后 ack, probe 走真路径
    // 随机播放保留原列表，当前曲应是播放顺序中的第一行。
    // 还原预态 (track 快照回挂) 后 finishSmoke 从 61 移交 (TestHarness 签名
    // 契约, 单点兜底)。
    func runShuffleAllProbe() async {
        // Serializes with 61's probe (two-gate handoff, CI 47941000118):
        // the +3s dispatch fires while 61 still runs, so gate on 61's
        // restored marker — the capture ack would resume this window at the
        // same instant 61's restore leg started. Deep-drain budget 960s
        // (see runLibrarySelectProbe).
        print("HARNESS shuffleAllProbe probe: waiting for 61 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("61-multiselect-download-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS shuffleAllProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding real-cid queue"); fflush(stdout)
        player.harnessSeedShuffleQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seededTitles = Set(player.queue.map(\.title))
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let seededCount = player.queue.count
        print("HARNESS shuffleAllProbe probe: library presented queue=\(seededCount), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "62-shuffle-all")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("62-shuffle-all") { cont.resume() }
        }
        // Real mount leg: playLibraryShuffled takes over with a real-cid
        // track via the same resolve path as 03-lyrics (trackEnd failure
        // advance has never reproduced in-device; if it did, the network leg
        // budget here is the existing chain timeout, not a new one).
        let preTrack = player.track
        let beforeCount = player.queue.count
        await player.playLibraryShuffled(indices: Array(0..<beforeCount))
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let afterCount = player.queue.count
        let idx = player.queueIndex
        let order = player.queuePlaybackOrder
        let sameSet = Set(player.queue.map(\.title)) == seededTitles
        let shuffled = player.isShuffle && order.first == idx && order.sorted() == Array(player.queue.indices)
        print("HARNESS shuffleAllProbe probe: index=\(idx) rows \(beforeCount)->\(afterCount), sameSet=\(sameSet) shuffled=\(shuffled), track=\(player.track.title)"); fflush(stdout)
        player.note("shuffle all probe idx=\(idx) rows=\(afterCount) sameSet=\(sameSet) shuffled=\(shuffled)")
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let finalCount = player.queue.count
        print("HARNESS shuffleAllProbe probe: restored rows=\(finalCount) expected=\(preRows.count)"); fflush(stdout)
        player.note("shuffle all probe restored")
        // Two-gate handoff: 63's probe gates on this marker instead of the
        // capture ack, so its seed can't race this restore leg (CI
        // 47941000118). The single finalizer moved to runDedupeProbe
        // (dfef762 contract) — done.txt only after the last window's own
        // restore, never from a concurrent timer (47722516304).
        TestHarness.writeMarker(mode: "smoke", name: "62-shuffle-all-restored")
    }

    // 63-dedupe: 队列去重的净零探测——等 62 的 restored marker 串行化 (双门
    // 契约), 种 6 行免挂流队列 (row2 复用 row0 的 bvid, 唯一一处重复), 开
    // 队列 sheet 冻结「去重」按钮 marker 后 ack, 走 model 漏斗
    // deduplicateQueue (plan→removeQueueIndices, 零网络腿): 断言 count 6→5、
    // 游标不动 (在播行保留槽位)、移除后 bvid 无重复 (移走的是首现之外的那
    // 份) + toast 落 note 链; 还原预态 (track 快照回挂) 后双门分离写
    // 63-dedupe-restored marker, finishSmoke 从 62 再移交到 65
    // (dfef762 契约, 单点兜底)。
    func runDedupeProbe() async {
        // Serializes with 62's probe (two-gate handoff, CI 47941000118):
        // the +3s dispatch fires while 62 still runs, so gate on 62's
        // restored marker — the capture ack would resume this window at
        // the same instant 62's restore leg started. Deep-drain budget
        // 960s (see runLibrarySelectProbe).
        print("HARNESS dedupeProbe probe: waiting for 62 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("62-shuffle-all-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS dedupeProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding duplicate queue"); fflush(stdout)
        player.harnessSeedDedupeQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seededCount = player.queue.count
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        print("HARNESS dedupeProbe probe: queue presented count=\(seededCount), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "63-dedupe")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("63-dedupe") { cont.resume() }
        }
        let preTrack = player.track
        let toast = player.deduplicateQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let afterCount = player.queue.count
        let idx = player.queueIndex
        let bvids = player.queue.map(\.bvid)
        let unique = Set(bvids).count == bvids.count
        print("HARNESS dedupeProbe probe: rows \(seededCount)->\(afterCount) expected \(seededCount - 1), index=\(idx) expected 0, unique=\(unique), toast=\(toast ?? "nil")"); fflush(stdout)
        player.note("dedupe probe rows=\(afterCount) idx=\(idx) unique=\(unique) toast=\(toast ?? "nil")")
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let finalCount = player.queue.count
        print("HARNESS dedupeProbe probe: restored rows=\(finalCount) expected=\(preRows.count)"); fflush(stdout)
        player.note("dedupe probe restored")
        // Two-gate handoff: 65's probe gates on this marker instead of
        // the capture ack, so its seed can't race this restore leg (CI
        // 47941000118). The single finalizer moved to runFavImportProbe
        // (dfef762 contract) — done.txt only after the last window's own
        // teardown, never from a concurrent timer (47722516304).
        TestHarness.writeMarker(mode: "smoke", name: "63-dedupe-restored")
    }

    func runFavImportProbe() async {
        print("HARNESS favImportProbe probe: waiting for 63 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("63-dedupe-restored", retries: 7200) { cont.resume() }
        }
        // Same stale-state defense as the queue seeds: a previous run's
        // probe playlist would break the exact-order assertion, and
        // UserDefaults outlives the app process.
        let folder = "收藏夹 favprobe"
        LocalPlaylistStore.delete(folder)
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let items = player.harnessSeedFavImportQueue()
        defer { TestHarness.harnessOffsitePageList = nil }
        let expected = ["BVfav0", "BVfav1", "BVfav2"]
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.isFavImportPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let seeded = player.queue.map(\.bvid)
        let seededOK = seeded == ["BVfav0", "BVfav1", "BVfav2"]
        player.note("fav import probe seeded=\(seededOK) queue=\(player.queue.count)")
        print("HARNESS favImportProbe probe: seeded=\(seededOK) queue=\(player.queue.count), sheets up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "65-fav-import")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("65-fav-import") { cont.resume() }
        }
        let added = await player.applyFavImport(items: items, folderTitle: folder)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let stored = LocalPlaylistStore.playlists().first { $0.name == folder }?.bvids ?? []
        let orderOK = added == 3 && stored == expected && player.libraryTrack(bvid: "BVfav1", cid: 4) != nil
        let queueUntouched = player.queue.map(\.bvid) == ["BVfav0", "BVfav1", "BVfav2"]
        let fakeQueued = player.queue.contains(where: { $0.bvid == "BVfavfake" })
        let readded = await player.applyFavImport(items: items, folderTitle: folder)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterMerge = LocalPlaylistStore.playlists().first { $0.name == folder }?.bvids ?? []
        let mergeOK = readded == 0 && afterMerge == expected
        print("HARNESS favImportProbe probe: added=\(added) order=\(orderOK) queueOk=\(queueUntouched) fakeQueued=\(fakeQueued) readded=\(readded) merge=\(mergeOK) fakeStored=\(afterMerge.contains("BVfavfake"))"); fflush(stdout)
        player.note("fav import probe added=\(added) order=\(orderOK) queueOk=\(queueUntouched) merge=\(mergeOK)")
        player.isFavImportPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        // Teardown: drop the probe playlist, then hand the queue back to
        // exactly what 64's window left behind (same restore contract as
        // the dedupe probe).
        LocalPlaylistStore.delete(folder)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS favImportProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count)"); fflush(stdout)
        player.note("fav import probe restored")
        // 66's tail window gates on this restored marker (two-gate
        // contract): the ack file released this probe's restore above, and
        // this marker releases 66's seed — same handoff split as 64→65.
        // done.txt moves with the finalizer: 66's probe writes it on its
        // own teardown path (dfef762), so this probe ends at the marker.
        TestHarness.writeMarker(mode: "smoke", name: "65-fav-import-restored")
    }

    // 66-liked-page: 喜欢的歌曲集合页的净零探测——等 65 的 restored marker
    // 串行化 (双门契约), harnessClearLikes 清跨 launch 残留 (UserDefaults
    // 活过 app 进程, 64 同款防御) 后快照队列预态, harnessSeedLikedQueue 种
    // 3 行真 cid 免挂流队列 (bvid BVlike0/1/2, 真挂载走 03-lyrics 路由),
    // 逐条 toggleLike(bvid:) 留痕: 镜像 3 行 + 存储序最新优先
    // (BVlike2→BVlike1→BVlike0) + 标题快照 like0/1/2, 开曲库 sheet 再叠
    // LikedSongsPage 冻结集合页 marker (零网络腿); ack 后 playLikedSongs
    // 走真挂载接管 (playlistOrder 按 like 序重排队列 BVlike2 首 + 游标 0,
    // 唯一网络腿 ~20s), 移出/收回往返断言存储序重排 (BVlike1 跳首) +
    // 镜像同步; harnessClearLikes + 快照还原 (track 快照回挂) 后
    // finishSmoke 单点兜底从 65 移交到本 probe 的自身完成路径 (dfef762
    // 契约)。
    func runLikedProbe() async {
        print("HARNESS likedProbe probe: waiting for 65 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("65-fav-import-restored", retries: 7200) { cont.resume() }
        }
        // Same stale-state defense as the queue seeds: a previous run's
        // liked rows would break the newest-first assertion, and
        // UserDefaults outlives the app process.
        player.harnessClearLikes()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // Toggle in 0→1→2 order: the store is newest-first, so the page
        // renders BVlike2 at the top and the takeover mounts BVlike2 (its
        // real cid resolves the pagelist hop inside 03-lyrics' route).
        player.toggleLike(bvid: "BVlike0")
        player.toggleLike(bvid: "BVlike1")
        player.toggleLike(bvid: "BVlike2")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let likesOK = player.likedBvids.count == 3
            && LocalLikeStore.ordered() == ["BVlike2", "BVlike1", "BVlike0"]
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.isLikedPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let titlesOK = LocalLikeStore.title(for: "BVlike0") == "like0"
            && LocalLikeStore.title(for: "BVlike2") == "like2"
        player.note("liked probe likes=\(likesOK) titles=\(titlesOK) page=\(player.isLikedPresented)")
        print("HARNESS likedProbe probe: likes=\(likesOK) titles=\(titlesOK), page up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "66-liked-page")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("66-liked-page") { cont.resume() }
        }
        // Pass 1: takeover — playlistOrder reorders the queue into the
        // like order (BVlike2 first) and queueIndex pins the top row; the
        // mount rides the seeded real cid over 03-lyrics' route.
        await player.playLikedSongs()
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let takeoverOK = player.queueIndex == 0
            && player.queue.map(\.bvid) == ["BVlike2", "BVlike1", "BVlike0"]
        // Pass 2: unlike/re-like round trip — the re-like rewrites the
        // store order (BVlike1 jumps to the front) and the mirror follows.
        player.toggleLike(bvid: "BVlike1")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let unlikeOK = player.likedBvids.count == 2
            && !LocalLikeStore.ordered().contains("BVlike1")
        player.toggleLike(bvid: "BVlike1")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let relikeOK = player.likedBvids.count == 3
            && LocalLikeStore.ordered() == ["BVlike1", "BVlike2", "BVlike0"]
        print("HARNESS likedProbe probe: takeover=\(takeoverOK) unlike=\(unlikeOK) relike=\(relikeOK) index=\(player.queueIndex) q=\(player.queue.count)"); fflush(stdout)
        player.note("liked probe takeover=\(takeoverOK) unlike=\(unlikeOK) relike=\(relikeOK)")
        player.isLikedPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        // Teardown: clear the likes, then hand the queue back to exactly
        // what 65's window left behind (same restore contract as the
        // fav-import probe).
        player.harnessClearLikes()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS likedProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count)"); fflush(stdout)
        player.note("liked probe restored")
        // 67's tail window gates on this restored marker (two-gate
        // contract): the ack file released this probe's restore above, and
        // this marker releases 67's seed — same handoff split as 64→65.
        // done.txt moves with the finalizer: 67's probe writes it on its
        // own teardown path (dfef762), so this probe ends at the marker.
        TestHarness.writeMarker(mode: "smoke", name: "66-liked-page-restored")
    }

    /// 68-cover (feat 68 歌单自定义封面): the harness clears stale covers,
    /// creates a probe playlist through the same LocalPlaylistStore the
    /// library sheet reads, and sets its cover URL through the row-menu
    /// path (mirror refresh, zero network legs), then opens the playlist
    /// detail harness sheet so the capture freezes the hero's 92pt cover
    /// rendering the custom URL. After the ack the blank-value net-zero
    /// clear drops the
    /// entry, the probe playlist is removed, and the queue snapshot is
    /// restored. 本体无网络腿 (66 的免挂流契约)。
    func runCoverProbe() async {
        // Serialization contract: the +3s dispatch fires while 66 still
        // holds its ack, so the probe waits for 66's restored marker
        // before touching any model state.
        print("HARNESS coverProbe probe: waiting for 66 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("66-liked-page-restored", retries: 7200) { cont.resume() }
        }
        // Same stale-state defense as the likes seeds: a previous
        // run's cover entries would break the mirror assertions, and
        // UserDefaults outlives the app process.
        player.harnessClearPlaylistCovers()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // Create the probe playlist through the store half the library
        // sheet reads (LocalPlaylistStore.create), then set its cover
        // through the same store path the row menu drives (setPlaylistCover
        // → LocalPlaylistCoverStore + mirror refresh), so every cover
        // render site re-evaluates through the single-element slots fill.
        let playlistName = "probe 封面歌单"
        LocalPlaylistStore.create(playlistName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // The cover URL has to render for the capture to prove anything:
        // a remote URL would show the gray placeholder on a failed fetch
        // (and adds a network leg), so the probe paints a solid blue PNG
        // into the app's tmp dir and points the cover at it. AsyncImage
        // loads file:// URLs through URLSession, so the row's four
        // quadrants fill with the same image — visually distinct from
        // both the placeholder and the music.note.list glyph.
        let fixtureURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("probe-cover.png")
        let rendered = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { ctx in
            UIColor.systemBlue.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }
        try? rendered.pngData()?.write(to: fixtureURL)
        let fixtureWritten = FileManager.default.fileExists(atPath: fixtureURL.path)
        let coverURL = fixtureURL.absoluteString
        player.setPlaylistCover(coverURL, for: playlistName)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let setOK = fixtureWritten
            && player.playlistCovers.count == 1
            && player.playlistCovers[playlistName] == coverURL
            && player.playlistCoverURL(for: playlistName) == URL(string: coverURL)
        // Present the detail page through the 31-playlist-select harness
        // sheet — the hero's 92pt PlaylistCover sits at the top of the
        // page, guaranteed in frame (the library sheet's 歌单 section sits
        // below scrolled sections, so its row would capture out of view).
        player.harnessPlaylistDetailName = playlistName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("cover probe set=\(setOK) rows=\(player.playlistCovers.count)")
        print("HARNESS coverProbe probe: set=\(setOK) rows=\(player.playlistCovers.count), detail up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "68-cover")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("68-cover") { cont.resume() }
        }
        // Pass 1: net-zero blank clear — the store swallows a blank URL,
        // so the entry drops and the hero falls back to its default
        // collage/placeholder. Captured while the sheet is still up: the
        // hero re-renders from the empty mirror in the same pass.
        player.setPlaylistCover("", for: playlistName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let netZeroOK = player.playlistCovers.isEmpty
            && player.playlistCoverURL(for: playlistName) == nil
        print("HARNESS coverProbe probe: netZero=\(netZeroOK)"); fflush(stdout)
        player.note("cover probe netZero=\(netZeroOK)")
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        // Teardown: remove the probe playlist, then hand the queue back to
        // exactly what 66's window left behind (same snapshot-restore
        // contract).
        LocalPlaylistStore.delete(playlistName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS coverProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlists clean=\(player.playlistCovers.isEmpty)"); fflush(stdout)
        player.note("cover probe restored")
        // 69-merge 的尾窗 gate 在这个 restored marker 上: ack 文件刚放行
        // 本 probe 的 restore, 这个 marker 放行下一窗的 seed——双门分离
        // 契约。done.txt 随 finalizer 走: 由 69 的 probe 完成路径写
        // (dfef762), 本 probe 已止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "68-cover-restored")
    }

    /// 69-merge (feat 69 歌单合并): the harness deletes stale probe
    /// playlists, seeds a 3-row real-cid stream-free queue, and creates
    /// two probe playlists through the same LocalPlaylistStore the
    /// library sheet reads — the target holds rows 0+1 while the source
    /// holds row 2 plus row 0 again, so the merge has exactly one
    /// duplicate to skip and one genuine row to join. The merge runs
    /// through the same model wrapper the confirmation sheet drives
    /// (mirror refresh, zero network legs) and the detail harness sheet
    /// freezes the merged three-row list at the marker. After the ack
    /// both probe playlists are removed and the queue snapshot is
    /// restored. 本体无网络腿 (66/67/68 的免挂流契约)。
    func runMergeProbe() async {
        // Same serialization contract as 68: the +3s dispatch fires while
        // 68 still holds its ack, so the probe waits for 68's restored
        // marker before touching any model state.
        print("HARNESS mergeProbe probe: waiting for 68 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("68-cover-restored", retries: 7200) { cont.resume() }
        }
        // Same stale-state defense as the covers probe: a previous run's
        // probe playlists would break the mirror assertions, and
        // UserDefaults outlives the app process (delete on an unknown
        // name is a no-op).
        let targetName = "probe 合并目标"
        let sourceName = "probe 合并源"
        LocalPlaylistStore.delete(targetName)
        LocalPlaylistStore.delete(sourceName)
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // A short seed would index out of bounds below; park the
            // chain (marker + finalizer) instead of dying silently — a
            // dead probe leaves no marker and every later gate would
            // burn its retry budget against a timeout.
            player.note("merge probe seed short=\(seedBvids.count)")
            print("HARNESS mergeProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "69-merge-restored")
            // The finalizer lives in 70's probe now (dfef762 hand-off):
            // parking this window still releases 70 through the restored
            // marker, and its own seed guard finishes the run if it dies.
            return
        }
        // Create both lists through the store half the library sheet
        // reads, in the order the merge must preserve: target rows first,
        // then the source's genuinely new row rides after them.
        LocalPlaylistStore.create(targetName)
        LocalPlaylistStore.append(bvids: [seedBvids[0], seedBvids[1]], name: targetName)
        LocalPlaylistStore.create(sourceName)
        LocalPlaylistStore.append(bvids: [seedBvids[2], seedBvids[0]], name: sourceName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let targetBvids = player.playlists.first(where: { $0.name == targetName })?.bvids ?? []
        let seeded = targetBvids == [seedBvids[0], seedBvids[1]]
            && player.playlists.first(where: { $0.name == sourceName })?.bvids == [seedBvids[2], seedBvids[0]]
        // Merge through the model wrapper the confirmation sheet drives:
        // row 2 joins (row 0 is a duplicate the store skips), and the
        // source drops in the same store write. The wrapper refreshes
        // the playlists mirror, so every render site re-evaluates.
        let added = player.mergePlaylist(from: sourceName, into: targetName, deleteSource: true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterTarget = player.playlists.first(where: { $0.name == targetName })?.bvids ?? []
        let mergedOK = added == 1
            && afterTarget == [seedBvids[0], seedBvids[1], seedBvids[2]]
            && player.playlists.contains(where: { $0.name == sourceName }) == false
        // Present the merged list through the 31-playlist-select harness
        // sheet — the frozen capture shows the target's three rows in
        // target-order-then-source-order (the join result), zero network
        // legs (66/67 的免挂流契约).
        player.harnessPlaylistDetailName = targetName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("merge probe seeded=\(seeded) added=\(added) merged=\(mergedOK) rows=\(afterTarget.count)")
        print("HARNESS mergeProbe probe: seeded=\(seeded) added=\(added) merged=\(mergedOK), detail up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "69-merge")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("69-merge") { cont.resume() }
        }
        // Teardown: drop the sheet, remove both probe playlists (the
        // source is already gone when the merge landed; delete on an
        // unknown name is a no-op), then hand the queue back to exactly
        // what 68's window left behind (same restore contract).
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(targetName)
        LocalPlaylistStore.delete(sourceName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS mergeProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) probes clean=\(player.playlists.contains(where: { $0.name == targetName }) == false)"); fflush(stdout)
        player.note("merge probe restored")
        // 70+ (若有) 的尾窗 gate 在这个 restored marker 上: ack 文件刚放行
        // 本 probe 的 restore, 这个 marker 放行下一窗的 seed——双门分离
        // 契约。done.txt 随 finalizer 走: finalizer 已移交 70 的 probe
        // (dfef762), 68/69 的 probe 均止步于各自的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "69-merge-restored")
    }

    // 70-pin: 歌单置顶的净零探测 (feat 70)。等 69 的 restored marker 串
    // 行化 (双门契约); 删跨 launch 残留 probe 歌单——delete 摘在世 pin,
    // 孤儿 pin 显式 toggle 摘除, 再 refreshPlaylists 镜像归零; 种 3 行真
    // cid 免挂流队列取 bvid (行内容可挂载), 建 probe 电台 + probe 置顶
    // 两歌单各 1 行 (电 U+7535 < 置 U+7F6E, 未钉时电台在前——钉置顶即
    // 反转, 排序证据强); 走行菜单同款 togglePlaylistPin (store 翻转+
    // 镜像刷新+note 链)。呈现面选队列 sheet 的 歌单 末节 (PlaylistRow
    // 徽标+置顶序只在此渲染): 开 sheet 后 scrollFirstListToBottom 底部
    // 爬物化末节, 冻 70-pin marker (置顶领衔+pin.fill 徽标); ack 后同
    // 包装取消置顶, 顺序还原冻 70-unpin; 再 ack 后关 sheet+删两 probe
    // 歌单+快照还原队列, restored marker + finishSmoke 单点兜底从 69
    // 移交到本 probe (dfef762 契约)。本体零网络腿。
    func runPinProbe() async {
        // Same serialization contract as 69: the +3s dispatch fires while
        // 69 still holds its ack, so the probe waits for 69's restored
        // marker before touching any model state.
        print("HARNESS pinProbe probe: waiting for 69 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("69-merge-restored", retries: 7200) { cont.resume() }
        }
        // Same stale-state defense as the merge probe: a previous run's
        // probe playlists would break the order assertions, and UserDefaults
        // outlives the app process. delete consumes a live pin; an orphan
        // pin with no list behind it is dropped explicitly.
        let pinnedName = "probe 置顶"
        let otherName = "probe 电台"
        LocalPlaylistStore.delete(pinnedName)
        LocalPlaylistStore.delete(otherName)
        for name in [pinnedName, otherName] where PinnedPlaylistStore.isPinned(name) {
            PinnedPlaylistStore.toggle(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // A short seed would index out of bounds below; park the chain
            // (marker + finalizer) instead of dying silently — a dead probe
            // leaves no marker and every later gate would burn its retry
            // budget against a timeout.
            player.note("pin probe seed short=\(seedBvids.count)")
            print("HARNESS pinProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "70-pin-restored")
            TestHarness.finishSmoke()
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid, so the never-mounted rows stay
        // mount-safe (66/69 的免挂流契约).
        LocalPlaylistStore.create(otherName)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: otherName)
        LocalPlaylistStore.create(pinnedName)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: pinnedName)
        // Pin through the model wrapper the row menu drives: the store
        // flips and the mirror refreshes, so the section re-sorts with the
        // pinned row leading.
        let pinned = player.togglePlaylistPin(pinnedName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport, and the crawl
        // is the same primitive the history leg uses.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order = player.playlists.filter { $0.name == pinnedName || $0.name == otherName }.map(\.name)
        let pinnedOK = pinned && order == [pinnedName, otherName]
            && PinnedPlaylistStore.isPinned(pinnedName) && !PinnedPlaylistStore.isPinned(otherName)
        player.note("pin probe pinned=\(pinned) order=\(order.joined(separator: "＞")) ok=\(pinnedOK)")
        print("HARNESS pinProbe probe: pinned=\(pinned) order=\(order), sheet bottom, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "70-pin")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("70-pin") { cont.resume() }
        }
        // The round-trip half: the same wrapper flips the flag back and the
        // mirror re-sorts to plain name order — the second capture proves
        // unpinning restores the section.
        let unpinned = player.togglePlaylistPin(pinnedName)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let orderAfter = player.playlists.filter { $0.name == pinnedName || $0.name == otherName }.map(\.name)
        let unpinnedOK = unpinned == false && orderAfter == [otherName, pinnedName]
            && !PinnedPlaylistStore.isPinned(pinnedName)
        player.note("pin probe unpinned=\(unpinned) order=\(orderAfter.joined(separator: "＞")) ok=\(unpinnedOK)")
        print("HARNESS pinProbe probe: unpinned=\(unpinned) order=\(orderAfter), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "70-unpin")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("70-unpin") { cont.resume() }
        }
        // Teardown: drop the sheet, remove both probe playlists (their pins
        // died with them), then hand the queue back to exactly what 69's
        // window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(pinnedName)
        LocalPlaylistStore.delete(otherName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS pinProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) probes clean=\(player.playlists.contains(where: { $0.name == pinnedName || $0.name == otherName }) == false) pins clean=\(PinnedPlaylistStore.pinnedNames().filter { $0 == pinnedName || $0 == otherName }.isEmpty)"); fflush(stdout)
        player.note("pin probe restored")
        // 72+ (若有) 的尾窗 gate 在这个 restored marker 上: ack 文件刚放行
        // 本 probe 的还原, 这个 marker 放行下一窗的 seed——双门分离契约。
        // done.txt 随 finalizer 走: 单点兜底已移交 72 的自身完成路径
        // (dfef762 契约), 本 probe 的常规与停车路径都止步于各自的
        // marker。
        TestHarness.writeMarker(mode: "smoke", name: "70-pin-restored")
    }

    // 72-select: 队列多选批量收藏的净零探测——批量 pills 与勾选圈是
    // sheet 内的纯 UI 面（多选态由 harnessQueueSelectDrill 直落，双勾
    // 可见），预藏第 0 行走行菜单 toggleLike（UI 同路径）给计划一个
    // "已藏剔除"实证点：收藏 pill 走的 likeQueueBvids 按钉测计划只加
    // 不减，双勾 {0,1} 里预藏行被剔除，只有第 1 行入计划，liked 集合
    // 净增恰好 1。第二窗 72-unselect 拍批量收藏后的普通态（多选已退
    // 出、预藏行保持 liked）。队列/liked 双双快照还原：批量行与预藏行
    // 各 toggle 一次退回原集合（toggleLike 每次落笔后自刷 likedBvids
    // 镜像），队列走 harnessRestoreQueue 惯用法。finishSmoke 单点兜底
    // 从 70 移交到本 probe 的自身完成路径（dfef762 契约）。本体在
    // runQueueSelectProbe()。
    func runQueueSelectProbe() async {
        // Same serialization contract as 70: the +3s dispatch fires while
        // 70 still holds its ack, so the probe waits for 70's restored
        // marker before touching any model state (two-gate contract).
        print("HARNESS queueSelectProbe probe: waiting for 70 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("70-pin-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/71/72: restore, write the
            // restored marker (which opens 73's gate) and stop — 73 owns
            // the finalizer since the handover (dfef762 contract).
            player.note("queue select probe seed short=\(seedBvids.count)")
            print("HARNESS queueSelectProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "72-select-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the like store persists
        // across launches and 66-liked-page drives the same BVlike* rows,
        // so strip any seed-row residue first — the pre-like direction and
        // the batch plan then stay deterministic. Teardown adds the
        // stripped rows back, so a healthy (residue-free) chain is a
        // no-op loop either way.
        for bvid in seedBvids where LocalLikeStore.isLiked(bvid) {
            player.toggleLike(bvid: bvid)
        }
        // The restore target is the post-strip store: teardown re-adds
        // exactly the stripped rows, so the end state equals the pre-probe
        // state even on a dirty chain (and equals oldLiked verbatim on a
        // healthy one).
        let oldLiked = Set(LocalLikeStore.liked())
        // Pre-like the first checked row through the row menu's exact
        // path: the batch plan must then skip it (only-add), so the
        // double-checked pair {0,1} yields exactly one added like.
        player.toggleLike(bvid: seedBvids[0])
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessQueueSelectDrill = true
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let preLiked = LocalLikeStore.isLiked(seedBvids[0])
        player.note("queue select drill on preLiked=\(preLiked)")
        print("HARNESS queueSelectProbe probe: preLiked=\(preLiked), batch mode, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "72-select")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("72-select") { cont.resume() }
        }
        player.harnessQueueSelectDrill = false
        // The batch-like half: the 收藏 pill's exact funnel. The plan
        // drops the pre-liked row, so the liked set grows by exactly one
        // (row 1) while row 0 keeps its seeded like — the only-add proof.
        player.likeTrackRows(player.selectedQueueTracks(Set(player.queueRowIDs.prefix(2))))
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let addedOnly = Set(LocalLikeStore.liked()) == oldLiked.union([seedBvids[0], seedBvids[1]])
            && LocalLikeStore.isLiked(seedBvids[1])
            && !LocalLikeStore.isLiked(seedBvids[2])
        player.note("queue select liked +1 of 2 onlyAdd=\(addedOnly) count=\(LocalLikeStore.liked().count)")
        print("HARNESS queueSelectProbe probe: addedOnly=\(addedOnly), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "72-unselect")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("72-unselect") { cont.resume() }
        }
        // Teardown: unlike the batch row and the pre-liked row (each
        // toggle refreshes the likedBvids mirror), drop the sheet and
        // hand the queue back to what 71's window left.
        player.toggleLike(bvid: seedBvids[1])
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.toggleLike(bvid: seedBvids[0])
        try? await Task.sleep(nanoseconds: 300_000_000)
        // Re-add the residue rows stripped at entry, so the end store
        // matches the pre-probe store even on a dirty chain (empty loop
        // on a healthy one).
        for bvid in seedBvids where oldLiked.contains(bvid) {
            player.toggleLike(bvid: bvid)
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let likedClean = Set(LocalLikeStore.liked()) == oldLiked
        print("HARNESS queueSelectProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) likedClean=\(likedClean) liked=\(LocalLikeStore.liked().count) expected=\(oldLiked.count)"); fflush(stdout)
        player.note("queue select probe restored likedClean=\(likedClean)")
        // done.txt 随 finalizer 走: 从本 probe 移交到 73 (dfef762), 本
        // probe 止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "72-select-restored")
    }

    /// 73's double-tap-cover like probe: the tail window that owns the
    /// single finalizer. Waits for 72's restored marker (the two-gate
    /// handoff — the +3s dispatch fires while 72 still holds its ack),
    /// seeds the 3-row real-cid stream-free queue, strips seed-row like
    /// residue and shows row 0 on the playing-track base screen through
    /// harnessRestoreQueue (track + resetTimeline — play's synchronous
    /// side, no stream mount, no play call), freezing 73-dtap on the
    /// hollow thumb chip. After the ack the like rides doubleTapLike —
    /// the exact funnel the artwork's SpatialTapGesture calls — and the
    /// filled yellow chip freezes 73-dtap-liked as the only-add proof.
    /// Teardown unlikes the tapped row, re-adds the stripped residue rows
    /// and restores the queue, so the liked set returns to its pre-probe
    /// shape.
    private func runDoubleTapProbe() async {
        print("HARNESS doubleTapProbe probe: waiting for 72 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("72-select-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 72: restore and stop at this
            // probe's own restored marker — no finalizer, so a parked
            // chain fails loudly at the runner's window watchdog instead
            // of laundering green.
            player.note("double tap probe seed short=\(seedBvids.count)")
            print("HARNESS doubleTapProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "73-dtap-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the like store persists
        // across launches and 66/72 drive the same BVlike* rows, so strip
        // any seed-row residue first — the like direction and the
        // guard-!isLiked then stay deterministic. Teardown adds the
        // stripped rows back, so a healthy (residue-free) chain is a
        // no-op loop either way.
        for bvid in seedBvids where LocalLikeStore.isLiked(bvid) {
            player.toggleLike(bvid: bvid)
        }
        let oldLiked = Set(LocalLikeStore.liked())
        // The display leg mirrors play's synchronous side (track +
        // resetTimeline, no stream mount — the 22-era contract): the base
        // screen's thumb chip must start hollow, so row 0 shows after the
        // strip, not before.
        player.harnessRestoreQueue(storedRows: player.queue, storedIndex: 0, storedTrack: player.queue.first)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preLiked = LocalLikeStore.isLiked(seedBvids[0])
        player.note("double tap probe armed preLiked=\(preLiked) mode=\(player.mode == .audio ? "audio" : "video")")
        print("HARNESS doubleTapProbe probe: preLiked=\(preLiked), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "73-dtap")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("73-dtap") { cont.resume() }
        }
        // The like half: the artwork's SpatialTapGesture routes the
        // audio-mode double tap here — the exact funnel. guard !isLiked
        // keeps an already-liked cover quiet (only-add), so the strip
        // guarantees the tap actually adds.
        player.doubleTapLike()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let addedOnly = Set(LocalLikeStore.liked()) == oldLiked.union([seedBvids[0]])
            && LocalLikeStore.isLiked(seedBvids[0])
            && !LocalLikeStore.isLiked(seedBvids[1])
        player.note("double tap liked onlyAdd=\(addedOnly) count=\(LocalLikeStore.liked().count)")
        print("HARNESS doubleTapProbe probe: addedOnly=\(addedOnly), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "73-dtap-liked")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("73-dtap-liked") { cont.resume() }
        }
        // Teardown: unlike the tapped row through the same store path
        // (toggleLike refreshes the likedBvids mirror), re-add the residue
        // rows stripped at entry and hand the queue back to what 72's
        // window left.
        player.toggleLike(bvid: seedBvids[0])
        try? await Task.sleep(nanoseconds: 300_000_000)
        for bvid in seedBvids where oldLiked.contains(bvid) {
            player.toggleLike(bvid: bvid)
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let likedClean = Set(LocalLikeStore.liked()) == oldLiked
        print("HARNESS doubleTapProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) likedClean=\(likedClean) liked=\(LocalLikeStore.liked().count) expected=\(oldLiked.count)"); fflush(stdout)
        player.note("double tap probe restored likedClean=\(likedClean)")
        // done.txt 随 finalizer 走: 单点兜底移交到 74 (dfef762 契约),
        // 本 probe 止步于自己的 marker——exit(0) 不得在 74 窗口运行中
        // 抢先开火。
        TestHarness.writeMarker(mode: "smoke", name: "73-dtap-restored")
    }

    /// 74-m3u: m3u 歌单互通导出的净零探测——等 73 的 restored marker
    /// 串行化 (双门契约), 种 3 行真 cid 免挂流队列, LocalPlaylistStore
    /// 种 2 行探针歌单, 开缓存管理 sheet (歌单备份 section 列出导出行),
    /// 导出文件字节与纯函数 PlaybackState.playlistM3U 对同 rows 的渲染
    /// 逐字节比对 (E2E 往返跨 core 纯函数) 冻 74-m3u; ack 后 teardown
    /// 删歌单 + 队列还原冻 74-m3u-restored; finishSmoke 单点兜底从 73
    /// 移交到本 probe 的自身完成路径 (dfef762 契约)。
    private func runM3UProbe() async {
        print("HARNESS m3uProbe probe: waiting for 73 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("73-dtap-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 2 else {
            // Same parking contract as 72/73: restore and stop at this
            // probe's own restored marker — no finalizer, so a parked
            // chain fails loudly at the runner's window watchdog instead
            // of laundering green.
            player.note("m3u probe seed short=\(seedBvids.count)")
            print("HARNESS m3uProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "74-m3u-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the playlist store
        // persists across launches, so a prior 74 run's probe list would
        // inflate m3uURLs and shift files[0]. Delete it first; teardown
        // removes it again, so a healthy chain is a no-op loop either way.
        LocalPlaylistStore.delete("probe m3u")
        LocalPlaylistStore.create("probe m3u")
        LocalPlaylistStore.toggle(bvid: seedBvids[0], name: "probe m3u")
        LocalPlaylistStore.toggle(bvid: seedBvids[1], name: "probe m3u")
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // The evidence leg: open the cache sheet whose 歌单备份 section
        // gains the m3u export row (onAppear rebuilds the file list),
        // then compare the exported bytes with the pure playlistM3U
        // rendering over the same rows — the E2E round trip across the
        // core pure function both the model and the file ride.
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let files = player.playlistM3UFiles()
        // Match by filename, not files.first: any other non-empty local
        // playlist lingering from an earlier window would shift the list
        // and make files.first compare the wrong export.
        let probeFile = files.first { $0.lastPathComponent == "probe m3u.m3u" }
        let fileText = probeFile.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        let rows = seedBvids.prefix(2).compactMap { bvid -> (title: String, artist: String, duration: Double, url: String)? in
            guard let index = player.queue.firstIndex(where: { $0.bvid == bvid }) else { return nil }
            let track = player.queue[index]
            return (track.title, track.artist, track.duration, track.bilibiliURL.absoluteString)
        }
        let expected = PlaybackState.playlistM3U(name: "probe m3u", rows: rows)
        let bytesOk = rows.count == 2 && fileText == expected
        player.note("m3u probe files=\(files.count) bytesOk=\(bytesOk) name=probe m3u")
        print("HARNESS m3uProbe probe: files=\(files.count) bytesOk=\(bytesOk), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "74-m3u")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("74-m3u") { cont.resume() }
        }
        // Teardown: drop the probe playlist and the sheet, hand the
        // queue back to what 73's window left.
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        LocalPlaylistStore.delete("probe m3u")
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistClean = !LocalPlaylistStore.playlists().contains { $0.name == "probe m3u" }
        print("HARNESS m3uProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistClean=\(playlistClean) files=\(player.playlistM3UFiles().count)"); fflush(stdout)
        player.note("m3u probe restored playlistClean=\(playlistClean)")
        // done.txt 随 finalizer 走: 单点兜底已移交 75-m3u-import (dfef762),
        // 本 probe 止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "74-m3u-restored")
    }

    /// 75-m3u-import (feat 75 m3u 歌单导入): 导入半链路的净零探测——等 74
    /// 的 restored marker 串行化 (双门契约), 种 3 行真 cid 免挂流队列,
    /// 手拼一段 m3u 文本 (2 行队列曲目 + 1 行重复 + 1 行异库 bvid +
    /// query 后缀) 喂 importM3U(text:fallbackName:)——正是缓存 sheet
    /// 导入行 handler 调用的同一漏斗 (fileImporter 系统选择器不可驱动,
    /// 模型漏斗即视图证据): 断言 matched=2/skipped=1/joined=2、#PLAYLIST
    /// 名优先于 fallback 名、store 行序即扫描序; 开缓存管理 sheet (导入
    /// 行 + 导出行带着新歌单文件) 冻 75-m3u-import; ack 后再导出文本经
    /// 纯函数 m3uTrackKeys 回扫得同序 bvid (导入→导出→再扫 E2E 往返)。
    /// teardown 删导入歌单 + 队列还原 + playlistClean 断言, finishSmoke
    /// 单点兜底移交 76-fav-sync (dfef762), 本体止步冻 75-m3u-import-restored。
    /// 本体无网络腿。
    private func runM3UImportProbe() async {
        print("HARNESS m3uImportProbe probe: waiting for 74 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("74-m3u-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 2 else {
            // Same parking contract as 72/73/74: restore and stop at
            // this probe's own restored marker — no finalizer, so a
            // parked chain fails loudly at the runner's window watchdog
            // instead of laundering green.
            player.note("m3u import probe seed short=\(seedBvids.count)")
            print("HARNESS m3uImportProbe probe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "75-m3u-import-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the playlist store
        // persists across launches, so a prior 75 run's imported list
        // would flip this run's outcome from created to appended (joined
        // 0, store rows inflated). Delete it first; teardown removes it
        // again, so a healthy chain is a no-op loop either way.
        LocalPlaylistStore.delete("probe 75 m3u")
        // Hand-built document mirroring what a real .m3u carries: the
        // directive names the list, an EXTINF decorates each track, the
        // URL lines carry a query suffix (bvid(fromURL:) cuts at ?), the
        // duplicate of row 0 folds at the scan, and the foreign bvid has
        // no queue counterpart so it exercises the skipped fold-out.
        let text = """
        #EXTM3U
        #PLAYLIST:probe 75 m3u
        #EXTINF:210,seed artist - seed title
        https://www.bilibili.com/video/\(seedBvids[0])?p=1&vd_source=probe
        #EXTINF:185,seed artist - second title
        https://www.bilibili.com/video/\(seedBvids[1])
        #EXTINF:210,seed artist - duplicate title
        https://www.bilibili.com/video/\(seedBvids[0])
        #EXTINF:99,outside artist - outside title
        https://www.bilibili.com/video/BV1Foreign00
        """
        let outcome = player.importM3U(text: text, fallbackName: "probe75fallback")
        let store = LocalPlaylistStore.playlists()
        let imported = store.first { $0.name == "probe 75 m3u" }
        let ok = outcome?.matched == 2 && outcome?.skipped == 1 && outcome?.joined == 2
            && imported?.bvids == [seedBvids[0], seedBvids[1]]
            && !store.contains { $0.name == "probe75fallback" }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // The evidence leg: open the cache sheet whose 歌单备份 section
        // lists both import rows and gains the imported list's export
        // file, freezing the visible result of the model funnel.
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let files = player.playlistM3UFiles()
        let probeFile = files.first { $0.lastPathComponent == "probe 75 m3u.m3u" }
        // Round trip: the document the import consumed, exported back
        // and re-scanned through the same pure m3uTrackKeys the scan rode,
        // must return the seeded bvids in order.
        let rescan = probeFile.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            .map { PlaybackState.m3uTrackKeys(text: $0) } ?? []
        let roundTripOk = rescan == [seedBvids[0], seedBvids[1]]
        player.note("m3u import probe ok=\(ok) roundTrip=\(roundTripOk) files=\(files.count)")
        print("HARNESS m3uImportProbe probe: ok=\(ok) roundTrip=\(roundTripOk), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "75-m3u-import")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("75-m3u-import") { cont.resume() }
        }
        // Teardown: drop the imported playlist and the sheet, hand the
        // queue back to what 74's window left.
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        LocalPlaylistStore.delete("probe 75 m3u")
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistClean = !LocalPlaylistStore.playlists().contains { $0.name == "probe 75 m3u" }
        print("HARNESS m3uImportProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistClean=\(playlistClean) files=\(player.playlistM3UFiles().count)"); fflush(stdout)
        player.note("m3u import probe restored playlistClean=\(playlistClean)")
        // done.txt 随 finalizer 走: 单点兜底已移交 76-fav-sync (dfef762),
        // 本 probe 止步于它的 marker。
        TestHarness.writeMarker(mode: "smoke", name: "75-m3u-import-restored")
    }

    private func runFavSyncProbe() async {
        print("HARNESS favSyncProbe probe: waiting for 75 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("75-m3u-import-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): both the playlist and the
        // binding persist across launches, so a prior run's leftovers
        // would flip created into appended and sink the first pass's
        // addition count. Clear both first; teardown clears them again,
        // so a healthy chain is a no-op loop either way.
        let folder = "probe 76 fav"
        let probeFid = "76favsub"
        LocalPlaylistStore.delete(folder)
        player.harnessRefreshPlaylists()
        player.removeFavSubscription(fid: probeFid)
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let items = player.harnessSeedFavImportQueue()
        defer { TestHarness.harnessOffsitePageList = nil }
        let expected = ["BVfav0", "BVfav1", "BVfav2"]
        LocalPlaylistStore.create(folder)
        player.harnessRefreshPlaylists()
        player.recordFavSubscription(fid: probeFid, title: folder)
        let added1 = await player.applyFavImport(items: items, folderTitle: folder, subscription: probeFid)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let stored1 = LocalPlaylistStore.playlists().first { $0.name == folder }?.bvids ?? []
        let queueBvids = player.queue.map(\.bvid)
        let firstOK = added1 == 3 && stored1 == expected
            && queueBvids == ["BVfav0", "BVfav1", "BVfav2"]
            && !stored1.contains("BVfavfake")
        // Second pass: every fetched row folds out — the duplicate folds
        // at the scan like the m3u scan, the rest are listed — so the
        // sync is a zero-addition pass that only re-stamps the binding.
        let added2 = await player.applyFavImport(items: items, folderTitle: folder, subscription: probeFid)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let stored2 = LocalPlaylistStore.playlists().first { $0.name == folder }?.bvids ?? []
        let secondOK = added2 == 0 && stored2 == expected
        let bound = player.favSubscription(for: folder)?.fid == probeFid
        player.note("fav sync probe first=\(firstOK) added=\(added1) second=\(secondOK) bound=\(bound)")
        print("HARNESS favSyncProbe probe: first=\(firstOK) added1=\(added1) second=\(secondOK) bound=\(bound), sheets up, writing marker"); fflush(stdout)
        // The evidence leg: the library sheet whose playlist rows now
        // hold the synced list. Its onAppear silent sync rides CI's
        // empty pull legs (a failed pull fetches nothing and folds out
        // before any write), so the surface stays stable there.
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "76-fav-sync")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("76-fav-sync") { cont.resume() }
        }
        // Teardown: drop the sheet, the probe playlist and the binding,
        // then hand the queue back to what 75's window left.
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        LocalPlaylistStore.delete(folder)
        player.harnessRefreshPlaylists()
        player.removeFavSubscription(fid: probeFid)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistClean = !LocalPlaylistStore.playlists().contains { $0.name == folder }
        let bindingClean = player.favSubscription(for: folder) == nil
            && !LocalFavSubStore.isSubscribed(probeFid)
        print("HARNESS favSyncProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistClean=\(playlistClean) bindingClean=\(bindingClean)"); fflush(stdout)
        player.note("fav sync probe restored playlistClean=\(playlistClean) bindingClean=\(bindingClean)")
        // done.txt 随 finalizer 走: finishSmoke 已移交 79 (dfef762, 原 78 已
        // 随艺人功能整体砍除), 本 probe 止步写 restored marker。
        TestHarness.writeMarker(mode: "smoke", name: "76-fav-sync-restored")
    }


    /// 79-multi-save 的 probe 本体：多选加入歌单的净零探测——等 76 的
    /// restored marker 串行化 (双门契约, 原 78 已随艺人功能整体砍除),
    /// harnessSeedLikedQueue 种 3 行
    /// 免挂流队列 (BVlike0-2, 无 play 零挂载腿), 残留防御先删 probe 歌单
    /// (跨 launch 残留会把首轮 added=3 翻成 +0), 加入歌单漏斗双轮:
    /// 首轮全选加入 added=3 且行序=队列序, 次轮同调用 idempotent +0
    /// 行序不变; harnessQueueSelectDrill 开队列 sheet 冻 79-multi-save
    /// (72 的 drill 契约, 新 pill 在批次 pills 行内)。teardown 关 sheet+
    /// 删 probe 歌单+队列还原; finishSmoke 单点兜底从 76 移交到本 probe
    /// 的自身完成路径 (dfef762 契约)。
    private func runMultiSaveProbe() async {
        print("HARNESS multiSaveProbe: waiting for 76 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("76-fav-sync-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 72: restore, write the restored
            // marker and stop — 79 owns the finalizer since the handover
            // (dfef762 contract).
            player.note("multi save probe seed short=\(seedBvids.count)")
            print("HARNESS multiSaveProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "79-multi-save-restored")
            return
        }
        // Residue defense (跨 launch 残留铁律): the probe playlist
        // persists across launches and a dirty chain would flip the
        // first round's added=3 into +0 — strip it before the rounds.
        let probeListName = "probe 79 multi"
        if player.playlists.contains(where: { $0.name == probeListName }) {
            player.deletePlaylist(probeListName)
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Round 1 — the 加入歌单 pill's exact funnel over all three rows:
        // append adds every row it lacks, so the list gains the three
        // seed tracks in playback order.
        let seedTracks = player.queuePlaybackOrder.map { player.queue[$0] }
        let added1 = player.createPlaylist(named: probeListName, tracks: seedTracks)
        let list1 = player.playlistTracks(name: probeListName).map(\.mediaID)
        let round1OK = added1 == 3 && list1 == seedTracks.map(\.mediaID)
            && seedTracks.allSatisfy { player.isInPlaylist(probeListName, bvid: $0.bvid) }
        print("HARNESS multiSaveProbe: added1=\(added1) list1=\(list1) round1OK=\(round1OK)"); fflush(stdout)
        // Round 2 — the same call again: append is only-add, so nothing
        // joins and the list stays byte-identical (idempotent +0).
        let added2 = player.addTracksToPlaylist(probeListName, tracks: player.queuePlaybackOrder.map { player.queue[$0] })
        let list2 = player.playlistTracks(name: probeListName).map(\.mediaID)
        let round2OK = added2 == 0 && list2 == list1
        print("HARNESS multiSaveProbe: added2=\(added2) round2OK=\(round2OK)"); fflush(stdout)
        player.harnessQueueSelectDrill = true
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("multi save added=\(added1)+\(added2) ok=\(round1OK && round2OK)")
        print("HARNESS multiSaveProbe: batch pills up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "79-multi-save")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("79-multi-save") { cont.resume() }
        }
        print("HARNESS multiSaveProbe: acked"); fflush(stdout)
        // Teardown: close the sheet (batch mode exits with it), delete
        // the probe playlist, restore the queue.
        player.harnessQueueSelectDrill = false
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.deletePlaylist(probeListName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistClean = !player.playlists.contains(where: { $0.name == probeListName })
        let restoredOK = player.queue.count == preRows.count && playlistClean
        print("HARNESS multiSaveProbe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistClean=\(playlistClean) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("multi save probe restored restoredOK=\(restoredOK)")
        // The single finalizer moved to 80 (dfef762 contract): this probe
        // now stops at its restored marker, which opens the next window's
        // gate directly.
        TestHarness.writeMarker(mode: "smoke", name: "79-multi-save-restored")
    }

    /// 80-playlist-groups 的 probe 本体：歌单分组的净零探测——等 79 的
    /// restored marker 串行化 (双门契约), harnessSeedLikedQueue 种 3 行
    /// 免挂流队列 (BVlike0-2, 无 play 零挂载腿), 残留防御先删三张 probe
    /// 歌单+孤儿绑定显式摘除, 建 gA/gB/solo 三张各 1 行 (ASCII 名防
    /// Edit CJK 截断); assignPlaylist 两张进 probe 80 rock
    /// (playlistGroupNames/mirror 钉测), 队列 sheet 底部爬物化 歌单 末节
    /// 冻 80-playlist-groups (组名 Section 头+成员行+未分组折回 歌单 头);
    /// ack 后 assignPlaylist 把 gB 挪进 probe 80 jazz (换组语义, jazz
    /// U+006A < rock U+0072), 冻 80-groups-move 双拍。teardown 关 sheet+
    /// 删三张 probe 歌单+队列还原; finishSmoke 单点兜底从 79 移交到本
    /// probe 的自身完成路径 (dfef762 契约, 81 切片2 已再移交到组内播放)。
    private func runPlaylistGroupsProbe() async {
        print("HARNESS playlistGroupsProbe: waiting for 79 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("79-multi-save-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // break the group assertions and orphan bindings would poison the
        // section order — the delete cascade drops each list's binding
        // with it, and the explicit sweep catches bindings whose list
        // vanished some other way.
        let listA = "probe 80 gA"
        let listB = "probe 80 gB"
        let listSolo = "probe 80 solo"
        for name in [listA, listB, listSolo] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79: restore, write the restored
            // marker and stop — the finalizer moved to 81 (dfef762
            // contract).
            player.note("playlist groups probe seed short=\(seedBvids.count)")
            print("HARNESS playlistGroupsProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "80-playlist-groups-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid, so the never-mounted rows stay
        // mount-safe (66/69 的免挂流契约).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        LocalPlaylistStore.create(listSolo)
        LocalPlaylistStore.append(bvids: [seedBvids[2]], name: listSolo)
        // Group two lists through the model wrapper the row menu drives:
        // the store flips and the mirror refreshes, so the section re-runs
        // the partition with the group block leading.
        let rockGroup = "probe 80 rock"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: rockGroup)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let names1 = player.playlistGroupNames
        let mirror1 = player.playlistGroups
        let assignOK = names1 == [rockGroup]
            && mirror1 == [listA: rockGroup, listB: rockGroup]
            && player.playlistGroup(for: listSolo) == nil
        print("HARNESS playlistGroupsProbe: names1=\(names1) assignOK=\(assignOK)"); fflush(stdout)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport (70 的爬物化
        // 契约).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("playlist groups names=\(names1.joined(separator: "＞")) ok=\(assignOK)")
        print("HARNESS playlistGroupsProbe: group block up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "80-playlist-groups")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("80-playlist-groups") { cont.resume() }
        }
        // The round-trip half: moving a member to a second group proves
        // the one-group-per-list semantics — gB folds out of the rock
        // block into a new jazz block (jazz U+006A < rock U+0072, so the
        // jazz block leads), and the group names re-sort.
        let jazzGroup = "probe 80 jazz"
        player.assignPlaylist(listB, to: jazzGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let names2 = player.playlistGroupNames
        let moveOK = names2 == [jazzGroup, rockGroup]
            && player.playlistGroup(for: listA) == rockGroup
            && player.playlistGroup(for: listB) == jazzGroup
            && player.playlistGroup(for: listSolo) == nil
        player.note("playlist groups moved names=\(names2.joined(separator: "＞")) ok=\(moveOK)")
        print("HARNESS playlistGroupsProbe: moved names2=\(names2) moveOK=\(moveOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "80-groups-move")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("80-groups-move") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), then hand the queue back to exactly
        // what 79's window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        LocalPlaylistStore.delete(listSolo)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB || $0.name == listSolo })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
            && LocalPlaylistGroupStore.group(for: listSolo) == nil
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean
        print("HARNESS playlistGroupsProbe: restored rows=\(player.queue.count) expected=\(preRows.count) listsClean=\(listsClean) bindingsClean=\(bindingsClean) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("playlist groups probe restored restoredOK=\(restoredOK)")
        // The single finalizer moved to 81 (dfef762 contract): this probe
        // now stops at its restored marker, which opens the next window's
        // gate directly.
        TestHarness.writeMarker(mode: "smoke", name: "80-playlist-groups-restored")
    }

    /// 81-group-playback 的 probe 本体：组内播放的净零探测——等 80 的
    /// restored marker 串行化 (双门契约), harnessSeedLikedQueue 种 3 行
    /// 免挂流队列 (BVlike0-2, 无 play 零挂载腿), 残留防御先删两张 probe
    /// 歌单+孤儿绑定显式摘除, 建 gA/gB 两张各 1 行 (ASCII 名防 Edit CJK
    /// 截断), assignPlaylist 两张进 probe 81 rock; 随后真挂载播组 (62 的
    /// 真挂载先例): playPlaylistGroup 接管队列拍平组内成员页序
    /// [row0, row1] + queueIndex=0, 队列 sheet 底部爬物化 歌单 末节冻
    /// 81-group-playback (接管后的队列即证据行); ack 后
    /// appendPlaylistGroup 同组追加到尾 [row0, row1, row0, row1] (拍平
    /// 跨成员重复有意保留, 追加不触碰在播游标), 冻 81-group-append 双拍。
    /// teardown 关 sheet+删两张 probe 歌单+队列还原; finishSmoke 单点兜
    /// 底从 80 移交到本 probe 的自身完成路径 (dfef762 契约)。
    private func runGroupPlaybackProbe() async {
        print("HARNESS groupPlaybackProbe: waiting for 80 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("80-playlist-groups-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-flatten into the takeover and orphan bindings would poison
        // the group's page order — the delete cascade drops each list's
        // binding with it, and the explicit sweep catches bindings whose
        // list vanished some other way.
        let listA = "probe 81 gA"
        let listB = "probe 81 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80: restore, write the
            // restored marker and stop — this probe owns the finalizer
            // since the handover (dfef762 contract).
            player.note("group playback probe seed short=\(seedBvids.count)")
            print("HARNESS groupPlaybackProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "81-group-playback-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid, so the takeover's mount leg
        // succeeds (66/69 的免挂流契约 + 62 的真挂载先例).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 81 rock"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: rockGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Real mount leg: the takeover flattens the group's members in
        // page order ([row0, row1]) and starts at row 0 — the queue itself
        // becomes Up Next, so advancing stays inside the group.
        await player.playPlaylistGroup(rockGroup)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let bvids1 = player.queue.map(\.bvid)
        let playOK = bvids1 == [seedBvids[0], seedBvids[1]] && player.queueIndex == 0
        print("HARNESS groupPlaybackProbe: took over bvids1=\(bvids1) index=\(player.queueIndex) playOK=\(playOK)"); fflush(stdout)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport (70 的爬物化
        // 契约) and the group block is the tail's visual anchor.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group playback took over ok=\(playOK) rows=\(bvids1.count)")
        print("HARNESS groupPlaybackProbe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "81-group-playback")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("81-group-playback") { cont.resume() }
        }
        // The round-trip half: re-appending the same group lines the same
        // flatten up at the queue's tail without touching playback — the
        // duplicate rows are the intended proof (duplicates survive the
        // flatten on purpose; only the takeover dedupes via playlistOrder).
        await player.appendPlaylistGroup(rockGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let bvids2 = player.queue.map(\.bvid)
        let appendOK = bvids2 == [seedBvids[0], seedBvids[1], seedBvids[0], seedBvids[1]]
            && player.queueIndex == 0
        player.note("group playback appended ok=\(appendOK) rows=\(bvids2.count)")
        print("HARNESS groupPlaybackProbe: appended rows=\(bvids2.count) appendOK=\(appendOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "81-group-append")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("81-group-append") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), then hand the queue back to exactly
        // what 80's window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean
        print("HARNESS groupPlaybackProbe: restored rows=\(player.queue.count) expected=\(preRows.count) listsClean=\(listsClean) bindingsClean=\(bindingsClean) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("group playback probe restored restoredOK=\(restoredOK)")
        // done.txt moved to the 82 tail window (the single finalizer,
        // dfef762) — the restored marker stays so the next window can
        // gate on it.
        TestHarness.writeMarker(mode: "smoke", name: "81-group-playback-restored")
    }

    // 82-group-rename/82-group-merge: the group-rename window. The waits
    // and seeds mirror 81's probe, but rename never touches playback, so
    // the seed keeps the 免挂流 contract end to end and the 歌单 tail's
    // group headers are the evidence: one model call rewrites every
    // member's binding in a single store write, the rename leg re-sorts
    // the header in place (pop lands after jazz by code point) with both
    // lists intact, and the merge leg folds two blocks into one.
    private func runGroupRenameProbe() async {
        print("HARNESS groupRenameProbe: waiting for 81 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("81-group-playback-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-enter the rename legs with orphan bindings — the delete
        // cascade drops each list's binding with it, and the explicit
        // sweep catches bindings whose list vanished some other way.
        let listA = "probe 82 gA"
        let listB = "probe 82 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80/81: restore, finish (the
            // chain dies here so this probe owns the finalizer) and write
            // the restored marker.
            player.note("group rename probe seed short=" + String(seedBvids.count))
            print("HARNESS groupRenameProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "82-group-rename-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid even though no mount leg runs
        // here (rename never touches playback, so 免挂流 holds).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 82 rock"
        let jazzGroup = "probe 82 jazz"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: jazzGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport (70 的爬物化
        // 契约) and the group headers are the rename's visual anchor.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let beforeRock = player.playlistGroup(for: listA) ?? "nil"
        let beforeJazz = player.playlistGroup(for: listB) ?? "nil"
        player.note("group rename before rock=" + beforeRock + " jazz=" + beforeJazz)
        print("HARNESS groupRenameProbe: writing before marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "82-group-rename")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("82-group-rename") { cont.resume() }
        }
        // The rename leg: one model call rewrites every member's binding —
        // the header re-sorts in place (pop lands after jazz by code
        // point, p=0x70 > j=0x6A) with both lists intact.
        player.renamePlaylistGroup(rockGroup, to: "probe 82 pop")
        try? await Task.sleep(nanoseconds: 800_000_000)
        let renamedOK = player.playlistGroup(for: listA) == "probe 82 pop"
            && player.playlistGroup(for: listB) == jazzGroup
        print("HARNESS groupRenameProbe: renamed renamedOK=" + String(renamedOK)); fflush(stdout)
        // The merge leg: renaming pop onto jazz folds both lists into one
        // block — the second capture shows a single merged header.
        player.renamePlaylistGroup("probe 82 pop", to: jazzGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let mergedOK = player.playlistGroup(for: listA) == jazzGroup
            && player.playlistGroup(for: listB) == jazzGroup
        print("HARNESS groupRenameProbe: merged mergedOK=" + String(mergedOK) + ", recrawling"); fflush(stdout)
        // Re-crawl before the second capture: section count changed (two
        // blocks folded into one) so the lazy List may have drifted the
        // tail out of the viewport (70 的爬物化契约, re-run per shot).
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group rename renamedOK=" + String(renamedOK) + " mergedOK=" + String(mergedOK))
        print("HARNESS groupRenameProbe: writing merge marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "82-group-merge")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("82-group-merge") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), then hand the queue back to exactly
        // what 81's window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean
        print("HARNESS groupRenameProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " listsClean=" + String(listsClean) + " bindingsClean=" + String(bindingsClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("group rename probe restored restoredOK=" + String(restoredOK))
        // done.txt no longer lands here — the single finalizer moved to 83
        // (dfef762 contract); this marker still gates it (82 止步此 marker).
        TestHarness.writeMarker(mode: "smoke", name: "82-group-rename-restored")
    }

    // 83-group-collapse/83-group-expand: the group-collapse window. The
    // waits and seeds mirror 82's probe, and collapse never touches
    // playback either, so the 免挂流 contract holds end to end; the 歌单
    // tail's group blocks are the evidence: folding rock keeps its header
    // but hides its member rows while jazz's rows stay (per-group fold at
    // read time in playlistGroupsPartition), and unfolding restores them
    // (70 的爬物化契约 re-run per shot — the row count changes under each
    // capture).
    private func runGroupCollapseProbe() async {
        print("HARNESS groupCollapseProbe: waiting for 82 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("82-group-rename-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-enter the collapse legs with orphan bindings, and a collapsed
        // group left over from a crashed run would poison the fold shot —
        // sweep all three, the delete cascade and the collapsed set.
        let listA = "probe 83 gA"
        let listB = "probe 83 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        for name in Array(player.collapsedPlaylistGroups) {
            player.togglePlaylistGroupCollapsed(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80/81/82: restore, finish (the
            // chain dies here so this probe owns the finalizer) and write
            // the restored marker.
            player.note("group collapse probe seed short=" + String(seedBvids.count))
            print("HARNESS groupCollapseProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "83-group-collapse-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid even though no mount leg runs
        // here (collapse never touches playback, so 免挂流 holds).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 83 rock"
        let jazzGroup = "probe 83 jazz"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: jazzGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section never
        // materializes in a lazy List outside the viewport (70 的爬物化
        // 契约) and the group blocks are the collapse's visual anchor.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        // The fold leg: one model call drops rock's rows under its header —
        // jazz's rows and the ungrouped tail must stay untouched.
        player.togglePlaylistGroupCollapsed(rockGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let collapsedOK = player.collapsedPlaylistGroups.contains(rockGroup)
        print("HARNESS groupCollapseProbe: folded collapsedOK=" + String(collapsedOK) + ", recrawling"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let beforeRock = player.playlistGroup(for: listA) ?? "nil"
        let beforeJazz = player.playlistGroup(for: listB) ?? "nil"
        player.note("group collapse folded rock=" + beforeRock + " jazz=" + beforeJazz + " collapsedOK=" + String(collapsedOK))
        print("HARNESS groupCollapseProbe: writing collapse marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "83-group-collapse")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("83-group-collapse") { cont.resume() }
        }
        // The unfold leg: the same toggle restores rock's rows.
        player.togglePlaylistGroupCollapsed(rockGroup)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let expandedOK = !player.collapsedPlaylistGroups.contains(rockGroup)
        print("HARNESS groupCollapseProbe: unfolded expandedOK=" + String(expandedOK) + ", recrawling"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group collapse expandedOK=" + String(expandedOK))
        print("HARNESS groupCollapseProbe: writing expand marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "83-group-expand")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("83-group-expand") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), then hand the queue back to exactly
        // what 82's window left behind (same restore contract).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let collapsedClean = player.collapsedPlaylistGroups.isEmpty
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean && collapsedClean
        print("HARNESS groupCollapseProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " listsClean=" + String(listsClean) + " bindingsClean=" + String(bindingsClean) + " collapsedClean=" + String(collapsedClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("group collapse probe restored restoredOK=" + String(restoredOK))
        // done.txt no longer lands here — the single finalizer moved to 84
        // (dfef762 contract); this marker still gates it (83 止步此 marker).
        TestHarness.writeMarker(mode: "smoke", name: "83-group-collapse-restored")
    }

    // 84-group-reorder/84-group-reorder-back: the custom group order
    // window. Same waits and seeds as 83's probe — reorder never touches
    // playback, so the 免挂流 contract holds — and the evidence is the
    // 歌单 tail's block arrangement: moving rock up jumps it ahead of the
    // code-point leader jazz (the default order's first block), and moving
    // it back down restores the default (playlistGroupsMovedOrder 的一步
    // 语义), each leg re-running the crawl (70 的爬物化契约).
    private func runGroupReorderProbe() async {
        print("HARNESS groupReorderProbe: waiting for 83 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("83-group-collapse-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-enter the reorder legs with orphan bindings, a crashed run's
        // custom order would pre-arrange the blocks, and a leftover fold
        // would shrink the rows the crawl expects — sweep all four.
        let listA = "probe 84 gA"
        let listB = "probe 84 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.resetPlaylistGroupOrder()
        for name in Array(player.collapsedPlaylistGroups) {
            player.togglePlaylistGroupCollapsed(name)
        }
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80/81/82/83: restore and write
            // the restored marker (the finalizer now lives in 85's probe,
            // whose own parking path finishes the chain when it also parks).
            player.note("group reorder probe seed short=" + String(seedBvids.count))
            print("HARNESS groupReorderProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "84-group-reorder-restored")
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid even though no mount leg runs
        // here (reorder never touches playback, so 免挂流 holds).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 84 rock"
        let jazzGroup = "probe 84 jazz"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: jazzGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet (clear the flag first — a stale true from
        // a drained presentation stack would no-op), then hard-scroll the
        // sheet's List to the bottom: the trailing 歌单 section's group
        // blocks are the reorder's visual anchor (70 的爬物化契约).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        // The move-up leg: jazz leads the default code-point order, so one
        // step up visibly jumps rock's block ahead of jazz's — the custom
        // order materializes back as a full order array.
        player.movePlaylistGroup(rockGroup, up: true)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let orderUp = player.playlistGroupOrder
        print("HARNESS groupReorderProbe: moved up order=" + orderUp.joined(separator: ",")); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group reorder moved up order=" + orderUp.joined(separator: ","))
        print("HARNESS groupReorderProbe: writing reorder marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "84-group-reorder")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("84-group-reorder") { cont.resume() }
        }
        // The move-back leg: one step down restores the default block
        // arrangement, and the order store keeps the materialized full
        // array — persistence is exercised on both legs either way.
        player.movePlaylistGroup(rockGroup, up: false)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let orderBack = player.playlistGroupOrder
        print("HARNESS groupReorderProbe: moved down order=" + orderBack.joined(separator: ",")); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("group reorder moved down order=" + orderBack.joined(separator: ","))
        print("HARNESS groupReorderProbe: writing reorder-back marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "84-group-reorder-back")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("84-group-reorder-back") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), wipe the custom order and hand the
        // queue back to exactly what 83's window left behind.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.resetPlaylistGroupOrder()
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let orderClean = player.playlistGroupOrder.isEmpty
        let restoredOK = player.queue.count == preRows.count && listsClean && bindingsClean && orderClean
        print("HARNESS groupReorderProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " listsClean=" + String(listsClean) + " bindingsClean=" + String(bindingsClean) + " orderClean=" + String(orderClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("group reorder probe restored restoredOK=" + String(restoredOK))
        // The single finalizer moved on to 85's probe (dfef762) — the
        // restored marker is the gate 85 waits on.
        TestHarness.writeMarker(mode: "smoke", name: "84-group-reorder-restored")
    }

    // 85-description/85-description-edit: 歌单描述的净零探测——快照预态后
    // harnessSeedLikedQueue 种 3 行免挂流队列 (描述编辑全程不碰播放),
    // 残留防御删 probe 85 (删单=描述随死, 一删扫两样), 经 store 建 probe 85
    // (1 行) 后 setPlaylistDescription 走 model 写描述, 呈现 detail sheet 冻
    // 85-description (hero 姓名行下描述文本); ack 后收 sheet 再武装
    // description drill 重呈现, onAppear 预填草稿 900ms 后抬 编辑描述
    // alert, 冻 85-description-edit (alert 内预填草稿 + 留空则清除描述
    // 消息); 终 teardown 关 sheet (alert 随 sheet 死), 删 probe 歌单 (描述
    // 随之), 队列还原 + 描述清空断言; finishSmoke 单点兜底从 84 移交
    // (dfef762 契约), 本体无网络腿。
    private func runDescriptionProbe() async {
        print("HARNESS descriptionProbe: waiting for 84 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("84-group-reorder-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): a leftover probe list would
        // re-enter the legs carrying a stale description (删单=描述随死,
        // so deleting the list sweeps both) — sweep before the seed.
        let listName = "probe 85"
        LocalPlaylistStore.delete(listName)
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            // Same parking contract as 70/79/80/81/82/83/84: restore, finish
            // (this probe owns the single finalizer) and write the restored
            // marker.
            player.note("description probe seed short=" + String(seedBvids.count))
            print("HARNESS descriptionProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "85-description-restored")
            return
        }
        // One row through the store the 歌单 section reads; no mount leg
        // runs here (editing a description never touches playback, so
        // 免挂流 holds). The description goes through the model — the same
        // path the alert's 保存 button takes.
        LocalPlaylistStore.create(listName)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listName)
        player.setPlaylistDescription("深夜写代码配乐 · 平静不入眠", for: listName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Hero leg: present the detail sheet clean — the hero renders the
        // description under the playlist name (non-empty rows only).
        player.harnessPlaylistDetailName = listName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let storedDesc = player.playlistDescription(for: listName)
        print("HARNESS descriptionProbe: hero desc='\(storedDesc)', writing marker"); fflush(stdout)
        player.note("description probe hero desc=" + storedDesc)
        TestHarness.writeMarker(mode: "smoke", name: "85-description")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("85-description") { cont.resume() }
        }
        // Edit leg: drop the sheet, arm the drill and re-present (a stale
        // true would no-op — 呈现栈残留铁律). onAppear pre-fills the draft
        // from the store and raises 编辑描述 after a beat.
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessPlaylistDescriptionDrill = true
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        print("HARNESS descriptionProbe: edit alert raised drill=\(player.harnessPlaylistDescriptionDrill), writing marker"); fflush(stdout)
        player.note("description probe edit alert raised")
        TestHarness.writeMarker(mode: "smoke", name: "85-description-edit")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("85-description-edit") { cont.resume() }
        }
        // Teardown: the alert dies with the sheet it rides on, the
        // description dies with the playlist (删单=描述随死), and the queue
        // goes back to exactly what 84's window left behind.
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listName })
        let descClean = player.playlistDescription(for: listName).isEmpty
        let restoredOK = player.queue.count == preRows.count && listsClean && descClean
        print("HARNESS descriptionProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " listsClean=" + String(listsClean) + " descClean=" + String(descClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("description probe restored restoredOK=" + String(restoredOK))
        // done.txt lands on the LAST window's completion path (the single
        // finalizer, dfef762) — this probe's main path just writes the
        // restored marker for the next window to gate on. (0b42c8f claimed
        // this handoff but left finishSmoke on the main path, killing the
        // 86 window before its captures; removed here with the 87 handoff.)
        TestHarness.writeMarker(mode: "smoke", name: "85-description-restored")
    }

    // 86-brightness/86-brightness-end: 亮度滑动手势的净零探测——指示器
    // overlay 挂 player.isBrightnessAdjusting, probe 经 model 方法直呼
    // (拖动起点锚 UIScreen.main.brightness, 系统持有亮度跨启动, app 镜像
    // 不持久化), 免挂流免 video mode (指示器与 mode 无关)。种子后
    // applyBrightnessDrag 拉起指示器冻 86-brightness, ack 后
    // endBrightnessDrag 收指示器冻 86-brightness-end; teardown 还原屏幕
    // 亮度(模拟器亮度非持久语义, 还原防跨窗口污染)+队列还原;
    // finishSmoke 单点兜底移交 87 (dfef762 契约), 本体止步 restored
    // marker, 无网络腿。
    private func runBrightnessProbe() async {
        print("HARNESS brightnessProbe: waiting for 85 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("85-description-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let preBrightness = UIScreen.main.brightness
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            print("HARNESS brightnessProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.note("brightness probe seed short=" + String(seedBvids.count))
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "86-brightness-restored")
            return
        }
        // 拖动腿: 一笔合格的半高上滑走 model (视图 onChanged 过 gate 后的
        // 同一调用), 指示器骑 player.isBrightnessAdjusting, 任意 mode 可见。
        player.applyBrightnessDrag(gateActive: true, translationY: -250, containerHeight: 500)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS brightnessProbe: indicator up level=" + String(Int(player.screenBrightness * 100)) + "%, writing marker"); fflush(stdout)
        player.note("brightness probe indicator up at " + String(Int(player.screenBrightness * 100)) + "%")
        TestHarness.writeMarker(mode: "smoke", name: "86-brightness")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("86-brightness") { cont.resume() }
        }
        // 松手腿: 指示器落下 (guard 让冗余 end 成 no-op), 屏幕亮度回落;
        // teardown 把屏幕亮度还给 preBrightness (模拟器亮度跨 launch 残留)。
        player.endBrightnessDrag()
        try? await Task.sleep(nanoseconds: 800_000_000)
        UIScreen.main.brightness = preBrightness
        print("HARNESS brightnessProbe: indicator down, writing marker"); fflush(stdout)
        player.note("brightness probe indicator down")
        TestHarness.writeMarker(mode: "smoke", name: "86-brightness-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("86-brightness-end") { cont.resume() }
        }
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let brightnessClean = abs(Double(UIScreen.main.brightness) - Double(preBrightness)) < 0.001
        let restoredOK = player.queue.count == preRows.count && brightnessClean
        print("HARNESS brightnessProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " brightnessClean=" + String(brightnessClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("brightness probe restored restoredOK=" + String(restoredOK))
        // done.txt 落在 87 的完成路径 (单点兜底 dfef762)——本 probe 主路
        // 径只写 restored marker 供音量尾窗门控。
        TestHarness.writeMarker(mode: "smoke", name: "86-brightness-restored")
    }

    // 87-volume/87-volume-end: 音量滑动手势的净零探测——trailing 指示器
    // overlay 挂 player.isVolumeAdjusting, probe 经 model 方法直呼 (拖动
    // 起点锚 volumeAnchor=用户当前音量, volume didSet 自动持久化
    // LocalVolumeStore+双 player 同步, 与音量滑条同写路), 免挂流免
    // video mode (指示器与 mode 无关, 音量探测全程不碰播放)。种子后
    // applyVolumeDrag 拉起指示器冻 87-volume, ack 后 endVolumeDrag 收
    // 指示器冻 87-volume-end; teardown 把音量还给 preVolume (didSet 同
    // 路持久化, 防跨窗口污染)+队列还原; finishSmoke 单点兜底从 86 移交
    // (dfef762 契约), 本体无网络腿。
    private func runVolumeProbe() async {
        print("HARNESS volumeProbe: waiting for 86 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("86-brightness-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let preVolume = Double(player.volume)
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            print("HARNESS volumeProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.note("volume probe seed short=" + String(seedBvids.count))
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "87-volume-restored")
            return
        }
        // 拖动腿: 一笔合格的半高上滑走 model (视图 onChanged 过 gate 后的
        // 同一调用), 指示器骑 player.isVolumeAdjusting, 任意 mode 可见。
        player.applyVolumeDrag(gateActive: true, translationY: -250, containerHeight: 500)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS volumeProbe: indicator up level=" + String(Int(player.volume * 100)) + "%, writing marker"); fflush(stdout)
        player.note("volume probe indicator up at " + String(Int(player.volume * 100)) + "%")
        TestHarness.writeMarker(mode: "smoke", name: "87-volume")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("87-volume") { cont.resume() }
        }
        // 松手腿: 指示器落下 (guard 让冗余 end 成 no-op); teardown 把音
        // 量还给 preVolume (与音量滑条同写路, 防 anchor 跨窗口污染)。
        player.endVolumeDrag()
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.volume = Float(preVolume)
        print("HARNESS volumeProbe: indicator down, writing marker"); fflush(stdout)
        player.note("volume probe indicator down")
        TestHarness.writeMarker(mode: "smoke", name: "87-volume-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("87-volume-end") { cont.resume() }
        }
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let volumeClean = abs(Double(player.volume) - preVolume) < 0.001
        let restoredOK = player.queue.count == preRows.count && volumeClean
        print("HARNESS volumeProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " volumeClean=" + String(volumeClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("volume probe restored restoredOK=" + String(restoredOK))
        // 单点兜底移交 88 (dfef762): 87 止步于 restored marker, done.txt
        // 由 88-zoom probe 完成路径落笔 (0b42c8f 遗留同款, 63ed230 契约)。
        TestHarness.writeMarker(mode: "smoke", name: "87-volume-restored")
    }

    // 88-zoom: 双指缩放画面尾窗——等 87 restored marker 后切视频态(捏合
    // 只在 mode==.video 点火; 直接写 mode 无 seek/rate 副作用, 与
    // toggleMode 不同), 种 3 行免挂流队列, 一笔 2.0 放大走 model (视图
    // 手势的同一调用), 画面 scaleEffect 骑 player.videoZoom, 顶部居中
    // 指示器骑 player.isVideoZooming; 松手腿指示器落下而 zoom 跨松手保
    // 留(B站语义); teardown 回音频态触发 mode didSet 折回(zoom 归
    // 1.0, 折回就是清理门), 队列还原后单点兜底在本窗终结。
    private func runZoomProbe() async {
        print("HARNESS zoomProbe: waiting for 87 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("87-volume-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let preMode = player.mode
        player.mode = .video
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 3 else {
            print("HARNESS zoomProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.note("zoom probe seed short=" + String(seedBvids.count))
            player.mode = preMode
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "88-zoom-restored")
            return
        }
        // 捏合腿: 指示器骑 player.isVideoZooming, 画面骑 player.videoZoom。
        player.applyVideoZoom(magnification: 2.0)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS zoomProbe: indicator up zoom=" + String(format: "%.2f", player.videoZoom) + ", writing marker"); fflush(stdout)
        player.note("zoom probe indicator up at " + String(format: "%.0f", player.videoZoom * 100) + "%")
        TestHarness.writeMarker(mode: "smoke", name: "88-zoom")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("88-zoom") { cont.resume() }
        }
        // 松手腿: 指示器落下 (guard 让冗余 end 成 no-op); zoom 按 B 站
        // 语义跨松手保留——teardown 的 mode 折回才是归位门。
        player.endVideoZoom()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS zoomProbe: indicator down, zoom retained=" + String(format: "%.2f", player.videoZoom) + ", writing marker"); fflush(stdout)
        player.note("zoom probe indicator down retained " + String(format: "%.0f", player.videoZoom * 100) + "%")
        TestHarness.writeMarker(mode: "smoke", name: "88-zoom-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("88-zoom-end") { cont.resume() }
        }
        // teardown: 回音频态触发 mode didSet 折回 (zoom 归 1.0), 队列还原。
        player.mode = preMode
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let zoomClean = player.videoZoom == 1.0 && player.isVideoZooming == false
        let restoredOK = player.queue.count == preRows.count && zoomClean
        print("HARNESS zoomProbe: restored rows=" + String(player.queue.count) + " expected=" + String(preRows.count) + " zoom=" + String(format: "%.2f", player.videoZoom) + " zoomClean=" + String(zoomClean) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("zoom probe restored restoredOK=" + String(restoredOK))
        // 本窗止步于 restored marker (双门放行 92-scrub; done.txt 单点
        // 兜底随链尾走, dfef762 契约)。
        TestHarness.writeMarker(mode: "smoke", name: "88-zoom-restored")
    }

    private func runScrubProbe() async {
        // Serializes with 91's probe (two-gate handoff): the +3s dispatch
        // fires while 91 still runs, so gate on 91's restored marker — the
        // capture ack would resume this window at the same instant 88's
        // teardown started. Deep-drain budget 960s (see runLibrarySelectProbe).
        print("HARNESS scrubProbe: waiting for 88 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("88-zoom-restored", retries: 7200) { cont.resume() }
        }
        // 挂载腿 (62 真挂载先例): 快照预态→种 real-cid 队列→挂流→全屏。
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        print("HARNESS scrubProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding real-cid queue"); fflush(stdout)
        player.harnessSeedShuffleQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        await player.playLibraryShuffled(indices: Array(0..<player.queue.count))
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        TestHarness.fullscreenScrubOffset = 15
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS scrubProbe: bubble surface up, writing marker"); fflush(stdout)
        player.note("scrub probe bubble target=" + PlaybackState.clockText(PlaybackState.scrubTarget(elapsed: player.elapsedSeconds, offset: 15, duration: player.duration)))
        TestHarness.writeMarker(mode: "smoke", name: "92-scrub")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("92-scrub") { cont.resume() }
        }
        // 解泡腿: 关 cover 再裸呈现——scrubOffset 是会话局部旗, 重新呈现
        // 即回 nil 空闲面 (89 解锁同款)。
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS scrubProbe: idle surface up, writing marker"); fflush(stdout)
        player.note("scrub probe idle surface")
        TestHarness.writeMarker(mode: "smoke", name: "92-scrub-end")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("92-scrub-end") { cont.resume() }
        }
        // 还原腿: 关 cover、队列回种子预态 (气泡无持久化面, teardown
        // 只有 cover 与队列)。
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = isVideoFullscreen == false && player.queue.count == preRows.count
        print("HARNESS scrubProbe: restored fullscreen=" + String(isVideoFullscreen) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("scrub probe restored restoredOK=" + String(restoredOK))
        // finalizer moved on: the single finalizer (dfef762 contract)
        // rode forward with the chain — 93-widget's probe owns
        // finishSmoke now; this window stops at its restored marker.
        TestHarness.writeMarker(mode: "smoke", name: "92-scrub-restored")
    }

    /// 93-widget 的 probe 本体 (fifty-second tail window): 从 body 的
    /// harness 闭包里抽出来, 否则整条 async 推断链压进 body 会让
    /// type-checker 爆炸 (2823 failed to produce diagnostic 同款)。
    /// 免挂流: 只呈现队列 sheet, 不种队列不挂流 (82 rename 先例)。
    private func runWidgetProbe() async {
        // Serializes with 92's probe (two-gate handoff): the +3s dispatch
        // fires while 92 still runs, so gate on 92's restored marker.
        // Deep-drain budget 3840 (shallow anchor — no stream mount ahead
        // of this window, see runLibrarySelectProbe for the 960s note).
        print("HARNESS widgetProbe: waiting for 92 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("92-scrub-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 解析腿: 与主 App onOpenURL 同一裁决 (WidgetCommand.parse),
        // 代表入口逐条断言走 note 链——纯函数已在 core 钉测, 这里只
        // 留 smoke 可见证据。
        func assertParse(_ raw: String, expect: WidgetCommand?) {
            let parsed = WidgetCommand.parse(URL(string: raw)!)
            player.note("widget parse \(raw) -> " + String(describing: parsed)
                        + (parsed == expect ? " OK" : " MISMATCH"))
        }
        assertParse("youtubemusic://command?action=next", expect: .next)
        assertParse("youtubemusic://command?action=playpause", expect: .playPause)
        assertParse("youtubemusic://queue", expect: .openQueue)
        assertParse("youtubemusic://bogus", expect: nil)
        print("HARNESS widgetProbe: parse leg done, executing openQueue"); fflush(stdout)
        // 执行腿: .openQueue 走 model 方法 (onOpenURL 同一入口), 队列
        // sheet 弹出即 widget 按钮的证据面。
        player.applyWidgetCommand(.openQueue)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("widget probe queue sheet presented=" + String(player.isQueuePresented))
        TestHarness.writeMarker(mode: "smoke", name: "93-widget")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("93-widget") { cont.resume() }
        }
        // 还原腿: 收 sheet。队列与播放状态全程未碰, restore 只落回
        // 种子快照 (幂等写回, 防 62 先例的种子残留)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.isQueuePresented == false && player.queue.count == preRows.count
        print("HARNESS widgetProbe: restored sheetDown=" + String(!player.isQueuePresented) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("widget probe restored restoredOK=" + String(restoredOK))
        // finalizer moved on: the single finalizer (dfef762 contract)
        // rode forward with the chain — 94-link's probe owns
        // finishSmoke now; this window stops at its restored marker.
        TestHarness.writeMarker(mode: "smoke", name: "93-widget-restored")
    }

    /// 94-link 的 probe 本体 (fifty-third tail window): 从 body 的
    /// harness 闭包里抽出来, 否则整条 async 推断链压进 body 会让
    /// type-checker 爆炸 (2823 failed to produce diagnostic 同款)。
    /// 免挂流: 不呈现任何 sheet, 不种队列不挂流 (82 rename 先例);
    /// 剪贴板写读回是证据面, 链接已复制 toast 是冻结面。
    private func runLinkProbe() async {
        // Serializes with 93's probe (two-gate handoff): the +3s dispatch
        // fires while 93 still runs, so gate on 93's restored marker.
        // Deep-drain budget 3840 (shallow anchor — no stream mount ahead
        // of this window, see runLibrarySelectProbe for the 960s note).
        print("HARNESS linkProbe: waiting for 93 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("93-widget-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 解析腿: 与主 App onOpenURL 同一裁决 (WidgetCommand.parse) 的
        // track-host 面, 加 TrackLink.url 的分享串——纯函数已在 core
        // 钉测, 这里只留 smoke 可见证据。
        func assertParse(_ raw: String, expect: WidgetCommand?) {
            let parsed = WidgetCommand.parse(URL(string: raw)!)
            player.note("link parse \(raw) -> " + String(describing: parsed)
                        + (parsed == expect ? " OK" : " MISMATCH"))
        }
        assertParse("youtubemusic://track?bvid=BV1FT30Orphan0", expect: .track(bvid: "BV1FT30Orphan0", t: nil))
        assertParse("youtubemusic://track?bvid=BV1FT30Orphan0&t=130", expect: .track(bvid: "BV1FT30Orphan0", t: 130))
        assertParse("youtubemusic://track", expect: nil)
        assertParse("youtubemusic://tracks?bvid=BV1x", expect: nil)
        let shareURL = TrackLink.url(for: "BV1FT30Orphan0")
        player.note("link share " + shareURL.absoluteString
                    + (shareURL.absoluteString == "https://www.bilibili.com/video/BV1FT30Orphan0" ? " OK" : " MISMATCH"))
        print("HARNESS linkProbe: parse leg done, executing copyTrackLink"); fflush(stdout)
        // 执行腿: copyTrackLink 走 model 方法 (row menu 同一入口), 剪贴板
        // 回读断言是硬判据, 链接已复制 toast 随冻结截留下证据面 (写是
        // 同步的, toast 在无 sheet 遮挡的主界面上完整可见)。
        player.copyTrackLink(shareURL)
        let copied = UIPasteboard.general.string ?? ""
        player.note("link pasteboard " + copied
                    + (copied == shareURL.absoluteString ? " OK" : " MISMATCH"))
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.note("link probe toast surfaced=" + String(copied == UIPasteboard.general.string))
        TestHarness.writeMarker(mode: "smoke", name: "94-link")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("94-link") { cont.resume() }
        }
        // 还原腿: 剪贴板与 toast 都是 OS 级瞬态, 不在 app 自持状态里;
        // 队列与播放状态全程未碰, restore 只落回种子快照 (幂等写回,
        // 防 62 先例的种子残留)。
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count && player.queueIndex == preIndex
                          && player.track.bvid == preTrack.bvid
        print("HARNESS linkProbe: restored restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("link probe restored restoredOK=" + String(restoredOK))
        // 本窗止步于 restored marker (双门放行 96-remain; done.txt 单点
        // 兜底随链尾走, dfef762 契约)。
        TestHarness.writeMarker(mode: "smoke", name: "94-link-restored")
    }

    /// 96-remain 的 probe 本体 (fifty-fifth tail window): 从 body 的
    /// harness 闭包里抽出来, 否则整条 async 推断链压进 body 会让
    /// type-checker 爆炸 (2823 failed to produce diagnostic 同款)。
    /// 免挂流: 种 5 行队列 (1 在播+4 接续, 32-queue-undo 先例) 只摆
    /// 形状不挂流, 队列 sheet 是剩余行的证据面。
    private func runRemainProbe() async {
        // Serializes with 95's probe (two-gate handoff): the +3s dispatch
        // fires while 95 still runs, so gate on 95's restored marker.
        // Deep-drain budget 3840 (shallow anchor — no stream mount ahead
        // of this window, see runLibrarySelectProbe for the 960s note).
        print("HARNESS remainProbe: waiting for 94 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("94-link-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 解析腿: 纯函数三形态走 note 链 (core 16 钉已钉死精确舍入,
        // 这里只留 smoke 可见证据)。
        func assertRemain(_ count: Int, _ seconds: Double, expect: String) {
            let got = PlaybackState.queueRemainder(count: count, totalSeconds: seconds)
            player.note("remain parse \(count)首/\(Int(seconds))s -> " + got
                        + (got == expect ? " OK" : " MISMATCH"))
        }
        assertRemain(1, 181, expect: "接下来 1 首 · 3 分钟")
        assertRemain(1, 29, expect: "接下来 1 首 · 不足 1 分钟")
        assertRemain(2, 7260, expect: "接下来 2 首 · 2 小时 1 分钟")
        print("HARNESS remainProbe: parse leg done, seeding pane queue"); fflush(stdout)
        // 执行腿: 种 5 行免挂流队列 (1 在播+4 接续, harnessSeedIpadPane
        // 先例——cid 递增无需真流, sheet 行不挂载), 开队列 sheet, 剩余
        // 行 (模型侧同式重算) 硬判据 "接下来 4 首 · 12 分钟" (5 行 ×
        // 181s = 724s → 12 分钟)。
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let liveRemain = PlaybackState.queueRemainder(
            count: player.queue.count - player.queueIndex - 1,
            totalSeconds: player.queue.dropFirst(player.queueIndex + 1).reduce(0) { $0 + $1.duration }
        )
        let remainOK = liveRemain == "接下来 4 首 · 12 分钟"
        player.note("remain probe live line " + liveRemain
                    + (remainOK ? " OK" : " MISMATCH") + " sheetPresented=" + String(player.isQueuePresented))
        print("HARNESS remainProbe: live line " + liveRemain + " OK=" + String(remainOK)); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "96-remain")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("96-remain") { cont.resume() }
        }
        // 还原腿: 收 sheet, 队列回种子快照 (幂等写回, 防 62 先例的
        // 种子残留), 镜像断言面走 82 免挂流契约。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.isQueuePresented == false && player.queue.count == preRows.count
                          && player.track.bvid == preTrack.bvid
        print("HARNESS remainProbe: restored sheetDown=" + String(!player.isQueuePresented) + " restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("remain probe restored restoredOK=" + String(restoredOK))
        // done.txt 不落本 probe (单点兜底 dfef762 已随链移交 98):
        // restored marker 是 97 双门的后门 (放行下一窗的 seed),
        // finishSmoke 残留会让本窗抢跑 exit(0) 杀链。
        TestHarness.writeMarker(mode: "smoke", name: "96-remain-restored")
    }

    /// 97-ts 的 probe 本体 (fifty-sixth tail window): 从 body 的
    /// harness 闭包里抽出来, 否则整条 async 推断链压进 body 会让
    /// type-checker 爆炸 (2823 failed to produce diagnostic 同款)。
    /// 免挂流: 剪贴板断言跑在 TrackLink.url 形状上 (94-link 先例),
    /// 零挂载、零队列状态——剪贴板是 OS 级瞬态, 还原腿只剩幂等回写。
    private func runTsProbe() async {
        // Serializes with 96's probe (two-gate handoff): the +3s dispatch
        // fires while 96 still runs, so gate on 96's restored marker.
        // Deep-drain budget 3840 (shallow anchor — no stream mount ahead
        // of this window, see runLibrarySelectProbe for the 960s note).
        print("HARNESS tsProbe: waiting for 96 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("96-remain-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 解析腿: TrackLink.timeStamped 三形态走 note 链 (core 21 钉已钉死 floor
        // 语义与 parse 双兼容, 这里只留 smoke 可见证据)。
        let url = TrackLink.url(for: "BV1FT30Orphan0")
        func assertLink(_ seconds: Double?, expect: String) {
            let got = TrackLink.timeStamped(url, at: seconds).absoluteString
            player.note("ts link at=\(String(describing: seconds)) -> " + got
                        + (got == expect ? " OK" : " MISMATCH"))
        }
        assertLink(nil, expect: "https://www.bilibili.com/video/BV1FT30Orphan0")
        assertLink(0.5, expect: "https://www.bilibili.com/video/BV1FT30Orphan0")
        assertLink(130, expect: "https://www.bilibili.com/video/BV1FT30Orphan0?t=130")
        assertLink(123.9, expect: "https://www.bilibili.com/video/BV1FT30Orphan0?t=123")
        print("HARNESS tsProbe: parse leg done, executing clipboard legs"); fflush(stdout)
        // 执行腿: copyTrackLink 同一入口两拍——带时钟落 ?t=,
        // 亚秒时钟回落裸链接 (剪贴板回读是硬判据, 复制进度链接 toast
        // 随冻结截留在主界面证据面)。
        player.copyTrackLink(url, at: 130)
        let tsCopied = UIPasteboard.general.string ?? ""
        player.note("ts pasteboard " + tsCopied
                    + (tsCopied == "https://www.bilibili.com/video/BV1FT30Orphan0?t=130" ? " OK" : " MISMATCH"))
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.copyTrackLink(url, at: 0.5)
        let bareCopied = UIPasteboard.general.string ?? ""
        player.note("ts pasteboard bare " + bareCopied
                    + (bareCopied == "https://www.bilibili.com/video/BV1FT30Orphan0" ? " OK" : " MISMATCH"))
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "97-ts")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("97-ts") { cont.resume() }
        }
        // 还原腿: 剪贴板与 toast 都是 OS 级瞬态, 不在 app 自持状态里;
        // 队列与播放状态全程未碰, restore 只落回种子快照 (幂等写回,
        // 防 62 先例的种子残留)。
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count && player.queueIndex == preIndex
                          && player.track.bvid == preTrack.bvid
        print("HARNESS tsProbe: restored restoredOK=" + String(restoredOK)); fflush(stdout)
        player.note("ts probe restored restoredOK=" + String(restoredOK))
        // 98-dedup 的双门: 前门是 97-ts 的 ack, 这个 restored marker 是
        // 后门 (放行下一窗的 seed)。done.txt 随 finalizer 走: finalizer
        // 已移交 98 的 probe (dfef762), 97 的 probe 止步于此 marker。
        TestHarness.writeMarker(mode: "smoke", name: "97-ts-restored")
    }

    /// 98-dedup (feat 98 歌单去重): the playlist-detail menu's dedupe
    /// action as a net-zero probe. Waits for 97's restored marker (two-gate
    /// contract), seeds a probe playlist carrying duplicate rows, drives
    /// the model wrapper deduplicatePlaylist (store deduplicate, first
    /// occurrence wins) and hard-asserts the removal count plus the
    /// mirror-order contract, then freezes the harness detail sheet over
    /// the deduped rows. Free-streaming: store writes over real liked-queue
    /// bvids only — no stream mount, no queue/playback state (69 merge
    /// precedent). The single finalizer moved on to 99-homefeed per the
    /// dfef762 contract.
    func runDedupPlaylistProbe() async {
        print("HARNESS dedupPlaylistProbe: waiting for 97 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("97-ts-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // Real bvids first (the deduped detail sheet shows resolvable
        // titles), then clear any cross-launch residue of the probe list.
        let probeName = "probe dedup"
        LocalPlaylistStore.delete(probeName)
        player.harnessRefreshPlaylists()
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // Short seed parks the chain instead of dying silently: the
            // restored marker still releases 99 (the finalizer moved
            // there, dfef762), whose completion lands done.txt regardless.
            player.note("dedup probe seed short=\(seedBvids.count)")
            print("HARNESS dedupPlaylistProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "98-dedup-restored")
            return
        }
        // [b0, b1, b0, b2, b1]: two duplicates (b0, b1), first occurrences
        // at rows 0-1, so the deduped order is [b0, b1, b2] and the removal
        // count is 2 — the contract the core plan pins.
        LocalPlaylistStore.create(probeName)
        // restoreRows not append: append's keep-first dedupe would eat the
        // duplicated rows before the dedupe probe ever runs (303 lesson).
        LocalPlaylistStore.seedRows([seedBvids[0], seedBvids[1], seedBvids[0], seedBvids[2], seedBvids[1]], name: probeName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let seededBvids = player.playlists.first(where: { $0.name == probeName })?.bvids ?? []
        // Drive the model wrapper the detail menu drives; it refreshes the
        // playlists mirror in the same store write (69 merge precedent).
        let removed = player.deduplicatePlaylist(probeName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterBvids = player.playlists.first(where: { $0.name == probeName })?.bvids ?? []
        let dedupedOK = removed == 2
            && afterBvids == [seedBvids[0], seedBvids[1], seedBvids[2]]
        player.harnessPlaylistDetailName = probeName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("dedup probe seeded=\(seededBvids.count) removed=\(removed) deduped=\(dedupedOK) rows=\(afterBvids.count)")
        print("HARNESS dedupPlaylistProbe: seeded=\(seededBvids.count) removed=\(removed) deduped=\(dedupedOK), detail up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "98-dedup")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("98-dedup") { cont.resume() }
        }
        // Teardown: drop the sheet, delete the probe list, then hand the
        // queue back to exactly what 97's window left behind (same restore
        // contract as 69's merge window).
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(probeName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS dedupPlaylistProbe: restored rows=\(player.queue.count) expected=\(preRows.count) probe clean=\(player.playlists.contains(where: { $0.name == probeName }) == false)"); fflush(stdout)
        player.note("dedup probe restored")
        // The single finalizer moved on to 99's probe (dfef762), so this
        // window stops at its restored marker — the restored marker is
        // 99's two-gate contract.
        TestHarness.writeMarker(mode: "smoke", name: "98-dedup-restored")
    }

    /// 99-homefeed (feat 99 首页真 feed): the YTM feed surface as a
    /// net-zero probe. Waits for 98's restored marker (two-gate
    /// contract), then flips isPlayerPresented down to freeze the feed
    /// (快乐开始 tiles + shelves + mini bar over the home tab — the feed
    /// capture's pixels are the surface evidence; the diagnostics bar
    /// only renders in the player column, so this leg's note lands on
    /// leg B), hops to the search tab and drives the mini-bar round trip
    /// back to the player column (bare assignments like every probe:
    /// deterministic pixels, no transition race to guess), records both
    /// legs in one note line over the restored player, then returns the
    /// presented player over the home tab — exactly the steady state the
    /// chain's earlier windows left, so nothing to restore (free-streaming
    /// contract). Presentation-only: no queue or playback state (82
    /// rename precedent). The single finalizer moved on to 100's probe
    /// (dfef762): this window stops at its restored marker.
    func runHomeFeedProbe() async {
        print("HARNESS homeFeedProbe: waiting for 98 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("98-dedup-restored", retries: 7200) { cont.resume() }
        }
        let preRecent = player.recentBvids.filter { bvid in
            player.queue.contains(where: { $0.bvid == bvid })
        }.count
        player.note("homefeed probe recent=\(preRecent) playlists=\(player.playlists.count), presenting feed")
        player.isPlayerPresented = false
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS homeFeedProbe: feed up tab=\(player.selectedTab), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "99-homefeed")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("99-homefeed") { cont.resume() }
        }
        // Leg B — the mini-bar round trip: search-tab hop (mini bar stays
        // visible off-home, 511a07a's per-tab inset), then the bar's tap
        // contract (home + present) back to the player column.
        player.selectedTab = .search
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        openPlayer()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("homefeed probe feed→search→player roundtrip presented=\(player.isPlayerPresented) tab=\(player.selectedTab)")
        print("HARNESS homeFeedProbe: roundtrip presented=\(player.isPlayerPresented) tab=\(player.selectedTab), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "99-homefeed-back")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("99-homefeed-back") { cont.resume() }
        }
        closePlayer()
        precondition(player.selectedTab == .search && !player.isPlayerPresented)
        player.selectedTab = .home
        openPlayer()
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS homeFeedProbe: restored presented=\(player.isPlayerPresented) tab=\(player.selectedTab)"); fflush(stdout)
        player.note("homefeed probe restored")
        // The single finalizer moved on to 100's probe (dfef762), so this
        // window stops at its restored marker — the restored marker is
        // 100's two-gate contract (98's stop-at-marker shape).
        TestHarness.writeMarker(mode: "smoke", name: "99-homefeed-restored")
    }


    /// 101-comment-like (feat 101 评论点赞): 评论 sheet 点赞按钮的净零
    /// 探测。等 99 的 restored marker (双门契约), 翻开
    /// harnessCommentsSeeded 让 load(.first) 免网络走种子行, 呈现评论
    /// sheet 后经 TestHarness.commentLikeTrigger 触发行点赞——CI 无
    /// SESSDATA, 未登录 guard 同步出行内 hint 并回报 (report 是一次性
    /// continuation, 不猜 sleep); 截图面 = hint 行 + action=1 种子行的
    /// 已赞实心态。Teardown 关 sheet、清种子与注册器。链尾: 本 probe
    /// 接管 finishSmoke, restored marker 收尾。
    private func runCommentLikeProbe() async {
        print("HARNESS commentLikeProbe: waiting for 99 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("99-homefeed-restored", retries: 7200) { cont.resume() }
        }
        TestHarness.harnessCommentsSeeded = true
        player.presentedSheet = .comments(player.track.bvid)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let report: String = await withCheckedContinuation { (cont: CheckedContinuation<String, Never>) in
            TestHarness.commentLikeReport = { cont.resume(returning: $0) }
            if let trigger = TestHarness.commentLikeTrigger {
                trigger()
            } else {
                cont.resume(returning: "trigger-missing")
            }
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("comment like probe report=\(report)")
        print("HARNESS commentLikeProbe: report=\(report), freezing sheet"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "101-comment-like")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("101-comment-like") { cont.resume() }
        }
        // Teardown: drop the sheet, clear the seed and the row registry.
        player.presentedSheet = nil
        TestHarness.harnessCommentsSeeded = false
        TestHarness.commentLikeTrigger = nil
        TestHarness.commentLikeReport = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("comment like probe done report=\(report)")
        // done.txt 随 finalizer 走: finishSmoke 单点兜底移交 103
        // (从 100 移交再移交, 单点铁律), restored marker 只作 103 的门。
        TestHarness.writeMarker(mode: "smoke", name: "101-comment-like-restored")
    }


    /// 103-comment-post (feat 103 发表评论与楼中楼回复): 评论输入栏的
    /// 发送净零探测。等 101 的 restored marker (双门契约), 翻
    /// harnessCommentsSeeded 呈评论 sheet (101 形状), 触发器预填草稿走
    /// 真发送路径——CI 无 SESSDATA, send 的未登录分支给确定输入栏文案
    /// 并单次回报 (net-zero, 无 API 腿); 截图面 = 输入栏 hint 与草稿。
    /// Teardown 清 sheet + 种子 + 注册表; 链尾: finishSmoke 从 101 移交
    /// 到本 probe, restored marker 收尾。
    private func runCommentPostProbe() async {
        print("HARNESS commentPostProbe: waiting for 101 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("101-comment-like-restored", retries: 7200) { cont.resume() }
        }
        TestHarness.harnessCommentsSeeded = true
        player.presentedSheet = .comments(player.track.bvid)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let report: String = await withCheckedContinuation { (cont: CheckedContinuation<String, Never>) in
            TestHarness.commentPostReport = { cont.resume(returning: $0) }
            if let trigger = TestHarness.commentPostTrigger {
                trigger()
            } else {
                cont.resume(returning: "trigger-missing")
            }
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("comment post probe report=\(report)")
        print("HARNESS commentPostProbe: report=\(report), freezing sheet"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "103-comment-post")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("103-comment-post") { cont.resume() }
        }
        // Teardown: drop the sheet, clear the seed and the registry.
        player.presentedSheet = nil
        TestHarness.harnessCommentsSeeded = false
        TestHarness.commentPostTrigger = nil
        TestHarness.commentPostReport = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("comment post probe done report=\(report)")
        // done.txt 随 finalizer 走: finishSmoke 单点兜底已移交 106, restored
        // marker 收尾。
        TestHarness.writeMarker(mode: "smoke", name: "103-comment-post-restored")
    }

    // 106-follow-up (feat 106 关注 UP主): 投稿页关注行的净零探测——等
    // 103 的 restored marker (双门契约, 108 是新链尾), spaceVideos 路由
    // payload 直带 mid=2 免 resolve 网络腿呈现 sheet (knownMID 直入 mid,
    // 关注行 onAppear 注册 followUpTrigger), probe 触发真发送路径: CI 无
    // SESSDATA, submitFollow 的未登录分支同步出提示并回报 (净零无关注
    // API 腿, 103 先例); note 链报 report 判据; 还原关 sheet+清桥+
    // registry; done.txt 随 finalizer 走: finishSmoke 单点兜底已
    // 移交链尾 (108 承接), restored marker 收尾。
    func runFollowUpProbe() async {
        print("HARNESS followUpProbe: waiting for 103 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("103-comment-post-restored", retries: 7200) { cont.resume() }
        }
        print("HARNESS followUpProbe: presenting spaceVideos sheet"); fflush(stdout)
        player.presentedSheet = .spaceVideos("Seed Artist", 2)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        var report = "trigger-missing"
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.followUpReport = { text in
                report = text
                cont.resume(returning: ())
            }
            // Fallback: the follow header never registered (sheet lost
            // the presentation race) — one report and move on.
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                if report == "trigger-missing" {
                    TestHarness.followUpReport?("trigger-missing-fallback")
                }
            }
            TestHarness.followUpTrigger?()
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("follow up probe report=\(report)")
        print("HARNESS followUpProbe: report=\(report), restoring"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "106-follow-up")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("106-follow-up") { cont.resume() }
        }
        // Teardown: close the sheet and clear the registry.
        player.presentedSheet = nil
        TestHarness.followUpTrigger = nil
        TestHarness.followUpReport = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("follow up probe done report=\(report)")
        // done.txt 随 finalizer 走: finishSmoke 单点兜底已移交 108
        // (feat 108 队列自动排序 新尾窗), 本 probe 止步 restored marker
        // (103 同契, 双门放行 108)。
        TestHarness.writeMarker(mode: "smoke", name: "106-follow-up-restored")
    }

    // 108-queue-sort (feat 108 队列自动排序): 队列 sheet 三键排序的探测——
    // 等 106 的 restored marker (双门契约, 108 是新链尾), harnessSnapshotQueue
    // 留底 (52 先例) 后 harnessSeedIpadPane 种 5 行免挂流队列 (32 先例), 开
    // 队列 sheet 稳定后 sortQueue(by: .title) 走 applyQueueOrder 共享路径:
    // 码点序 样例接续 1..4 (样 U+6837 < 金 U+91D1) 排到 金玉良缘 DJ 降调版
    // 之前, 游标随行迁移 queueIndex 0→4 (keepQueueRows 的 firstIndex 决定),
    // note 链报 playbackOrder 与 index 双判据; 还原 harnessRestoreQueue 写回
    // 快照 + 关 sheet 净零 (不污染持久态); done.txt 随 finalizer 走:
    // finishSmoke 单点兜底在本 probe 的自身完成路径 (从 106 移交),
    // restored marker 收尾。
    func runQueueSortProbe() async {
        print("HARNESS queueSortProbe: waiting for 106 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("106-follow-up-restored", retries: 7200) { cont.resume() }
        }
        print("HARNESS queueSortProbe: snapshotting pre-state, seeding 5-row queue"); fflush(stdout)
        let pre = player.harnessSnapshotQueue()
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.sortQueue(by: .title)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order = player.queuePlaybackOrder.map { player.queue[$0].title }.joined(separator: "|")
        print("HARNESS queueSortProbe: order=\(order) index=\(player.queueIndex) expected=4, writing marker"); fflush(stdout)
        player.note("sort title order=\(order) index=\(player.queueIndex) expected=4")
        TestHarness.writeMarker(mode: "smoke", name: "108-queue-sort")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("108-queue-sort") { cont.resume() }
        }
        // Teardown: close the sheet and write the snapshot back — rows,
        // cursor and sounding track all untouched (net-zero, 52's pair).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: pre.rows, storedIndex: pre.index, storedTrack: pre.track)
        player.note("sort probe done restored")
        // done.txt 随 finalizer 走: 单点兜底移交 110 (fa90ceb 铁律:
        // 摘调用不是写注释), restored marker 收尾 (110 的双门契约)。
        TestHarness.writeMarker(mode: "smoke", name: "108-queue-sort-restored")
    }

    // 110-history-bucket: 历史页日/周/月聚合粒度的净零尾窗——26-history-page
    // 的免挂流种子/还原契约加双拍。种子键全程合成 (历史页按 bvid 键渲染
    // 快照标题/封面, 孤儿行同款 saveTitle/savePic), 时间戳按 [今天,
    // -26天, -27天, -400天] 铺:
    // day 模式拆五节 (含孤儿行的昨天); week 模式把 -26/-27 两天折进同一
    // 自然周 (周一起算)、孤儿行折进本周; month 模式把同月两天折进上个月
    // ——一处种子同时钉三种聚合的折叠与节序。先拍默认 day, 再写
    // historyBucket=week 重新呈现对比 (sheet 内部菜单不可点, 28 先例:
    // 粒度走默认键直写 + 重呈现, 首帧即新聚合); 还原双向走 model 的
    // harness 方法, 粒度键一并回快照。全程无网络腿, 20s 外限不变。
    private func runHistoryBucketProbe() async {
        // 链门: 108 的 restored marker (双门分离契约——同文件同瞬是 108
        // restore 的放行凭证, 本窗等它落笔才开拍)。
        print("HARNESS historyBucketProbe: waiting for 108 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("108-queue-sort-restored", retries: 7200) { cont.resume() }
        }
        print("HARNESS historyBucketProbe probe: seeding history page (synthetic keys)"); fflush(stdout)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let oldBucket = defaults.object(forKey: "historyBucket")
        // 种子键全程合成: CI 尾窗的队列是 harnessSeedQueue 的 5 行共用
        // bilibiliSample bvid, 队列派生去重恒 1 行, 原版 guard 裸底在 CI
        // 必走 (48577326511: -week marker 永不落笔 → png 缺 → 判定链
        // 静默 exit 1)。历史页按 bvid 键渲染快照标题/封面 (孤儿行同款
        // saveTitle/savePic), 合成键即确定表面, 不依赖队列。
        let seedBvids = ["BV1FT30Bucket0", "BV1FT30Bucket1", "BV1FT30Bucket2", "BV1FT30Bucket3"]
        let now = Date()
        let offsets: [TimeInterval] = [0, -26 * 86400, -27 * 86400, -400 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
        }
        entries["BV1FT30Orphan0"] = now.addingTimeInterval(-2 * 86400).timeIntervalSince1970
        LocalPlayHistory.saveTitle("历史快照样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        // 合成种子键无库内行可借标题/封面, 各自落快照 (ASCII 名防 CJK
        // 截断契约), 页面渲染与孤儿行同构。
        for (index, bvid) in seedBvids.enumerated() {
            LocalPlayHistory.saveTitle("bucket\(index)", for: bvid)
            LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: bvid)
        }
        player.harnessSeedHistoryPage(entries: entries)
        let dayBuckets = LocalPlayHistory.groups(from: player.lastPlayedTable)
        print("HARNESS historyBucketProbe probe: seeded \(entries.count) entries day=\(dayBuckets.map(\.label))"); fflush(stdout)
        // 第一拍: 默认 day 粒度——五节各自独立。
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "110-history-bucket")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("110-history-bucket") { cont.resume() }
        }
        // 第二拍: 写粒度键 (@AppStorage 吃 RawValue) 后关两层重呈现,
        // 首帧即周聚合——-26/-27 两行折进同一周节。
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        defaults.set("week", forKey: "historyBucket")
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let weekBuckets = LocalPlayHistory.groups(from: player.lastPlayedTable, granularity: .week)
        print("HARNESS historyBucketProbe probe: week=\(weekBuckets.map(\.label))"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "110-history-bucket-week")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("110-history-bucket-week") { cont.resume() }
        }
        // 关两层再还原 (种子页不悬挂在还原后的存储上), 粒度键回快照。
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        if let oldBucket = oldBucket {
            defaults.set(oldBucket, forKey: "historyBucket")
        } else {
            defaults.removeObject(forKey: "historyBucket")
        }
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        print("HARNESS historyBucketProbe probe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) recent=\(player.recentBvids.count)"); fflush(stdout)
        player.note("history bucket probe done restored")
        // done.txt 单点移交 111 (restored marker 仍是 111 的链门)。
        TestHarness.writeMarker(mode: "smoke", name: "110-history-bucket-restored")
    }

    // 111-fav-folder-picker (feat 111 账号收藏夹 picker): 三层呈现双拍
    // 尾窗——曲库 sheet → 绑定收藏夹 → picker sheet。第一拍冻结绑定面
    // (输入框 + 「从账号收藏夹选择」入口行, 65-fav-import 的输入面契约——绑定改版后输入框+入口行原样);
    // 第二拍置 harnessFavPickerPresented 叠 picker sheet, CI 无 SESSDATA,
    // fetchFavFolders 走 needLogin 短路 (零网络腿), picker 冻结
    // 「未登录 B 站」提示面。无种子无持久态改动, 还原纯关三层净零。
    private func runFavFolderPickerProbe() async {
        // 链门: 110 的 restored marker (双门分离契约)。
        print("HARNESS favFolderPickerProbe: waiting for 110 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("110-history-bucket-restored", retries: 7200) { cont.resume() }
        }
        // 第一拍: 曲库 → 绑定收藏夹 sheet, 冻结输入面 + 入口行。
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isFavImportPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "111-fav-folder-picker")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("111-fav-folder-picker") { cont.resume() }
        }
        // 第二拍: 叠 picker sheet。CI 无 SESSDATA → needLogin 提示面
        // (零网络腿), note 报 picker 状态机落位做执行判据。
        player.harnessFavPickerPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "111-fav-folder-picker-login")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("111-fav-folder-picker-login") { cont.resume() }
        }
        // 还原: 关 picker → 关绑定 → 关曲库, 净零 (无种子无存储改动)。
        player.harnessFavPickerPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isFavImportPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("fav folder picker probe done restored")
        // done.txt 单点移交 112 (restored marker 仍是 112 的链门)。
        TestHarness.writeMarker(mode: "smoke", name: "111-fav-folder-picker-restored")
    }

    // 112-account (feat 112 账号页): 播放设置显示区「账号」入口的同构
    // 尾窗——probe 置 isAccountPresented 直接呈独立 sheet (与入口同一
    // 呈现机制)。.task 的 nav 腿 CI 无 SESSDATA 走 -101 未登录降级面
    // (「未登录」行), 挑战/失败走重试空态——两分支都是确定表面; 腿上
    // 有 10s 超时, 2.5s 冻结留给请求落位的常规余量。无种子无持久态
    // 改动, 还原纯关 sheet 净零。
    private func runAccountProbe() async {
        // 链门: 111 的 restored marker (双门分离契约)。
        print("HARNESS accountProbe: waiting for 111 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("111-fav-folder-picker-restored", retries: 7200) { cont.resume() }
        }
        // 呈现账号页 sheet, nav 腿自驱 (task 内 refresh)。
        player.isAccountPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        player.note("account sheet presented nav leg running")
        TestHarness.writeMarker(mode: "smoke", name: "112-account")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("112-account") { cont.resume() }
        }
        // 再等 nav 腿落位 (-101 未登录即回, 失败 10s 超时), 冻结降级面。
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        player.note("account probe settled")
        TestHarness.writeMarker(mode: "smoke", name: "112-account-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("112-account-settled") { cont.resume() }
        }
        // 还原: 关 sheet 净零 (无种子无存储改动)。
        player.isAccountPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("account probe done restored")
        // done.txt 单点终局移交链尾 (112→113→130, fa90ceb 契约): 本体
        // 只写 restored marker, 130 的 probe 持 finishSmoke——若在此
        // 重复调用, exit(0) 会落在 113 probe 的首个 1s sleep 里 (双门
        // 恢复同一瞬被 0.2s 终局截杀, 33 窗后链静默死亡)。
        TestHarness.writeMarker(mode: "smoke", name: "112-account-restored")
    }

    // 113-shortcut-source (feat 113 快捷指令参数化播放): 桥路由的降级面
    // 双拍——CI 免挂流契约下正向起播面证不了 (种子行 cid=0 被 playTracks
    // 过滤成空 no-op), 两拍都走 consumeShortcutQuery 的确定 note 分支:
    // source 前缀跟无效 raw → 「shortcut source unknown」; playlist 前缀
    // 跟不存在歌单名 → 「shortcut playlist missing」。桥键消费即清, 无种
    // 子无存储改动, 净零还原纯 note。
    private func runShortcutSourceProbe() async {
        // 链门: 112 的 restored marker (双门分离契约)。
        print("HARNESS shortcutSourceProbe: waiting for 112 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("112-account-restored", retries: 7200) { cont.resume() }
        }
        // 拍1: 无效 source raw → 消费端 note 降级面 (桥键即写即消)。
        UserDefaults.standard.set("source:vanished", forKey: "shortcutPendingQuery")
        await player.consumeShortcutQuery()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "113-shortcut-source")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("113-shortcut-source") { cont.resume() }
        }
        // 拍2: 不存在的歌单名 → 消费端 note 降级面。
        UserDefaults.standard.set("playlist:no-such-113", forKey: "shortcutPendingQuery")
        await player.consumeShortcutQuery()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "113-shortcut-source-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("113-shortcut-source-settled") { cont.resume() }
        }
        // 还原: 桥键消费即清, 无种子无存储改动, 净零 note 收尾。
        player.note("shortcut source probe done restored")
        // done.txt 单点终局移交链尾 (113→130, fa90ceb 契约): 130 的
        // probe 持 finishSmoke, 本体只写 restored marker。
        TestHarness.writeMarker(mode: "smoke", name: "113-shortcut-source-restored")
    }

    // 130-playlist-suggestion (feat 130 歌单推荐补全): 详情 sheet 尾部
    // 「猜你想加入」shelf 的净零三拍——拍1 呈现 shelf (2 条建议+全部加
    // 入), 拍2 逐行入单 (行从 shelf 消失), 拍3 全部加入 (shelf 整节消
    // 失+入单曲目现身 tracks 列)。建议行走 harnessSetPlaylistSuggestions
    // 直注 (target 命中 loadPlaylistSuggestions 早退, 零网络腿), 入单走
    // store 追加零网络, 歌单随拍随删 (删单=建议目标随死) 净零还原。
    // finishSmoke 单点终局从 112/113 双病灶处移交到此 (fa90ceb 契约)。
    private func runPlaylistSuggestionProbe() async {
        // 链门: 113 的 restored marker (双门分离契约)。
        print("HARNESS playlistSuggestionProbe: waiting for 113 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("113-shortcut-source-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 (跨 launch 残留铁律): 左残 probe 单先删单——建议目标
        // (playlistSuggestionTarget) 与 rows 只对该单名生效, 删单即净。
        let listName = "probe 130"
        LocalPlaylistStore.delete(listName)
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 2 else {
            // Same parking contract as 70/79/…/113: restore, finish (this
            // probe owns the single finalizer) and write the restored marker.
            player.note("suggestion probe seed short=" + String(seedBvids.count))
            print("HARNESS playlistSuggestionProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.finishSmoke()
            TestHarness.writeMarker(mode: "smoke", name: "130-playlist-suggestion-restored")
            return
        }
        // 2 行歌单 + 2 条建议 (免挂流: 建议 bvid 不撞种子行, 入单路径
        // 是 store 追加不挂流, cid 走占位 0)。
        LocalPlaylistStore.create(listName)
        LocalPlaylistStore.append(bvids: [seedBvids[0], seedBvids[1]], name: listName)
        let suggestionRows = [
            BiliRelatedRow(item: BiliSearchItem(bvid: "BVsug0", title: "sug0", author: "probe",
                                                durationSeconds: 60, pic: nil, play: 0), cid: 0),
            BiliRelatedRow(item: BiliSearchItem(bvid: "BVsug1", title: "sug1", author: "probe",
                                                durationSeconds: 60, pic: nil, play: 0), cid: 0),
        ]
        player.harnessSetPlaylistSuggestions(suggestionRows, for: listName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 详情 sheet + 尾部 shelf (2 行+全部加入)。.task(id: name)
        // 触发 loadPlaylistSuggestions → target 命中早退, 注入行不被冲。
        player.harnessPlaylistDetailName = listName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let shown1 = player.suggestions(for: listName).map({ $0.item.bvid })
        print("HARNESS playlistSuggestionProbe: shelf=\(shown1), writing marker"); fflush(stdout)
        player.note("suggestion shelf=\(shown1.count) rows")
        TestHarness.writeMarker(mode: "smoke", name: "130-playlist-suggestion")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("130-playlist-suggestion") { cont.resume() }
        }
        // 拍2: 逐行入单——行从 shelf 消失 (与行点击同一 model 路径)。
        if let first = player.suggestions(for: listName).first {
            player.addSuggestionToPlaylist(listName, row: first)
        }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let shelf2 = player.suggestions(for: listName).count
        let tracks2 = player.playlistTracks(name: listName).count
        print("HARNESS playlistSuggestionProbe: row added shelf=\(shelf2) tracks=\(tracks2)"); fflush(stdout)
        player.note("row added shelf=\(shelf2) tracks=\(tracks2)")
        TestHarness.writeMarker(mode: "smoke", name: "130-playlist-suggestion-addrow")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("130-playlist-suggestion-addrow") { cont.resume() }
        }
        // 拍3: 全部加入——shelf 整节消失, 余下建议与刚入单的行一起现身
        // tracks 列表 (2 种子+2 入单=4)。
        player.addAllSuggestionsToPlaylist(listName)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let shelf3 = player.suggestions(for: listName).count
        let tracks3 = player.playlistTracks(name: listName).count
        print("HARNESS playlistSuggestionProbe: all added shelf=\(shelf3) tracks=\(tracks3) expected=4"); fflush(stdout)
        player.note("all added shelf=\(shelf3) tracks=\(tracks3)")
        TestHarness.writeMarker(mode: "smoke", name: "130-playlist-suggestion-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("130-playlist-suggestion-settled") { cont.resume() }
        }
        // 还原: 关 sheet + 删单 (建议目标随死) + 队列镜像快照回填, 净零。
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        LocalPlaylistStore.delete(listName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("suggestion probe done restored")
        // done.txt 单点终局已移交 131 (fa90ceb 契约: 移交=摘调用)。
        TestHarness.writeMarker(mode: "smoke", name: "130-playlist-suggestion-restored")
    }

    // 133-search-duration (feat 133 搜索时长筛选) 的净零双拍——06-queue
    // -filter 自驱种子模式 (probe 打不进 MusicSearchView 的内部 @State):
    // 拍1 全部时长 (rawValue 0, 不带 duration 参数) 起搜, 拍2 10分钟内
    // (rawValue 1, search/type 带 duration=1) 重呈现重搜; chips 激活态
    // 与结果行数经 harnessSearchResults 侧门走 note 链判据, 截图冻结
    // 两拍的 chips 行+结果列表。还原=清种子+清侧门+关 sheet, 队列/播放
    // 全程未碰。finishSmoke 单点终局从 130 移交到此 (fa90ceb 契约:
    // 移交=摘调用)。
    private func runSearchDurationProbe() async {
        // 链门: 130 的 restored marker (双门分离契约)。
        print("HARNESS searchDurationProbe: waiting for 130 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("130-playlist-suggestion-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.harnessSearchResults = nil

        // 拍1: 全部时长——0 是空参数缺省, 种子只武装查询词。
        print("HARNESS searchDurationProbe: beat1 seed query duration=all"); fflush(stdout)
        player.harnessSearchQuery = "陈奕迅"
        player.harnessSearchDuration = 0
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        let beat1Rows = player.harnessSearchResults?.count ?? -1
        print("HARNESS searchDurationProbe: beat1 rows=\(beat1Rows)"); fflush(stdout)
        player.note("duration all rows=\(beat1Rows)")
        TestHarness.writeMarker(mode: "smoke", name: "133-search-duration")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("133-search-duration") { cont.resume() }
        }

        // 拍2: 10分钟内——重呈现先关后开 (sheet-and-cover 铁律), 同查询
        // 换时长档, 行数差异只走 note 不做硬断言 (网络侧结果集不归
        // probe 裁决, 参数映射由 core 钉测盖)。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS searchDurationProbe: beat2 seed query duration=under10"); fflush(stdout)
        player.harnessSearchQuery = "陈奕迅"
        player.harnessSearchDuration = 1
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        let beat2Rows = player.harnessSearchResults?.count ?? -1
        print("HARNESS searchDurationProbe: beat2 rows=\(beat2Rows)"); fflush(stdout)
        player.note("duration under10 rows=\(beat2Rows)")
        TestHarness.writeMarker(mode: "smoke", name: "133-search-duration-narrow")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("133-search-duration-narrow") { cont.resume() }
        }

        // 还原: 关 sheet + 清种子 + 清侧门, 净零。队列/播放本 probe
        // 全程未碰。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSearchQuery = nil
        player.harnessSearchDuration = nil
        player.harnessSearchResults = nil
        player.note("duration probe done restored")
        // done.txt 终局在链尾 (fa90ceb 契约: 移交=摘调用, 中间窗抢跑
        // finish 会杀链)——本窗只落 restored marker 供 135 的链门消费。
        TestHarness.writeMarker(mode: "smoke", name: "133-search-duration-restored")
    }

    // 135-search-region (feat 135 音乐区分区榜) 的净零单拍——harness
    // 种子自驱 (06-queue-filter 契约): ranking/region 免签可达但 CI gaia
    // 对该端点族的形状未证 ("空成功"先例), 所以拍1 经
    // harnessRegionRankRows 侧门直注三行合成行, 验 seed 掀面 (probe
    // 够不到视图本地 @State chip, 消费点 onAppear 直接翻
    // chartShowsRegion) + 行渲染 + 一次性消费; 还原=关 sheet+清侧门,
    // 队列/播放全程未碰。finishSmoke 单点终局从 133 移交到此 (fa90ceb
    // 契约: 移交=摘调用)。
    private func runSearchRegionProbe() async {
        // 链门: 133 的 restored marker (双门分离契约)。
        print("HARNESS searchRegionProbe: waiting for 133 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("133-search-duration-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.harnessSearchResults = nil

        // 拍1: 分区榜面——种子直注, onAppear 消费点掀 region 面渲染三行。
        print("HARNESS searchRegionProbe: beat1 seed region rows"); fflush(stdout)
        player.harnessRegionRankRows = [
            BiliSearchItem(bvid: "BV1probeRegion01", title: "probe region one", author: "probe author",
                           durationSeconds: 93, pic: nil, play: 990683),
            BiliSearchItem(bvid: "BV1probeRegion02", title: "probe region two", author: "probe author",
                           durationSeconds: 3678, pic: nil, play: 201425),
            BiliSearchItem(bvid: "BV1probeRegion03", title: "probe region three", author: "probe author",
                           durationSeconds: 187, pic: nil, play: 1500),
        ]
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let consumed = player.harnessRegionRankRows == nil
        print("HARNESS searchRegionProbe: beat1 presented consumed=\(consumed)"); fflush(stdout)
        player.note("region chart seeded consumed=\(consumed)")
        TestHarness.writeMarker(mode: "smoke", name: "135-search-region")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("135-search-region") { cont.resume() }
        }

        // 还原: 关 sheet + 清种子/侧门, 净零。队列/播放本 probe 全程未碰。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRegionRankRows = nil
        player.harnessSearchResults = nil
        player.note("region probe done restored")
        // done.txt 单点终局: 移交 136 (尾窗单点铁律, 全仓只留链尾一处)。
        TestHarness.writeMarker(mode: "smoke", name: "135-search-region-restored")
    }

    // 136-season-save (feat 136 合集存为歌单): 链尾双拍净零探测——
    // 拍1 合成 BiliSeason 挂 .season sheet, 真实呈现链露出「存为歌单」
    // 按钮与 3 集行 (probe 够不到视图本地 @State savedAsPlaylist, 按钮态
    // 判据走 note 链报 store 落表结果); 拍2 用视图同款 createPlaylist
    // 落表——uniqueName 复算撞名防静默, .playlist sheet 拍新歌单全行;
    // 还原 deletePlaylist + 清 sheet, store 回零集; 本体无网络腿。
    func runSeasonSaveProbe() async {
        // 链门: 135 的 restored marker (双门分离契约)。
        print("HARNESS seasonSaveProbe: waiting for 135 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("135-search-region-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 与前次 run 撞名歌单先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.deletePlaylist("probeSeasonSet")
        player.deletePlaylist("probeSeasonSet (2)")

        // 拍1: 合集详情面——三集合成行, cid 直注跳 firstCID 网络。
        print("HARNESS seasonSaveProbe: beat1 present season sheet"); fflush(stdout)
        let seasonItems = [
            BiliSearchItem(bvid: "BV1probeSeason01", title: "probe season ep one", author: "probe uploader",
                           durationSeconds: 305, pic: nil, play: 12000),
            BiliSearchItem(bvid: "BV1probeSeason02", title: "probe season ep two", author: "probe uploader",
                           durationSeconds: 642, pic: nil, play: 8000),
            BiliSearchItem(bvid: "BV1probeSeason03", title: "probe season ep three", author: "probe uploader",
                           durationSeconds: 198, pic: nil, play: 5000),
        ]
        let entries = seasonItems.enumerated().map { BiliPlaylistEntry(item: $0.element, cid: UInt64(9101 + $0.offset)) }
        let season = BiliSeason(id: 136, title: "probeSeasonSet", items: entries)
        player.presentedSheet = .season(season)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("season sheet presented rows=3")
        TestHarness.writeMarker(mode: "smoke", name: "136-season-save")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("136-season-save") { cont.resume() }
        }

        // 拍2: 视图同款落表——按钮走 createPlaylist(named: season.title,
        // tracks:), probe 复算 uniqueName 锚定新歌单名, .playlist sheet
        // 拍落表结果 (3 行全在)。
        print("HARNESS seasonSaveProbe: beat2 createPlaylist"); fflush(stdout)
        let tracks = player.playlistTracks(entries)
        let expected = LocalPlaylistStore.uniqueName(for: season.title, existing: Set(player.playlists.map(\.name)))
        let added = player.createPlaylist(named: season.title, tracks: tracks)
        let savedRow = player.playlists.first { $0.name == expected }
        let rowCount = savedRow?.bvids.count ?? 0
        print("HARNESS seasonSaveProbe: beat2 added=\(added) name=\(expected) rows=\(rowCount)"); fflush(stdout)
        player.note("saved playlist \(expected) added=\(added) rows=\(rowCount)")
        if rowCount > 0 {
            player.presentedSheet = .playlist(expected)
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }
        TestHarness.writeMarker(mode: "smoke", name: "136-season-saved-list")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("136-season-saved-list") { cont.resume() }
        }

        // 还原: 删新歌单 + 清 sheet, store 净零; 队列/播放本 probe 全程未碰。
        player.deletePlaylist(expected)
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("season save probe done restored")
        // done.txt 单点终局: 移交 137 (尾窗单点铁律, 全仓只留链尾一处)。
        TestHarness.writeMarker(mode: "smoke", name: "136-season-save-restored")
    }

    // 137-season-section (feat 137 合集分节导航): 链尾单拍净零探测——
    // 双分节合成 BiliSeason (正片两集+花絮一集) 挂 .season sheet, ≥2
    // 非空分节切分节形态 (分节名 header 拆 List Section, 分节行渲染
    // 走真实呈现链), 分节名经 note 链报 (判据不走截图猜); 还原清 sheet
    // 净零; 本体无网络腿; done.txt 终局自 136 移交。
    func runSeasonSectionProbe() async {
        // 链门: 136 的 restored marker (双门分离契约)。
        print("HARNESS seasonSectionProbe: waiting for 136 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("136-season-save-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil

        // 单拍: 分节形态合集面——两节 header + 三行。
        print("HARNESS seasonSectionProbe: presenting sectioned season sheet"); fflush(stdout)
        let items = [
            BiliSearchItem(bvid: "BV1probeSection01", title: "probe section ep one", author: "probe uploader",
                           durationSeconds: 305, pic: nil, play: 12000),
            BiliSearchItem(bvid: "BV1probeSection02", title: "probe section ep two", author: "probe uploader",
                           durationSeconds: 642, pic: nil, play: 8000),
            BiliSearchItem(bvid: "BV1probeSection03", title: "probe section behind scene", author: "probe uploader",
                           durationSeconds: 198, pic: nil, play: 5000),
        ]
        let entries = items.enumerated().map { BiliPlaylistEntry(item: $0.element, cid: UInt64(13701 + $0.offset)) }
        let season = BiliSeason(id: 137, title: "probeSectionSet", items: entries, sections: [
            BiliSeasonSection(title: "正片", indices: 0..<2),
            BiliSeasonSection(title: "花絮", indices: 2..<3),
        ])
        player.presentedSheet = .season(season)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("season sections presented sections=2 rows=3 titles=正片|花絮")
        TestHarness.writeMarker(mode: "smoke", name: "137-season-section")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("137-season-section") { cont.resume() }
        }

        // 还原: 清 sheet 净零; 队列/播放/store 本 probe 全程未碰。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("season section probe done restored")
        // done.txt 单点终局已移交 138 尾窗，本 probe 止步 restored。
        TestHarness.writeMarker(mode: "smoke", name: "137-season-section-restored")
    }

    // 138-space-shelf (feat 138 UP主合集货架): 投稿页货架双拍净零探测
    // ——等 137 restored marker (双门契约, 138 是新链尾); 拍1 种
    // harnessSpaceSeasons 两行合成货架 + spaceVideos 路由 payload 直带
    // mid=2 免网络腿呈现 sheet (chip onAppear 首胜注册 seasonShelfTrigger,
    // seasonShelfReport 逐 chip 回报——两 chip 会打两枪, 回报闭包只
    // resume 一次), marker 后拍货架面; 拍2 种 harnessSpaceSeason 整季
    // 直注点开路径 (免 seasons_list+view 两条网络腿), probe 调 trigger
    // 走真点开 (openSeason→openSeasonFromEntry 侧门优先→seasonDetail
    // sheet-over-sheet), report=opened items 判据再拍; 还原关 sheet+清
    // 种子+registry; done.txt 随 finalizer 走: finishSmoke 单点兜底在
    // 本 probe 的自身完成路径 (从 137 移交)。
    func runSeasonShelfProbe() async {
        print("HARNESS seasonShelfProbe: waiting for 137 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("137-season-section-restored", retries: 7200) { cont.resume() }
        }

        // 拍1: 货架呈现——两行合成 summary, chip onAppear 即回报。
        print("HARNESS seasonShelfProbe: presenting spaceVideos sheet with shelf"); fflush(stdout)
        let shelf = [
            BiliSeasonSummary(seasonId: 401, title: "probe season one", total: 3, bvid: "BV1probeShelf01"),
            BiliSeasonSummary(seasonId: 402, title: "probe season two", total: 5, bvid: "BV1probeShelf02"),
        ]
        TestHarness.harnessSpaceSeasons = shelf
        TestHarness.harnessSpaceSeason = nil
        player.presentedSheet = .spaceVideos("Seed Artist", 2)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        var chipReports: [String] = []
        var chipResumed = false
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.seasonShelfReport = { text in
                chipReports.append(text)
                if !chipResumed { chipResumed = true; cont.resume(returning: ()) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                if !chipResumed {
                    chipResumed = true
                    chipReports.append("shelf-missing-fallback")
                    cont.resume(returning: ())
                }
            }
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let chipJoined = chipReports.joined(separator: " | ")
        player.note("season shelf probe shelf=2 reports=[\(chipJoined)]")
        print("HARNESS seasonShelfProbe: beat1 reports=[\(chipJoined)]"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "138-space-shelf")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("138-space-shelf") { cont.resume() }
        }

        // 拍2: 真点开——整季侧门直注, trigger 调用走 chip 注册的同一
        // openSeason 通路。
        print("HARNESS seasonShelfProbe: opening seeded season"); fflush(stdout)
        let openItems = [
            BiliSearchItem(bvid: "BV1probeOpen01", title: "probe shelf ep one", author: "probe uploader",
                           durationSeconds: 240, pic: nil, play: 900),
            BiliSearchItem(bvid: "BV1probeOpen02", title: "probe shelf ep two", author: "probe uploader",
                           durationSeconds: 512, pic: nil, play: 700),
        ]
        TestHarness.harnessSpaceSeason = BiliSeason(
            id: 401, title: "probe season one",
            items: openItems.enumerated().map { BiliPlaylistEntry(item: $0.element, cid: UInt64(13801 + $0.offset)) })
        var openReport = "open-missing"
        var openResumed = false
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.seasonShelfReport = { text in
                if openReport == "open-missing" { openReport = text }
                if !openResumed { openResumed = true; cont.resume(returning: ()) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                if !openResumed {
                    openResumed = true
                    openReport = "open-missing-fallback"
                    cont.resume(returning: ())
                }
            }
            TestHarness.seasonShelfTrigger?()
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("season shelf probe opened report=\(openReport)")
        print("HARNESS seasonShelfProbe: beat2 report=\(openReport), restoring"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "138-space-open")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("138-space-open") { cont.resume() }
        }

        // 还原: 外层 sheet 一并带走 sheet-over-sheet 的 seasonDetail
        // (宿主 sheet 销毁即连带), 清种子/registry 净零。
        player.presentedSheet = nil
        TestHarness.harnessSpaceSeasons = nil
        TestHarness.harnessSpaceSeason = nil
        TestHarness.seasonShelfTrigger = nil
        TestHarness.seasonShelfReport = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("season shelf probe done restored")
        TestHarness.writeMarker(mode: "smoke", name: "138-space-open-restored")
    }

    // 143-tags (feat 143 话题标签): 链尾单拍净零探测——CI 免挂流没有详情
    // 网络腿, 详情卡 chips 走 harnessSetArchiveDetailJSON 直注的 detail 快
    // 照 (fixture 形与 core 钉测同源: 3 个合法 tag 行)。note 链报 tag 行
    // 数是执行判据 (跨包装器渲染存疑教训: 截图诊断栏顶行 note 才算数);
    // 还原 = 重注 tags 为空的 detail 快照, chips 行消失回到净零, 队列/播
    // 放全程未碰。本体零网络腿。
    func runTagsProbe() async {
        // 链门: 138 的 restored marker (双门分离契约; 140/142 砍除后
        // 直取上一存留窗 restored)。
        print("HARNESS tagsProbe: waiting for 138 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("138-space-open-restored", retries: 7200) { cont.resume() }
        }
        let fixture = """
        {"code":0,"data":{"owner":{"name":"tags","mid":7},"cid":9,"pages":[{"cid":9,"page":1,"part":"main","duration":213}],"tags":[{"tag_id":101,"tag_name":"guitar"},{"tag_id":102,"tag_name":"piano"},{"tag_id":"103","tag_name":"cover"}]}}
        """
        player.harnessSetArchiveDetailJSON(fixture)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.note("tags probe planted 3")
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        print("HARNESS tagsProbe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "143-tags")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("143-tags") { cont.resume() }
        }
        // 还原: tags 空的 detail 快照, chips 行消失净零。
        let bare = """
        {"code":0,"data":{"owner":{"name":"tags","mid":7},"cid":9,"pages":[{"cid":9,"page":1,"part":"main","duration":213}],"tags":[]}}
        """
        player.harnessSetArchiveDetailJSON(bare)
        player.note("tags probe done restored")
        // done.txt 单点终局移交 144 (链尾铁律: 只留最后一只)。
        TestHarness.writeMarker(mode: "smoke", name: "143-tags-restored")
    }

    // 145-desc-stamps (feat 145 简介时间戳): 链尾单拍净零探测——CI 免挂流
    // 没有详情网络腿, desc 行走 harnessSetArchiveDetailJSON 直注的 fixture
    // (143 同构); note 链报 playingArchive 活值是执行判据 (decode→
    // archiveSnapshot→detail.desc→descTimestamps 全链真实跑, stamps 秒数组
    // 对上 5025,754,56 才算小时/分钟双形态多行全解析); 还原 = 无 desc 键的
    // bare 快照 (归 "") 净零, 队列/播放全程未碰。本体零网络腿。
    func runDescProbe() async {
        // 链门: 143 的 restored marker (双门分离契约)。
        print("HARNESS descProbe: waiting for 143 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("143-tags-restored", retries: 7200) { cont.resume() }
        }
        let fixture = """
        {"code":0,"data":{"owner":{"name":"stamps","mid":7},"cid":9,"pages":[{"cid":9,"page":1,"part":"main","duration":213}],"tags":[],"desc":"开场 1:23:45\\n副歌 12:34\\n结尾 0:56"}}
        """
        player.harnessSetArchiveDetailJSON(fixture)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let desc = player.playingArchive?.detail?.desc ?? ""
        let stamps = BiliVideoDetail.descTimestamps(desc).map { String($0.seconds) }
        player.note("desc probe planted \(desc.count) chars stamps=\(stamps.joined(separator: ","))")
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        print("HARNESS descProbe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "145-desc-stamps")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("145-desc-stamps") { cont.resume() }
        }
        // 还原: 无 desc 键的 bare 快照, 简介行消失净零。
        let bare = """
        {"code":0,"data":{"owner":{"name":"stamps","mid":7},"cid":9,"pages":[{"cid":9,"page":1,"part":"main","duration":213}],"tags":[]}}
        """
        player.harnessSetArchiveDetailJSON(bare)
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("desc probe done restored")
        // done.txt 单点终局移交 147 (链尾铁律: 摘调用不是写注释)。
        TestHarness.writeMarker(mode: "smoke", name: "145-desc-stamps-restored")
    }

    // 147-voice-search: 链尾单拍净零探测——CI 无麦克风无语音授权, 真识别腿
    // 不可跑; 种子 harnessVoiceTranscript 带首尾空白+句号, probe 经视图注册
    // 的 mic 触发闭包直进生产按钮路径 (106-follow-up 同构), cleanup 剥成
    // "播放晴天" 后真搜索, harnessSearchResults 行数是解码证据; 截图面 =
    // 搜索字段清洗词+麦克风钮+结果列表三件同框; 还原切回 home 净零。
    func runVoiceSearchProbe() async {
        // 链门: 145 的 restored marker (双门分离契约)。
        print("HARNESS voiceSearchProbe: waiting for 145 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("145-desc-stamps-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律), 搜索侧门也清。
        player.presentedSheet = nil
        player.harnessSearchResults = nil

        // 种子带 padding+句号: cleanup 必须剥成 "播放晴天" 才算真证据;
        // 消费路径 = mic 钮的种子分支 (startVoiceSearch), 与最终识别结果
        // 同一条 acceptTranscript→runSearch 路。
        print("HARNESS voiceSearchProbe: seed + present search tab"); fflush(stdout)
        player.harnessVoiceTranscript = "  播放晴天。  "
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // mic "tap": 视图 onAppear 注册的入口闭包, 直进生产按钮路径。
        TestHarness.voiceSearchTrigger?()
        try? await Task.sleep(nanoseconds: 3_500_000_000)
        let landed = player.harnessSearchResults?.count ?? -1
        player.note("voice probe landed results=\(landed)")
        TestHarness.writeMarker(mode: "smoke", name: "147-voice-search")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("147-voice-search") { cont.resume() }
        }

        // 还原: 切回 home + 摘触发闭包净零; 队列/播放本 probe 全程未碰。
        TestHarness.voiceSearchTrigger = nil
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("voice probe done restored")
        // done.txt 终局移交 148 (链尾铁律: 摘调用不是写注释)。
        TestHarness.writeMarker(mode: "smoke", name: "147-voice-search-restored")
    }

    // 149-cache-quota: 链尾单拍净零探测——clearStreamCache 清空 derived
    // 流缓存让配额 Section 成为 List 唯一段永在首屏 (缓存行多会推过折叠
    // 线), setCacheQuota(.mb200) 先归缺省档 (跨 launch UserDefaults 残
    // 留清净); CacheView 空列表照渲染配额 Picker (免挂流契约零网络腿),
    // 首拍缺省 200 MB, 选档拍 1 GB 档位, 还原回缺省+清 key+关 sheet。
    func runCacheQuotaProbe() async {
        // 链门: 147 的 restored marker (双门分离契约, 148 已砍除直连)。
        print("HARNESS cacheQuotaProbe: waiting for 147 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("147-voice-search-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil

        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        player.note("quota picker default " + LocalCacheQuotaStore.choice().label + " used bytes " + String(player.cacheBytesUsed))
        TestHarness.writeMarker(mode: "smoke", name: "149-cache-quota")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("149-cache-quota") { cont.resume() }
        }

        // 选档: didSet 持久化+enforceQuota+refresh, Picker 镜像重渲染。
        player.setCacheQuota(.gb1)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("quota picker now " + LocalCacheQuotaStore.choice().label + " after setCacheQuota")
        TestHarness.writeMarker(mode: "smoke", name: "149-cache-quota-gb1")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("149-cache-quota-gb1") { cont.resume() }
        }

        // 还原: 配额回缺省 (mirror+store), 关 sheet 净零; 流缓存是
        // derived 产物不再回填。restore 不走 recordPlay。
        player.setCacheQuota(.mb200)
        LocalCacheQuotaStore.clear()
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("quota probe done restored")
        TestHarness.writeMarker(mode: "smoke", name: "149-cache-quota-restored")
    }

    // 151-offsite-bv (feat 151 站外 BV 直达) 的净零单拍——零视图改动:
    // harnessSearchQuery 种子走 MusicSearchView onAppear 既有消费契约
    // (133 同构) → runSearch("BV1d6Et6WE8E") → BiliVideoLinkProbe.detect
    // 命中 → openOffsiteBV → 页表注入侧门免网络腿 → playSearchResult
    // (真实 bvid+cid=种子行身份, 真cid 豁免契约挂载必成) → dismiss 回
    // 播放面。detect 契约归片1钉测; 证据=note 链: presented=false
    // (只有成功 dismiss 会关 sheet) + track.bvid 对上 BV 号。
    func runOffsiteBVProbe() async {
        // 链门: 149 的 restored marker (双门分离契约, 深锚预算 3840)。
        print("HARNESS offsiteBVProbe: waiting for 149 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("149-cache-quota-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.harnessSearchResults = nil

        // 队列/在播快照——harnessRestoreQueue 的 nil 兜底是
        // [.bilibiliSample] 种子行, 还原必须传真快照别传 nil。
        let preQueue = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track

        // 页表注入: BiliPage 无 memberwise init (Decodable 主体杀构造器),
        // 走 JSONDecoder 真解码, 顺带盖容错 init 本体。BV 号=bilibiliSample
        // 真实 bvid, openOffsiteBV 的 playSearchResult(knownCID: 38935396652)
        // 与库行 cid 对上, 挂载走真cid 豁免。
        TestHarness.harnessOffsitePageList = [
            "BV1d6Et6WE8E": (try? JSONDecoder().decode([BiliPage].self, from: Data(
                "{\"page\":1,\"cid\":38935396652,\"duration\":181,\"part\":\"金玉良缘 DJ 降调版\"}".utf8))) ?? []
        ]

        // 种子即武装: onAppear 消费即跑 runSearch, BV 分支短路整套搜索
        // 机器 (resetSearchResults/recordSearch 都不碰)。
        player.harnessSearchQuery = "BV1d6Et6WE8E"
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 7_000_000_000)

        player.note("offsite bv track=\(player.track.bvid) presented=\(player.isSearchPresented) queue=\(player.queue.count)")
        TestHarness.writeMarker(mode: "smoke", name: "151-offsite-bv")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("151-offsite-bv") { cont.resume() }
        }

        // teardown: 清注入+种子, 队列/在播快照还原, 回 home 净零。
        player.isSearchPresented = false
        TestHarness.harnessOffsitePageList = nil
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessRestoreQueue(storedRows: preQueue, storedIndex: preIndex, storedTrack: preTrack)
        player.showTab(.home)
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("offsite bv probe done restored")
        // done.txt 单点终局移交 152-short-code (fa90ceb 契约: 移交=摘调
        // 用, 中间窗抢跑 finish 会杀链)——本窗只落 restored marker 供
        // 152 的链门消费。
        TestHarness.writeMarker(mode: "smoke", name: "151-offsite-bv-restored")
    }

    // 152-short-code (feat 152 b23.tv 短码直达) 的净零单拍——151 移交后
    // 走单拍: harnessSearchQuery 种 "https://b23.tv/fZcXWbF" (短码形状,
    // 151 的 BV 探测对它 miss) → BiliShortCodeProbe 命中 →
    // openOffsiteShortCode → 重定向侧门免网络腿探出 BV → 共享
    // mountOffsiteBV 尾 (页表注入侧门, 真cid 豁免挂载必成) → dismiss 回
    // 播放面。证据=note 链: presented=false (只有成功 dismiss 会关
    // sheet) + track.bvid 对上 BV 号。
    func runShortCodeProbe() async {
        // 链门: 151 的 restored marker (双门分离契约, 深锚预算 3840)。
        print("HARNESS shortCodeProbe: waiting for 151 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("151-offsite-bv-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.harnessSearchResults = nil

        // 队列/在播快照——harnessRestoreQueue 的 nil 兜底是
        // [.bilibiliSample] 种子行, 还原必须传真快照别传 nil。
        let preQueue = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track

        // 重定向侧门: 短码 fZcXWbF → 终态 URL (带真 BV); 页表侧门同
        // 151 种子 (BV=bilibiliSample 真实 bvid, openOffsiteBV 的
        // playSearchResult(knownCID: 38935396652) 挂载走真cid 豁免)。
        TestHarness.harnessShortCodeRedirect = [
            "fZcXWbF": "https://www.bilibili.com/video/BV1d6Et6WE8E"
        ]
        TestHarness.harnessOffsitePageList = [
            "BV1d6Et6WE8E": (try? JSONDecoder().decode([BiliPage].self, from: Data(
                "{\"page\":1,\"cid\":38935396652,\"duration\":181,\"part\":\"金玉良缘 DJ 降调版\"}".utf8))) ?? []
        ]

        // 种子即武装: onAppear 消费即跑 runSearch, BV 探测 miss → 短码
        // 分支 → 侧门解析 → 共享挂载尾。
        player.harnessSearchQuery = "https://b23.tv/fZcXWbF"
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 7_000_000_000)

        player.note("short code track=\(player.track.bvid) presented=\(player.isSearchPresented) queue=\(player.queue.count)")
        TestHarness.writeMarker(mode: "smoke", name: "152-short-code")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("152-short-code") { cont.resume() }
        }

        // teardown: 清注入+种子, 队列/在播快照还原, 回 home 净零。
        player.isSearchPresented = false
        TestHarness.harnessShortCodeRedirect = nil
        TestHarness.harnessOffsitePageList = nil
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessRestoreQueue(storedRows: preQueue, storedIndex: preIndex, storedTrack: preTrack)
        player.showTab(.home)
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("short code probe done restored")
        // 移交 154: 本窗恢复腿只落 restored marker 供 154 的链门消费,
        // done.txt 单点终局随链移接 (95/96 教训: 移交=摘调用不是写注释)。
        TestHarness.writeMarker(mode: "smoke", name: "152-short-code-restored")
    }
    // 154-download-quality (feat 154 下载音质) 的净零双拍——149 配额
    // Picker 同面同构 (isCacheManagerPresented 呈现 CacheView, 免挂流
    // 契约零网络腿): 首拍缺省 nil (Picker 显示"跟随流媒体音质"), 选档
    // 拍 30216 固定档 (Picker 镜像重渲染走模型存储属性, didSet 写
    // store), 还原回 nil+关 sheet 净零; done.txt 单点终局从 153 移接
    // (链尾铁律)。
    func runDownloadQualityProbe() async {
        // 链门: 152 的 restored marker (双门分离契约, 深锚预算同 152)。
        print("HARNESS downloadQualityProbe: waiting for 152 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("152-short-code-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil

        // 种子态归缺省: 走模型方法让 didSet 同步 store+镜像 (跨 launch
        // UserDefaults 残留清净; 直清 store 会漂移属性, 149 种前先清铁律)。
        player.setDownloadQuality(nil)
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        player.note("download quality default store=" + (LocalDownloadQualityStore.quality().map(String.init) ?? "follow"))
        TestHarness.writeMarker(mode: "smoke", name: "154-download-quality")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("154-download-quality") { cont.resume() }
        }

        // 选档拍: 模型存储属性 didSet 持久化, Picker 镜像重渲染显示 64K。
        player.setDownloadQuality(30216)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("download quality now store=" + (LocalDownloadQualityStore.quality().map(String.init) ?? "follow") + " label=" + (BilibiliStreamResolver.audioLabel(for: 30216) ?? "30216"))
        TestHarness.writeMarker(mode: "smoke", name: "154-download-quality-tier")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("154-download-quality-tier") { cont.resume() }
        }

        // 还原: 固定档回跟随 (didSet 清 store 同步镜像), 关 sheet 净零;
        // restore 不走 recordPlay。
        player.setDownloadQuality(nil)
        LocalDownloadQualityStore.clear()
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("download quality probe done restored")
        // 双门分离: restore 末尾写 -restored marker, 155 的门等这一只;
        // done.txt 单点终局移交 155 (链尾铁律, 153→154→155)。
        TestHarness.writeMarker(mode: "smoke", name: "154-download-quality-restored")
    }
    // 155-skip-silence (feat 155 跳过静音) 尾窗: 设置 sheet 的跳过静音
    // Toggle 面 (响度开关同位) + tick 门直驱面。门体抽出的
    // skipSilenceGateTick 与 syncFromPlayer 真路径同函数——免挂流 CI 无
    // 真实播放时钟, probe 以种子窗 [0,5] + 显式位置 0 直驱同一裁决
    // (期望 target=5.25=窗尾+0.25 余量, note 链报 pref/fired/target/回
    // 读)。种子/还原走 LocalSilenceStore+模型开关方法净零 (149 种前先清
    // 铁律); done.txt 单点终局从 154 移接 (链尾铁律)。
    func runSkipSilenceProbe() async {
        // 链门: 154 的 restored marker (双门分离契约, 深锚预算同 154)。
        print("HARNESS skipSilenceProbe: waiting for 154 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("154-download-quality-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律); 种前先清。
        player.presentedSheet = nil
        LocalSilenceStore.removeAll()

        // 开关面: 种子窗先落 (键直读模型当前曲), 开 sheet, 开 Toggle。
        LocalSilenceStore.save(
            bvid: player.track.bvid, cid: player.track.cid,
            [SilenceDetection.Window(start: 0, end: 5)]
        )
        player.setSkipSilence(true)
        player.presentedSheet = .preferences
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        player.note("skip silence pref=" + (LocalSkipSilencePrefStore.isOn() ? "1" : "0")
                    + " window=[0,5]")
        TestHarness.writeMarker(mode: "smoke", name: "155-skip-silence")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("155-skip-silence") { cont.resume() }
        }

        // 门面: 真路径同函数直驱, 位置 0 在窗内 → target 5.25 免挂流。
        let fired = player.skipSilenceGateTick(at: 0)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let back = LocalSilenceStore.windows(bvid: player.track.bvid, cid: player.track.cid)
        player.note("silence gate fired=" + (fired ? "1" : "0") + " target=5.25 windows=\(back.count)")
        TestHarness.writeMarker(mode: "smoke", name: "155-skip-silence-gate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("155-skip-silence-gate") { cont.resume() }
        }

        // 还原: 关开关+清 store+关 sheet 净零; restore 不走 recordPlay。
        player.setSkipSilence(false)
        LocalSilenceStore.removeAll()
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("skip silence probe done restored")
        // 双门分离: restore 末尾写 -restored marker 供 156 的链门消费;
        // done.txt 单点终局已移交 156-best-match (fa90ceb 契约: 移交=摘
        // 调用)——happy path finishSmoke 全仓回到新链尾一处。
        TestHarness.writeMarker(mode: "smoke", name: "155-skip-silence-restored")
    }
    // 156-best-match (feat 156 搜索最佳匹配置顶卡) 的净零双拍——拍1 走
    // harnessBestMatchQuery+Rows 双侧门 (harnessSearchQuery 契约) 直注
    // 三行免网络腿: 置顶卡行 ("晴天" 词级+包含命中) 排列表中间, 验评分
    // 挑出而非靠列表首位; CI gaia 降级下真搜索恒空, 卡面渲染必走种子。
    // 拍2 走 BestMatchPlan.topCard 纯函数种子直驱 (免挂流契约), note 报
    // 命中 bvid 判据 (BV1bm2=包含60+词级15)。还原=关 sheet+清四侧门,
    // 队列/播放全程未碰。finishSmoke 单点终局从 155 移交到此。
    func runBestMatchProbe() async {
        // 链门: 155 的 restored marker (双门分离契约)。
        print("HARNESS bestMatchProbe: waiting for 155 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("155-skip-silence-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.isSearchPresented = false
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil

        // 拍1: 卡面——三行种子, 置顶卡行排列表中间, 验评分挑出而非靠
        // 列表顺序; 零分行 ("路人甲"/"随机主题" 与 query 无交集) 不进卡。
        print("HARNESS bestMatchProbe: beat1 seed rows+query"); fflush(stdout)
        let bmRows = [
            BiliSearchItem(bvid: "BV1bm1", title: "路人甲的日常记录", author: "upA",
                           durationSeconds: 100, pic: nil, play: 1000),
            BiliSearchItem(bvid: "BV1bm2", title: "晴天 MV 高清修复版", author: "upB",
                           durationSeconds: 200, pic: nil, play: 2000),
            BiliSearchItem(bvid: "BV1bm3", title: "随机主题的杂谈", author: "upC",
                           durationSeconds: 300, pic: nil, play: 3000)
        ]
        player.harnessBestMatchRows = bmRows
        player.harnessBestMatchQuery = "晴天"
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let consumed = player.harnessBestMatchRows == nil && player.harnessBestMatchQuery == nil
        print("HARNESS bestMatchProbe: beat1 presented consumed=\(consumed)"); fflush(stdout)
        player.note("best match seeded consumed=\(consumed)")
        TestHarness.writeMarker(mode: "smoke", name: "156-best-match")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("156-best-match") { cont.resume() }
        }

        // 拍2: 纯函数直驱——同一种子行喂 topCard, note 报命中判据
        // (免挂流契约零网络腿; 行构造与拍1同构)。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS bestMatchProbe: beat2 topCard direct"); fflush(stdout)
        let top = BiliSearch.BestMatchPlan.topCard(items: bmRows, query: "晴天")?.bvid
        print("HARNESS bestMatchProbe: beat2 top=\(top ?? "nil") expect=BV1bm2"); fflush(stdout)
        player.note("best match top=\(top ?? "nil")")
        TestHarness.writeMarker(mode: "smoke", name: "156-best-match-gate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("156-best-match-gate") { cont.resume() }
        }

        // 还原: 关 sheet + 清四侧门, 净零。队列/播放本 probe 全程未碰。
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessBestMatchRows = nil
        player.harnessBestMatchQuery = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("best match probe done restored")
        // 双门分离: restore 末尾写 -restored marker。done.txt 单点终局
        // 移交到 159 (fa90ceb 契约)——本窗只开门不终局。
        TestHarness.writeMarker(mode: "smoke", name: "156-best-match-restored")
    }
    // 159-season-detail (feat 159 合集详情页动作对齐) 的净零双拍——拍1
    // harnessSeedBrowseQueue 种 4 行免挂流队列 + harnessSpaceSeason 侧门
    // 直注合成整季 (138 同构, 免 view 网络腿), presentedSheet=.season 冻
    // 结完成键+溢出菜单面; 拍2 关 sheet 后走 AppDeepLink.season (锚
    // items.first bvid——BiliSeason.decode 保证 items 非空) 生成 URL→
    // WidgetCommand.parse→applyWidgetCommand 全链重呈现, 分派腿
    // openSeasonDeepLink 同走 harnessSpaceSeason 侧门免网络。还原=关
    // sheet+清侧门种子+78 契约 harnessRestoreQueue 回种子前队列。
    // finishSmoke 单点终局从 156 移交到此。
    func runSeasonProbe() async {
        // 链门: 156 的 restored marker (双门分离契约)。
        print("HARNESS seasonProbe: waiting for 156 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("156-best-match-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.isSearchPresented = false

        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedBrowseQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)

        // 合成整季 (138 拍2 同构): 2 集非空 items, 锚 bvid=首集。
        let probeItems = [
                BiliSearchItem(bvid: "BV1probeOpen01", title: "probe season ep one", author: "probe uploader",
                               durationSeconds: 240, pic: nil, play: 900),
                BiliSearchItem(bvid: "BV1probeOpen02", title: "probe season ep two", author: "probe uploader",
                               durationSeconds: 512, pic: nil, play: 700),
        ]
        let probeSeason = BiliSeason(id: 15901, title: "probe season one",
            items: probeItems.enumerated().map { BiliPlaylistEntry(item: $0.element, cid: UInt64(15901 + $0.offset)) })
        TestHarness.harnessSpaceSeason = probeSeason

        // 拍1: 合集 sheet 面——完成键+溢出菜单同位冻结 (直挂种子, 零网络)。
        print("HARNESS seasonProbe: beat1 season sheet"); fflush(stdout)
        player.presentedSheet = .season(probeSeason)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("season detail presented title=\(probeSeason.title)")
        TestHarness.writeMarker(mode: "smoke", name: "159-season-detail")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("159-season-detail") { cont.resume() }
        }

        // 拍2: 深链腿——生成→parse→dispatch 全链重呈现 (真 URL 形状);
        // 侧门种子保持, openSeasonDeepLink 免 view 网络腿。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS seasonProbe: beat2 deeplink round trip"); fflush(stdout)
        let seasonURL = AppDeepLink.season("BV1probeOpen01")
        if let parsed = WidgetCommand.parse(seasonURL) {
            player.applyWidgetCommand(parsed)
        } else {
            player.note("season deeplink parse FAILED")
        }
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("season deeplink represented url=\(seasonURL.absoluteString)")
        TestHarness.writeMarker(mode: "smoke", name: "159-season-link")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("159-season-link") { cont.resume() }
        }

        // 还原: 关 sheet + 清侧门种子 + 78 契约队列回填, 净零。
        player.presentedSheet = nil
        TestHarness.harnessSpaceSeason = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count
        print("HARNESS seasonProbe: restored rows=\(player.queue.count) expected=\(preRows.count) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("season probe restored restoredOK=\(restoredOK)")
        // 双门分离: restore 末尾写 -restored marker; done.txt 单点终局
        // 移交到 161 (fa90ceb 契约)——本窗只开门不终局。
        TestHarness.writeMarker(mode: "smoke", name: "159-season-detail-restored")
    }
    // 161-polish (feat 161 打磨) 的净零单拍——播放页传输键面:
    // harnessSeedBrowseQueue 种 4 行免挂流队列 + harnessRestoreQueue 摆尾
    // (游标停末行), repeatMode=.one 时 canSkipForward=true (manualSkipAdvance
    // 解锁面, 旧行为 false), .off 同位对照 (止步面) 顺带过;
    // isPlayerPresented 冻 feed 让传输键 (MusicHomeView:1245
    // .disabled(!canSkipForward)) 同位入镜, 零 play 零挂流。
    // 还原=repeatMode 回填+队列回填, 净零。finishSmoke 单点终局
    // 从 159 移交到此 (fa90ceb 契约)。
    func runPolishProbe() async {
        // 链门: 159 的 restored marker (双门分离契约)。
        print("HARNESS polishProbe: waiting for 159 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("159-season-detail-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.isSearchPresented = false

        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let preRepeat = player.repeatMode
        player.harnessSeedBrowseQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 摆尾: restore 路径把游标停到队列末行 (免构造 DemoTrack 行)。
        player.harnessRestoreQueue(storedRows: player.queue,
                                   storedIndex: player.queue.count - 1,
                                   storedTrack: player.queue.last)
        try? await Task.sleep(nanoseconds: 500_000_000)

        // 拍1: repeat-one 队尾传输键——canSkipForward=true 入镜。
        player.repeatMode = .one
        let skipOne = player.canSkipForward
        player.isPlayerPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("polish repeat-one tail skip=\(skipOne) index=\(player.queueIndex) count=\(player.queue.count)")
        TestHarness.writeMarker(mode: "smoke", name: "161-polish-repeat")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("161-polish-repeat") { cont.resume() }
        }
        // 拍1 收尾: 关播放页并恢复自动续播。
        player.repeatMode = .off
        player.isPlayerPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)

        // 还原: repeatMode 回填+队列回填, 净零。
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.repeatMode = preRepeat
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count
        print("HARNESS polishProbe: restored rows=\(player.queue.count) expected=\(preRows.count) restoredOK=\(restoredOK)"); fflush(stdout)
        player.note("polish probe restored restoredOK=\(restoredOK)")
        // 双门分离: restore 末尾写 -restored marker; done.txt 单点终局
        // 已从 161 逐窗移交至 167 链尾 (fa90ceb 契约)——此处只落 marker。
        TestHarness.writeMarker(mode: "smoke", name: "161-polish-repeat-restored")
    }
    // 163-about-zoom: 片5 尾窗——关于 sheet 面 + 封面放大 viewer 双拍。
    // 链门=161 的 restored marker (双门分离契约)。两拍零网络: 关于页是
    // 静态 Form, 放大 viewer 与舞台同一 CachedArtwork 载荷 (挂载失败也是
    // 同面: black+note 占位)。旗驱呈现与 112-account 同族 (probe 走
    // harness 侧同一呈现路径, 不模拟手势)。还原=两旗回填净零。
    // finishSmoke 单点终局从 161 移交到此再移交 164 (fa90ceb 契约)。
    func runAboutZoomProbe() async {
        print("HARNESS aboutZoomProbe: waiting for 161 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("161-polish-repeat-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet/放大面先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        playerCover = nil

        // 拍1: 关于 sheet 面——版本+数据来源说明。
        player.isAboutPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("about sheet presented about=\(player.isAboutPresented)")
        TestHarness.writeMarker(mode: "smoke", name: "163-about-zoom")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("163-about-zoom") { cont.resume() }
        }

        player.isAboutPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        playerCover = .artwork
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("cover zoom presented zoom=\(playerCover == .artwork)")
        TestHarness.writeMarker(mode: "smoke", name: "163-about-zoom-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("163-about-zoom-2") { cont.resume() }
        }

        // 还原: 关放大面净零。
        playerCover = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("about zoom probe restored")
        // 双门分离: restore 末尾写 -restored marker (族规=首拍名)。
        // done.txt 终局移交 164: finishSmoke 摘调用随链尾生长迁移。
        TestHarness.writeMarker(mode: "smoke", name: "163-about-zoom-restored")
    }
    // 164-library-stats: 片6 尾窗——曲库统计页单面双判据。链门=163 的
    // restored marker (双门分离契约)。种子走 harnessSeedStatsQueue (四行
    // 异 bvid BVstat0-3, 库即队列两艺人两专辑, 免挂流零 play) +
    // harnessSeedRecap (tally 12/5/3/1 让榜四行全序, 艺人聚合 17/4);
    // note 三判据 total/艺人/曲目, 还原双向净零 (queue+recap)。
    // finishSmoke 单点终局从 163 移交到此 (fa90ceb 契约)。
    func runStatsProbe() async {
        print("HARNESS statsProbe: waiting for 163 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("163-about-zoom-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil

        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldCounts = player.playCounts
        let oldRecent = player.recentBvids

        player.harnessSeedStatsQueue()
        let now = Date().timeIntervalSince1970
        player.harnessSeedRecap(
            tally: ["BVstat0": 12, "BVstat1": 5, "BVstat2": 3, "BVstat3": 1],
            history: ["BVstat0": now, "BVstat1": now, "BVstat2": now, "BVstat3": now]
        )
        try? await Task.sleep(nanoseconds: 1_000_000_000)

        // 拍1: 统计页全貌——hero 三卡 + 艺人榜 (17/4) + 四行异 bvid 曲目榜。
        player.presentedSheet = .stats
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let artists = player.listeningReport.artists
        player.note("stats total=\(player.listenStatsTotal) artists=\(artists.map { "\($0.name):\($0.count)" }.joined(separator: "|")) top=\(player.listeningReport.allRows.count)")
        TestHarness.writeMarker(mode: "smoke", name: "164-library-stats")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("164-library-stats") { cont.resume() }
        }

        // 还原: 收 sheet + queue/recap 双向净零; 净零判据走 note (161 的
        // .off 同位对照族)——还原后艺人/曲目榜应双双清空。
        player.presentedSheet = nil
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: oldCounts, mirrorRecent: oldRecent)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("stats probe restored artists=\(player.listeningReport.artists.count) top=\(player.listeningReport.allRows.count)")
        // 双门分离: restore 末尾写 -restored marker (族规=首拍名)。
        // done.txt 终局移交 165: finishSmoke 摘调用随链尾生长迁移。
        TestHarness.writeMarker(mode: "smoke", name: "164-library-stats-restored")
    }
    // 165-queue-duration: 队列时长统计尾窗——队列 sheet browse 头副行
    // (共 N 首 · 总时长 · 剩余)。链门=164 的 restored marker (双门分离
    // 契约)。种子走 harnessSeedStatsQueue (四行免挂流, queueIndex=0,
    // total=remaining=4d) + harnessSetQueueIndex(2) 让拍2 的剩余侧
    // 减半成对照; note 两判据 (拍1 全量/剩余同值, 拍2 剩余减半),
    // 还原双向净零 (queue)。
    // finishSmoke 单点终局从 164 移交到此 (fa90ceb 契约)。
    func runQueueDurationProbe() async {
        print("HARNESS queueDurationProbe: waiting for 164 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("164-library-stats-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil

        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track

        player.harnessSeedStatsQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)

        // 拍1: browse 队列头副行——游标在首行, total 与 remaining 同值。
        player.presentedSheet = .queue
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let first = PlaybackState.queueDurationSummary(
            order: player.queuePlaybackOrder,
            durations: player.queue.map(\.duration),
            currentIndex: player.queueIndex)
        player.note("queue duration head count=\(player.queue.count) total=\(first.total) remaining=\(first.remaining) label=\(PlaybackState.queueDurationLabel(count: player.queue.count, total: first.total, remaining: first.remaining))")
        TestHarness.writeMarker(mode: "smoke", name: "165-queue-duration")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("165-queue-duration") { cont.resume() }
        }

        // 拍2: 游标推到第三行——剩余侧减半 (2d), total 不动, 同位对照。
        player.harnessSetQueueIndex(2)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let mid = PlaybackState.queueDurationSummary(
            order: player.queuePlaybackOrder,
            durations: player.queue.map(\.duration),
            currentIndex: player.queueIndex)
        player.note("queue duration mid index=\(player.queueIndex) total=\(mid.total) remaining=\(mid.remaining)")
        TestHarness.writeMarker(mode: "smoke", name: "165-queue-duration-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("165-queue-duration-2") { cont.resume() }
        }

        // 还原: 收 sheet + 队列净零; 判据走 note (161 的 .off 同位对照族)。
        player.presentedSheet = nil
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("queue duration probe restored count=\(player.queue.count)")
        // 双门分离: restore 末尾写 -restored marker (族规=首拍名);
        // done.txt 单点终局 (165 承接 164)——链尾最后一只 finishSmoke。
        TestHarness.writeMarker(mode: "smoke", name: "165-queue-duration-restored")
        // done.txt 终局移交 166: finishSmoke 摘调用随链尾生长迁移 (fa90ceb 契约)。
    }

    // finishSmoke 单点终局从 165 移交到此 (fa90ceb 契约)。
    func runQueueJumpProbe() async {
        print("HARNESS queueJumpProbe: waiting for 165 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("165-queue-duration-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清 (跨 launch 残留铁律)。
        player.presentedSheet = nil

        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track

        player.harnessSeedStatsQueue()
        player.harnessSetQueueIndex(1)
        try? await Task.sleep(nanoseconds: 1_000_000_000)

        // 拍1: 打开队列 sheet——onAppear 自动居中定位行1 (四行中部)。
        player.presentedSheet = .queue
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("queue jump open index=\(player.queueIndex) count=\(player.queue.count) id=\(player.currentQueueRowID)")
        TestHarness.writeMarker(mode: "smoke", name: "166-queue-jump")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("166-queue-jump") { cont.resume() }
        }

        // 拍2: 游标推到行3——onChange 自动重定位, 同位对照居中跟随。
        player.harnessSetQueueIndex(3)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.note("queue jump follow index=\(player.queueIndex) id=\(player.currentQueueRowID)")
        TestHarness.writeMarker(mode: "smoke", name: "166-queue-jump-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("166-queue-jump-2") { cont.resume() }
        }

        // 还原: 收 sheet + 队列净零; 判据走 note。
        player.presentedSheet = nil
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("queue jump probe restored count=\(player.queue.count)")
        // 双门分离: restore 末尾写 -restored marker (族规=首拍名);
        // done.txt 单点终局 (166 承接 165)。
        TestHarness.writeMarker(mode: "smoke", name: "166-queue-jump-restored")
        // done.txt 终局移交 167: finishSmoke 摘调用随链尾生长迁移 (fa90ceb 契约)。
    }

    // finishSmoke 单点终局从 166 移交到此 (fa90ceb 契约)。
    func runHapticsToggleProbe() async {
        print("HARNESS hapticsToggleProbe: waiting for 166 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("166-queue-jump-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 左残 sheet 先清; 开关面先显式回默认开 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.setHaptics(true)

        // 拍1: 设置 sheet 的触感反馈行, 默认态 on。
        player.presentedSheet = .preferences
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        player.note("haptics pref=1 (default)")
        TestHarness.writeMarker(mode: "smoke", name: "167-haptics-toggle")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("167-haptics-toggle") { cont.resume() }
        }

        // 拍2: setHaptics(false) 同一 row 翻成 off——开关面+静态门同源。
        player.setHaptics(false)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.note("haptics pref=0 (tapped off) gate=" + (Haptics.isEnabled ? "1" : "0"))
        TestHarness.writeMarker(mode: "smoke", name: "167-haptics-toggle-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("167-haptics-toggle-2") { cont.resume() }
        }

        // 还原: 开关回默认开 + 关 sheet 净零; 判据走 note。
        player.setHaptics(true)
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("haptics probe done restored=1")
        // 双门分离: restore 末尾写 -restored marker (族规=首拍名);
        // done.txt 单点终局 (167 承接 166)——链尾最后一只 finishSmoke。
        TestHarness.writeMarker(mode: "smoke", name: "167-haptics-toggle-restored")
        // done.txt 终局移交 168: finishSmoke 摘调用随链尾生长迁移 (fa90ceb 契约)。
    }

    /// 171-audio-cellular: 蜂窝独立音质档净零双拍——chip Menu 无法编程
    /// 呈现, 证据全走 note 链 (诊断栏 overlay 落在 01 底部): 镜像钉
    /// resolvedStreamAudioID 四形态 (蜂窝咬合/Wi-Fi 休眠/nil 跟随) +
    /// data saver 末位定谳, 存储侧 LocalCellularQualityStore 同步落笔。
    /// setCellularQuality 只在 pathIsExpensive 时强制重解析, CI 模拟器
    /// 是 Wi-Fi 面, 全程无网络腿。
    func runAudioCellularProbe() async {
        // 链门: 167 的 restored marker (双门分离契约)。
        print("HARNESS audioCellularProbe: waiting for 167 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("167-haptics-toggle-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 蜂窝档跨 launch 回跟随 Wi-Fi (存储键持久化)。
        player.setCellularQuality(nil)
        try? await Task.sleep(nanoseconds: 800_000_000)
        // 拍1: 蜂窝档开——30280 存储侧落笔; 纯函数镜像: 蜂窝链上咬合,
        // Wi-Fi 链上休眠, nil 跟随, data saver 末位仍压成低档。
        player.setCellularQuality(30280)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cellRes = PlaybackState.resolvedStreamAudioID(requested: 30216, cellular: player.preferredCellularQuality, isExpensive: true)
        let wifiRes = PlaybackState.resolvedStreamAudioID(requested: 30216, cellular: player.preferredCellularQuality, isExpensive: false)
        let followRes = PlaybackState.resolvedStreamAudioID(requested: 30216, cellular: nil, isExpensive: true)
        let saverRes = PlaybackState.dataSaverAudioID(dataSaverOn: true, isExpensive: true, requested: cellRes, lowID: 30216)
        player.note("cellular on live=\(player.preferredCellularQuality ?? -1) stored=\(LocalCellularQualityStore.quality() ?? -1) exp=\(cellRes ?? -1) wifi=\(wifiRes ?? -1) follow=\(followRes ?? -1) saver=\(saverRes ?? -1) expected=30280:30280:30280:30216:30216:30216")
        TestHarness.writeMarker(mode: "smoke", name: "171-audio-cellular")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("171-audio-cellular") { cont.resume() }
        }
        // 拍2: 清档——跟随 Wi-Fi 档, 存储侧净零 (nil 写回)。
        player.setCellularQuality(nil)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let clearedRes = PlaybackState.resolvedStreamAudioID(requested: 30216, cellular: player.preferredCellularQuality, isExpensive: true)
        player.note("cellular off live=\(player.preferredCellularQuality ?? -1) stored=\(LocalCellularQualityStore.quality() ?? -1) exp=\(clearedRes ?? -1) expected=-1:-1:30216")
        TestHarness.writeMarker(mode: "smoke", name: "171-audio-cellular-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("171-audio-cellular-2") { cont.resume() }
        }
        // 还原净零: 根页无呈现残留, 蜂窝档已在拍2 清除。双门分离:
        // restore 末尾写 -restored marker (族规=首拍名)——done.txt
        // 单点终局承接 (177 承接 171)。
        player.note("cellular probe done restored live=\(player.preferredCellularQuality ?? -1) expected=-1")
        TestHarness.writeMarker(mode: "smoke", name: "171-audio-cellular-restored")
    }

    /// 177-qr-login: 扫码登录净零双拍——账号页 sheet 内 navigationDestination
    /// 推进 (非独立 sheet), 拍1 真跑 generate 腿 (免签名端点, CoreImage 现渲
    /// 200pt 位图, 视图自报 note), 拍2 收页回账号页; 无扫描就没有 confirmed,
    /// 轮询随视图消失取消, 凭据零触碰。done.txt 单点终局承接 (177 承接 171),
    /// finishSmoke 移交 192 (新链尾)。
    func runQRLoginProbe() async {
        // 链门: 171 的 restored marker (双门分离契约)。
        print("HARNESS qrLoginProbe: waiting for 171 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("171-audio-cellular-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 账号页与 QR 推进旗跨 launch 均不持久, 呈现态先归零再开拍。
        if player.isQRLoginPresented {
            player.isQRLoginPresented = false
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 拍1: 开账号页 sheet, 等挂载稳了再推 QR 页——视图 .task 自跑
        // generate→poll 循环, 二维码现渲后视图自报 note。
        player.isAccountPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.isQRLoginPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("qr login presented live=\(player.isQRLoginPresented) expected=true")
        TestHarness.writeMarker(mode: "smoke", name: "177-qr-login")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("177-qr-login") { cont.resume() }
        }
        // 拍2: 收 QR 页回账号页——.task 随视图消失取消轮询腿零残留,
        // onChange 自动重读身份 (navInfo 免签名读腿)。
        player.isQRLoginPresented = false
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("qr login settled live=\(player.isQRLoginPresented) expected=false")
        TestHarness.writeMarker(mode: "smoke", name: "177-qr-login-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("177-qr-login-settled") { cont.resume() }
        }
        // 还原净零: 收账号页 sheet, 凭据零触碰。双门分离: restore 末尾写
        // -restored marker (族规=首拍名)——done.txt 单点终局承接 (192 承接
        // 177), finishSmoke 已移交新链尾。
        player.isAccountPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("qr login probe done restored live=\(player.isQRLoginPresented) expected=false")
        TestHarness.writeMarker(mode: "smoke", name: "177-qr-login-restored")
    }

    /// 195-comment-space: 评论头像块直达 UP 主空间页净零单拍——177 移交
    /// 链尾后开评论 sheet 常规页签 (免挂流种子自带 mid=3/4), 行渲染后经
    /// TestHarness.commentSpaceTrigger 头像块点击推入 SpaceVideosView
    /// (knownMID 直入免 resolve 网络腿) 拍空间页头部 (拍1), 收 sheet 还
    /// 原 (settled)。无本地状态落笔, 单拍+还原即净零。done.txt 单点终
    /// 局由新链尾承接 (196 承接 195), finishSmoke 已移交。
    func runCommentSpaceProbe() async {
        // 链门: 177 的 restored marker (双门分离契约)。
        print("HARNESS commentSpaceProbe: waiting for 177 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("177-qr-login-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 拍1: 常规页签开评论 sheet (种子行 onAppear 挂头像触发器)。
        player.presentedSheet = .comments("BV1FT30Orphan0")
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("comment space trigger live=\(TestHarness.commentSpaceTrigger != nil) expected=true")
        TestHarness.commentSpaceTrigger?()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // 推入后首行离屏 onDisappear 清触发器=推入判据 (note 链)。
        player.note("comment space pushed trigger-gone=\(TestHarness.commentSpaceTrigger == nil) expected=true")
        TestHarness.writeMarker(mode: "smoke", name: "195-comment-space")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("195-comment-space") { cont.resume() }
        }
        // settled: 收 sheet 还原——无状态落笔, 表面归零即净零。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("comment space probe done restored live=\(player.presentedSheet == nil) expected=true")
        TestHarness.writeMarker(mode: "smoke", name: "195-comment-space-settled")
        // done.txt 单点终局承接 (196 承接 195), finishSmoke 移交新链尾。
    }

    /// 196-comment-mention: @提及段直达 UP 主空间页净零单拍——195 移交
    /// 链尾后开评论 sheet 常规页签 (免挂流种子行首个命中段 SmokeSeeder),
    /// 行渲染后经 TestHarness.commentMentionTrigger 提及段点击推入
    /// SpaceVideosView (knownMID 直入免 resolve 网络腿) 拍空间页头部
    /// (拍1), 收 sheet 还原 (settled)。无本地状态落笔, 单拍+还原即净零。
    /// done.txt 单点终局承接 (196 承接 195), finishSmoke 已移交新链尾。
    func runCommentMentionProbe() async {
        // 链门: 195 的 settled marker (双门分离契约)。
        print("HARNESS commentMentionProbe: waiting for 195 settled marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("195-comment-space-settled", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 拍1: 常规页签开评论 sheet (种子行 onAppear 挂提及触发器)。
        player.presentedSheet = .comments("BV1FT30Orphan0")
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("comment mention trigger live=\(TestHarness.commentMentionTrigger != nil) expected=true")
        TestHarness.commentMentionTrigger?()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // 推入后首行离屏 onDisappear 清触发器=推入判据 (note 链)。
        player.note("comment mention pushed trigger-gone=\(TestHarness.commentMentionTrigger == nil) expected=true")
        TestHarness.writeMarker(mode: "smoke", name: "196-comment-mention")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("196-comment-mention") { cont.resume() }
        }
        // settled: 收 sheet 还原——无状态落笔, 表面归零即净零。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("comment mention probe done restored live=\(player.presentedSheet == nil) expected=true")
        TestHarness.writeMarker(mode: "smoke", name: "196-comment-mention-settled")
    }

    /// 198-reply-thread-paging: 楼中楼分页净零双拍——196 移交链尾后经侧
    /// 门 replyThreadPageInject 注入两页楼内行 (楼主行 nestedCount=25, 页1
    /// 20 行+页2 5 行, 行数和=nestedCount 保证药丸第二拍自然收敛), 开评论
    /// sheet 拍展开后 20/25 药丸在 (拍1), 再经 replyThreadMoreTrigger 加载
    /// 更多拍 25/25 药丸消失 (拍2, pn 由 ThreadPagePlan ceil 折算, 侧门按
    /// 序弹页零网络腿); 还原净零: sheet 收起+注入表清空+根行/触发器/出站
    /// 归零。done.txt 单点终局承接 (198 承接 196), 链尾最后一只 finishSmoke。
    func runReplyThreadPagingProbe() async {
        // 链门: 196 的 settled marker (双门分离契约——196 无还原腿,
        // settled 即终态)。
        print("HARNESS replyThreadPagingProbe: waiting for 196 settled marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("196-comment-mention-settled", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 注入两页楼内行+楼主行: 侧门键=rpid, 键在=免网络腿, 页序弹尽
        // 视为空页 (种子保证 20+5=25 恰等于 nestedCount, 两拍内弹尽)。
        var pageOne: [BiliComment] = []
        var pageTwo: [BiliComment] = []
        for i in 0..<20 {
            pageOne.append(BiliComment(id: "smoke-reply-198-a\(i)", uname: "分页甲\(i)", avatarURL: nil, message: "页一楼内第\(i)条", like: i, action: 0, nestedCount: 0, nested: [], timeText: "1小时前"))
        }
        for i in 0..<5 {
            pageTwo.append(BiliComment(id: "smoke-reply-198-b\(i)", uname: "分页乙\(i)", avatarURL: nil, message: "页二楼内第\(i)条", like: i, action: 0, nestedCount: 0, nested: [], timeText: "2小时前"))
        }
        TestHarness.replyThreadPageInject["smoke-rpid-198"] = [pageOne, pageTwo]
        TestHarness.replyThreadRootRow = BiliComment(id: "smoke-rpid-198", uname: "楼主行", avatarURL: nil, message: "楼中楼分页楼主行", like: 5, action: 0, nestedCount: 25, nested: [], timeText: "3小时前")
        player.note("reply thread paging seeded pages=2 loaded=0 total=25")
        // 拍1: 开评论 sheet, 根行插普通列表首位, 行 onAppear 武装展开/
        // 加载更多触发器 (只根行武装); 触发器幂等展开后拍 20/25。
        player.presentedSheet = .comments("BV1FT30Orphan0")
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let expandArmed = TestHarness.replyThreadExpandTrigger != nil
        player.note("reply thread paging expand armed=" + String(expandArmed) + " expected=true")
        TestHarness.replyThreadExpandTrigger?()
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let loadedAfterExpand = TestHarness.replyThreadLoadedRows ?? -1
        player.note("reply thread paging after expand loaded=" + String(loadedAfterExpand) + " expected=20 pill visible")
        TestHarness.writeMarker(mode: "smoke", name: "198-reply-thread-paging")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("198-reply-thread-paging") { cont.resume() }
        }
        // 拍2: 加载更多触发器 (仅展开态生效), 注入页2 弹出 5 行,
        // loaded=25=nestedCount → 药丸收敛消失, pn 折算 3 已越界不再取页。
        let moreArmed = TestHarness.replyThreadMoreTrigger != nil
        TestHarness.replyThreadMoreTrigger?()
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let loadedAfterMore = TestHarness.replyThreadLoadedRows ?? -1
        player.note("reply thread paging after more loaded=" + String(loadedAfterMore) + " expected=25 pill gone armed=" + String(moreArmed))
        TestHarness.writeMarker(mode: "smoke", name: "198-reply-thread-paging-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("198-reply-thread-paging-settled") { cont.resume() }
        }
        // 还原净零: 收 sheet, 注入表/根行/触发器/出站同口清零。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        TestHarness.replyThreadPageInject = [:]
        TestHarness.replyThreadRootRow = nil
        TestHarness.replyThreadExpandTrigger = nil
        TestHarness.replyThreadMoreTrigger = nil
        TestHarness.replyThreadLoadedRows = nil
        player.note("reply thread paging probe done restored inject=0 loaded=nil")
        TestHarness.writeMarker(mode: "smoke", name: "198-reply-thread-paging-restored")
        // 链尾移交: finishSmoke 归 200-detail-owner-link (摘调用, 只留一处)。
    }

    // 200-detail-owner-link (feat 200 详情卡 UP 主直达): 198 移交链尾后的
    // 净零探测——等 198 restored marker (双门契约, 200 是新链尾), 注入 view
    // 详情 (owner=stamps mid=7), 详情卡 owner 名按钮 onAppear 武装触发器,
    // probe 触发真 Button action: presentedSheet = .spaceVideos(名, mid)。
    // CI 无 SESSDATA 但 mid 直入免解析免网络腿, 空间页 sheet 的关注行走
    // 未登录确定表面。还原=收 sheet+恢复 145 族 bare 详情 (owner 保留,
    // tags/desc 空)。
    func runDetailOwnerLinkProbe() async {
        print("HARNESS detailOwnerLinkProbe: waiting for 198 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("198-reply-thread-paging-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 注入 view 详情: owner=stamps mid=7, 无 tags 无 desc (145 族 bare
        // 变体, 详情卡 owner 行是唯一变量面)。
        let fixture = "{\"code\":0,\"data\":{\"owner\":{\"name\":\"stamps\",\"mid\":7},\"cid\":9,\"pages\":[{\"cid\":9,\"page\":1,\"part\":\"main\",\"duration\":213}],\"tags\":[],\"desc\":\"\"}}"
        player.harnessSetArchiveDetailJSON(fixture)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let detail = player.playingArchive?.detail
        player.note("detail owner link planted name=" + (detail?.ownerName ?? "nil") + " mid=" + String(detail?.ownerMid ?? 0) + " expected=stamps/7")
        // 拍1: 触发器武装即拍 (按钮在详情卡上, 播放页是基础表面)。
        let armed = TestHarness.detailOwnerTrigger != nil
        player.note("detail owner link trigger armed=" + String(armed) + " expected=true")
        TestHarness.writeMarker(mode: "smoke", name: "200-detail-owner-link")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("200-detail-owner-link") { cont.resume() }
        }
        // 拍2: 触发真 action, presentedSheet 换成空间页 sheet=推入证据
        // (note 链是跨机判据), SpaceVideosView mid=7 直入无解析腿。
        TestHarness.detailOwnerTrigger?()
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let pushed = player.presentedSheet?.id ?? "nil"
        player.note("detail owner link pushed id=" + pushed + " expected=spaceVideos-stamps-7")
        TestHarness.writeMarker(mode: "smoke", name: "200-detail-owner-link-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("200-detail-owner-link-settled") { cont.resume() }
        }
        // 还原净零: 收 sheet + 触发器出站同口清零; 开拍注入的已是 145 族
        // bare 变体 (desc 空串与无 desc 键同渲染门), 表面即基线无需回注。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        TestHarness.detailOwnerTrigger = nil
        player.note("detail owner link probe done restored sheet=nil trigger=nil")
        TestHarness.writeMarker(mode: "smoke", name: "200-detail-owner-link-restored")
        // 链尾移交: finishSmoke 归 201-playlist-move (摘调用, 只留一处)。
    }

    // 201-playlist-move (feat 201 歌单多选移动): 200 移交链尾后的净零探
    // 测——等 200 restored marker (双门契约, 201 是新链尾)。种 A=3 曲
    // B=1 曲两歌单 (98 契约: real bvid 免挂流), 呈现 A 详情, move drill
    // 旗进多选 (前 2 行勾选) + 900ms 后升起移动 sheet, sheet onAppear 读
    // target 预选 B 行; 拍1=多选批次 pills+sheet 表面。fire 触发与移动按
    // 钮同一 confirm(transfer) path (add 目标+remove 源=移动不复制), note 断言
    // A 余 1 曲 B 增至 3 曲, 拍2=settled。还原=收详情+清三旗+删两歌单+
    // 队列快照回放。无网络腿。
    func runPlaylistMoveProbe() async {
        print("HARNESS playlistMoveProbe: waiting for 200 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("200-detail-owner-link-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 详情呈现与三旗先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isPlaylistDetailHarnessPresented = false
        player.harnessPlaylistMoveDrill = false
        player.harnessPlaylistMoveTarget = ""
        player.harnessPlaylistMoveFire = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let sourceName = "probe move A"
        let targetName = "probe move B"
        LocalPlaylistStore.delete(sourceName)
        LocalPlaylistStore.delete(targetName)
        player.harnessRefreshPlaylists()
        player.harnessSeedMoveQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 4 else {
            // 前 2 行搬走 + 目标歌单 1 首独占 bvid 需 4 曲; 短种按 98 契
            // 约 park 链 (restored marker 照写, park 路径降级自终结;
            // 链尾已移交 207, 本守卫换种后恒满足仅作防御)。
            player.note("move probe seed short=\(seedBvids.count)")
            print("HARNESS playlistMoveProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "201-playlist-move-restored")
            TestHarness.finishSmoke()
            return
        }
        // A=[b0,b1,b2] B=[b3]: 前 2 行 (b0,b1) 搬走, 终态 A=1 B=3——与
        // confirm(transfer) 的 add+remove 契约逐曲对齐。
        LocalPlaylistStore.create(sourceName)
        LocalPlaylistStore.append(bvids: [seedBvids[0], seedBvids[1], seedBvids[2]], name: sourceName)
        LocalPlaylistStore.create(targetName)
        LocalPlaylistStore.append(bvids: [seedBvids[3]], name: targetName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // target 先种 (sheet onAppear 读到即预选 B 并消费), drill 后种
        // (详情 onAppear 消费进多选, 900ms 后升 sheet)。
        player.harnessPlaylistMoveTarget = targetName
        player.harnessPlaylistMoveDrill = true
        player.harnessPlaylistDetailName = sourceName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        let beforeA = player.playlistTracks(name: sourceName).count
        let beforeB = player.playlistTracks(name: targetName).count
        player.note("move probe seeded A=\(beforeA) B=\(beforeB) expected=3/1 sheet up")
        print("HARNESS playlistMoveProbe: seeded A=\(beforeA) B=\(beforeB), marker 1"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "201-playlist-move")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("201-playlist-move") { cont.resume() }
        }
        // 拍2: fire 消费走 PlaylistPicker confirm(transfer)——add 目标歌单 +
        // remove 源歌单 (移动不复制), sheet dismiss 后 A 详情就地少 2 行
        // 即回执 (不再弹 toast, 有镜像写操作两级原则)。
        player.harnessPlaylistMoveFire = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let afterA = player.playlistTracks(name: sourceName).count
        let afterB = player.playlistTracks(name: targetName).count
        let movedOK = afterA == 1 && afterB == 3
        player.note("move probe performed A=\(afterA) B=\(afterB) expected=1/3 moved=\(movedOK)")
        print("HARNESS playlistMoveProbe: performed A=\(afterA) B=\(afterB) ok=\(movedOK), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "201-playlist-move-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("201-playlist-move-settled") { cont.resume() }
        }
        // 还原净零: 收详情 sheet + 三旗清零 + 删两歌单, 队列交回 200 留
        // 下的快照 (98 同款 restore 契约)。
        player.isPlaylistDetailHarnessPresented = false
        player.harnessPlaylistMoveDrill = false
        player.harnessPlaylistMoveTarget = ""
        player.harnessPlaylistMoveFire = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(sourceName)
        LocalPlaylistStore.delete(targetName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS playlistMoveProbe: restored rows=\(player.queue.count) expected=\(preRows.count) A gone=\(player.playlists.contains(where: { $0.name == sourceName }) == false) B gone=\(player.playlists.contains(where: { $0.name == targetName }) == false)"); fflush(stdout)
        player.note("move probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "201-playlist-move-restored")
        // 链尾移交 202: finishSmoke 由 runPlaylistAddProbe 落笔 (单点兜
        // 底铁律, 摘调用不是写注释)。
    }

    /// 202-playlist-add (feat 202) 尾窗: 201 承接链尾。同构 move probe,
    /// 但 seed B 为空歌单且 fire 走 confirm(transfer) 只加不删——终态 A=3/
    /// B=2 对照 move 的 A=1/B=3, 复制语义由计数判据独证。park 路径照
    /// 201 契约自终结 (restored marker 照写, done.txt 仍由本函数收尾)。
    func runPlaylistAddProbe() async {
        print("HARNESS playlistAddProbe: waiting for 201 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("201-playlist-move-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 详情呈现与三旗先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isPlaylistDetailHarnessPresented = false
        player.harnessPlaylistCopyDrill = false
        player.harnessPlaylistCopyTarget = ""
        player.harnessPlaylistCopyFire = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let sourceName = "probe add A"
        let targetName = "probe add B"
        LocalPlaylistStore.delete(sourceName)
        LocalPlaylistStore.delete(targetName)
        player.harnessRefreshPlaylists()
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map(\.bvid)
        guard seedBvids.count >= 3 else {
            // 前 2 行复制进空 B 需 3 曲; 短种按 201 契约 park 链。
            player.note("add probe seed short=\(seedBvids.count)")
            print("HARNESS playlistAddProbe: seed short=\(seedBvids.count), parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "202-playlist-add-restored")
            TestHarness.finishSmoke()
            return
        }
        // A=[b0,b1,b2] B=[]: 前 2 行 (b0,b1) 复制进 B, 终态 A=3 B=2——
        // 与只加不删的 confirm(transfer) 契约逐曲对齐。
        LocalPlaylistStore.create(sourceName)
        LocalPlaylistStore.append(bvids: seedBvids, name: sourceName)
        LocalPlaylistStore.create(targetName)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // target 先种 (sheet onAppear 读到即预选 B 并消费), drill 后种
        // (详情 onAppear 消费进多选, 900ms 后升 sheet)。
        player.harnessPlaylistCopyTarget = targetName
        player.harnessPlaylistCopyDrill = true
        player.harnessPlaylistDetailName = sourceName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        let beforeA = player.playlistTracks(name: sourceName).count
        let beforeB = player.playlistTracks(name: targetName).count
        player.note("add probe seeded A=\(beforeA) B=\(beforeB) expected=3/0 sheet up")
        print("HARNESS playlistAddProbe: seeded A=\(beforeA) B=\(beforeB), marker 1"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "202-playlist-add")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("202-playlist-add") { cont.resume() }
        }
        // 拍2: fire 消费走 PlaylistPicker confirm(transfer)——只加目标歌单不删
        // 源, sheet dismiss 后 A 详情保持 3 行且 B=2 即回执 (appendToast
        // 有镜像写操作两级原则, 以状态计数为反馈不依赖 toast)。
        player.harnessPlaylistCopyFire = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let afterA = player.playlistTracks(name: sourceName).count
        let afterB = player.playlistTracks(name: targetName).count
        let addedOK = afterA == 3 && afterB == 2
        player.note("add probe performed A=\(afterA) B=\(afterB) expected=3/2 added=\(addedOK)")
        print("HARNESS playlistAddProbe: performed A=\(afterA) B=\(afterB) ok=\(addedOK), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "202-playlist-add-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("202-playlist-add-settled") { cont.resume() }
        }
        // 还原净零: 收详情 sheet + 三旗清零 + 删两歌单, 队列交回快照
        // (98 同款 restore 契约)。
        player.isPlaylistDetailHarnessPresented = false
        player.harnessPlaylistCopyDrill = false
        player.harnessPlaylistCopyTarget = ""
        player.harnessPlaylistCopyFire = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(sourceName)
        LocalPlaylistStore.delete(targetName)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS playlistAddProbe: restored rows=\(player.queue.count) expected=\(preRows.count) A gone=\(player.playlists.contains(where: { $0.name == sourceName }) == false) B gone=\(player.playlists.contains(where: { $0.name == targetName }) == false)"); fflush(stdout)
        player.note("add probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "202-playlist-add-restored")
        // 链尾 finishSmoke 已移交 203-history-batch-delete (摘调用不是
        // 写注释铁律)。
    }

    /// 203-history-batch-delete (feat 203) 尾窗: 202 承接链尾。历史页
    /// 多选删除净零双拍——种子 3 条合成键历史 (bucket 家族同构免挂流,
    /// CI 队列 5 行共用 bvid 的派生种子恒 1 行, 故不走队列派生), drill
    /// 旗驱动 history onAppear 进多选并预选最近 2 行, fire 旗消费与底栏
    /// 删除按钮同一 removePlayHistoryBatch (3→1 回执); 还原双向走 model
    /// harness 方法 + titles 表自还 (harnessRestore 只盖 storage/pics
    /// 两键, 110 的 oldBucket 同款教训; parts 键 private 不可触, 本窗
    /// 种子无 parts 行故 remove 对空表无写)。合成种子恒 3 行, 无 park
    /// 分支无网络腿; 本窗收笔链尾 finishSmoke (203 承接 202)。
    func runHistoryBatchDeleteProbe() async {
        print("HARNESS historyBatchProbe: waiting for 202 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("202-playlist-add-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 两层呈现与双旗先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        player.harnessHistoryBatchDrill = false
        player.harnessHistoryBatchFire = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldTitles = defaults.object(forKey: LocalPlayHistory.titlesKey)
        let oldRecent = player.recentBvids
        let oldTable = player.lastPlayedTable
        // 合成键种子 [今天, -1h, -2天] 三行, 各落快照标题/封面。
        let seedBvids = ["BV1FT30HBatch0", "BV1FT30HBatch1", "BV1FT30HBatch2"]
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -2 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
            LocalPlayHistory.saveTitle("batch\(index)", for: bvid)
            LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: bvid)
        }
        player.harnessSeedHistoryPage(entries: entries)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let before = player.recentBvids.count
        player.note("batch probe seeded before=\(before) expected=3")
        print("HARNESS historyBatchProbe: seeded \(before) entries, marker 1"); fflush(stdout)
        // drill 先种 (history onAppear 消费进多选: 预选最近 2 行)。
        player.harnessHistoryBatchDrill = true
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "203-history-batch-delete")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("203-history-batch-delete") { cont.resume() }
        }
        // 拍2: fire 消费走与底栏删除按钮同一 removePlayHistoryBatch——
        // 3→1, 被选两行移除, 未选行 clock 不动 (写操作有本地镜像, 以状
        // 态计数为反馈不依赖 toast)。
        player.harnessHistoryBatchFire = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let after = player.recentBvids.count
        let removedOK = after == 1 && !player.recentBvids.contains(seedBvids[0]) && !player.recentBvids.contains(seedBvids[1]) && player.recentBvids.contains(seedBvids[2])
        player.note("batch probe removed before=\(before) after=\(after) expected=1 removed=\(removedOK)")
        print("HARNESS historyBatchProbe: removed before=\(before) after=\(after) ok=\(removedOK), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "203-history-batch-delete-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("203-history-batch-delete-settled") { cont.resume() }
        }
        // 还原净零: 关两层 → 双旗清零 → titles 表自还 → history/
        // pics/recent 走 model harness restore (110 同契约)。
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        player.harnessHistoryBatchDrill = false
        player.harnessHistoryBatchFire = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        if let oldTitles { defaults.set(oldTitles, forKey: LocalPlayHistory.titlesKey) }
        else { defaults.removeObject(forKey: LocalPlayHistory.titlesKey) }
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        let tableAfter = player.lastPlayedTable
        try? await Task.sleep(nanoseconds: 300_000_000)
        print("HARNESS historyBatchProbe: restored history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) recent=\(player.recentBvids.count) expected=\(oldRecent.count) table=\(tableAfter.count) expected=\(oldTable.count)"); fflush(stdout)
        player.note("batch probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "203-history-batch-delete-restored")
        // 链尾 finishSmoke 已移交 204-queue-batch-undo (摘调用不是写注释
        // 铁律, fa90ceb 教训: 注释写了移交但代码没摘=抢跑杀链)。
    }

    /// 204-queue-batch-undo (feat 204) 尾窗: 203 承接链尾。队列批量移出撤
    /// 销净零双拍——60 的批量漏斗契约接上 32 的 undoable 单出撤销: 快照预
    /// 态 (harnessSnapshotQueue) 后 harnessSeedIpadPane 种 5 行免挂流队列
    /// (playing=0), 开队列 sheet, removeQueueIndices{3,4} 整段移出 (远离
    /// 游标不触剔除保护, count 5→3, 撤销 pill 就地武装), 拍1 冻结 pill;
    /// ack 后 undoQueueChange 整段插回 (count 回 5, 游标不动), 拍2 冻结
    /// 复原面; 还原走 harnessRestoreQueue 净零 (52 契约, 不赌 undo 结果)。
    /// 本体无网络腿 (31/32 免挂流契约)。
    func runQueueBatchUndoProbe() async {
        // Serializes with 203's probe (two-gate handoff): the +3s dispatch
        // fires while 203 still holds its ack, so this probe gates on 203's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS queueBatchUndoProbe probe: waiting for 203 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("203-history-batch-delete-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 队列 sheet 先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preState = player.harnessSnapshotQueue()
        print("HARNESS queueBatchUndoProbe probe: snapshot rows=\(player.queue.count) index=\(player.queueIndex), seeding 5-row pane queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 批量移出 {3,4}: 远离 playing=0 不触剔除保护; 撤销 pill 就地武装。
        player.removeQueueIndices(indices: [3, 4])
        try? await Task.sleep(nanoseconds: 600_000_000)
        print("HARNESS queueBatchUndoProbe probe: removed {3,4} count=\(player.queue.count) expected=3 index=\(player.queueIndex) expected=0 armed=\(player.queueUndoOffer != nil), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "204-queue-batch-undo")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("204-queue-batch-undo") { cont.resume() }
        }
        // 拍2: 撤销走与 pill 同一 undoQueueChange——{3,4} 整段插回原位。
        let undone = player.undoQueueChange()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS queueBatchUndoProbe probe: undo=\(undone) count=\(player.queue.count) expected=5 index=\(player.queueIndex) expected=0 armed=\(player.queueUndoOffer != nil), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "204-queue-batch-undo-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("204-queue-batch-undo-settled") { cont.resume() }
        }
        // 还原净零: 关 sheet → harnessRestoreQueue 写回预态 (52 契约)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queueBatchUndoProbe probe: restored rows=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1) index=\(player.queueIndex) expected=\(preState.index)"); fflush(stdout)
        player.note("queue batch undo probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "204-queue-batch-undo-restored")
        // 链尾 finishSmoke 已移交 205-history-batch-like (摘调用不是写
        // 注释铁律, fa90ceb 教训: 注释写了移交但代码没摘=抢跑杀链)。
    }

    /// 205-history-batch-like (feat 205) 尾窗: 204 承接链尾。历史批量点赞
    /// 净零双拍——快照 likes/titles/history 三表, 种 3 行合成历史 (预赞
    /// row0), drill 钻取进多选 (history onAppear 消费预选最近 2 行 =
    /// row0+row1), 拍1 多选面自驱 marker; ack 后 fire 消费走与底栏点赞
    /// 按钮同一 likeHistoryBvids——only-add 计划剔除已赞 row0, 只加
    /// row1 (before+1), 未选 row2 不沾; 拍2 settled marker; 还原净零
    /// (两层呈现+三旗清零+三表回写+模型重读)。
    func runHistoryBatchLikeProbe() async {
        print("HARNESS historyBatchLikeProbe probe: waiting for 204 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("204-queue-batch-undo-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 两层呈现与三旗先归零再开拍。
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        player.harnessHistoryBatchDrill = false
        player.harnessHistoryBatchFire = false
        player.harnessHistoryLikeFire = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let defaults = UserDefaults.standard
        let oldLiked = defaults.object(forKey: LocalLikeStore.storageKey)
        let oldLikeTitles = defaults.object(forKey: LocalLikeStore.titlesKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldHistoryTitles = defaults.object(forKey: LocalPlayHistory.titlesKey)
        let oldRecent = player.recentBvids
        let oldTable = player.lastPlayedTable
        // 合成键种子 [今天, -1h, -2天] 三行 (203 同形状); 预赞 row0 让
        // 批量走 only-add 计划 (已赞侧被剔出)。
        let seedBvids = ["BV1FT30HLikes0", "BV1FT30HLikes1", "BV1FT30HLikes2"]
        let now = Date()
        let offsets: [TimeInterval] = [0, -3600, -2 * 86400]
        var entries: [String: Double] = [:]
        for (index, bvid) in seedBvids.enumerated() {
            entries[bvid] = now.addingTimeInterval(offsets[index]).timeIntervalSince1970
            LocalPlayHistory.saveTitle("likes\(index)", for: bvid)
        }
        player.harnessSeedHistoryPage(entries: entries)
        player.toggleLike(bvid: seedBvids[0])
        try? await Task.sleep(nanoseconds: 500_000_000)
        let before = player.likedBvids.count
        player.note("like probe seeded before=\(before)")
        print("HARNESS historyBatchLikeProbe: seeded 3 entries preliked=\(seedBvids[0]) before=\(before), marker 1"); fflush(stdout)
        // drill 先种 (history onAppear 消费进多选: 预选最近 2 行)。
        player.harnessHistoryBatchDrill = true
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "205-history-batch-like")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("205-history-batch-like") { cont.resume() }
        }
        // 拍2: fire 消费与底栏点赞按钮同一 likeHistoryBvids——only-add
        // 计划剔除已赞 row0, 只加 row1; 未选 row2 不沾。
        player.harnessHistoryLikeFire = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let after = player.likedBvids.count
        let addedOnly = player.likedBvids.contains(seedBvids[1])
            && LocalLikeStore.isLiked(seedBvids[0])
            && !player.likedBvids.contains(seedBvids[2])
            && after == before + 1
        player.note("like probe added before=\(before) after=\(after) expected=\(before + 1) added=\(addedOnly)")
        print("HARNESS historyBatchLikeProbe: added before=\(before) after=\(after) ok=\(addedOnly), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "205-history-batch-like-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("205-history-batch-like-settled") { cont.resume() }
        }
        // 还原净零: 关两层 → 三旗清零 → likes/titles/history 三表回写 →
        // 模型重读。
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        player.harnessHistoryBatchDrill = false
        player.harnessHistoryBatchFire = false
        player.harnessHistoryLikeFire = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        if let oldLiked { defaults.set(oldLiked, forKey: LocalLikeStore.storageKey) } else { defaults.removeObject(forKey: LocalLikeStore.storageKey) }
        if let oldLikeTitles { defaults.set(oldLikeTitles, forKey: LocalLikeStore.titlesKey) } else { defaults.removeObject(forKey: LocalLikeStore.titlesKey) }
        if let oldHistoryTitles { defaults.set(oldHistoryTitles, forKey: LocalPlayHistory.titlesKey) } else { defaults.removeObject(forKey: LocalPlayHistory.titlesKey) }
        player.harnessReloadLikes()
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        try? await Task.sleep(nanoseconds: 300_000_000)
        print("HARNESS historyBatchLikeProbe: restored liked exists=\(defaults.object(forKey: LocalLikeStore.storageKey) != nil) history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil) recent=\(player.recentBvids.count) expected=\(oldRecent.count) liked=\(player.likedBvids.count)"); fflush(stdout)
        player.note("like probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "205-history-batch-like-restored")
        // 链尾 finishSmoke 已移交 206-queue-play-next (摘调用不是写
        // 注释铁律, fa90ceb 教训: 注释写了移交但代码没摘=抢跑杀链)。
    }

    /// 206-queue-play-next (feat 206) 尾窗: 205 承接链尾。队列批量下一首
    /// 净零双拍——204 的批量同构走播放序空间: 快照 (harnessSnapshotQueue)
    /// 后 harnessSeedIpadPane 种 5 行免挂流队列 (playing=0), 开队列 sheet,
    /// playNextQueueIndices{3,4} 相对序整段跳到 playing 之后 (count 仍 5,
    /// 行不删, 撤销 pill 就地武装), 拍1 冻结换序面; ack 后 undoQueueChange
    /// 整段复原 (count 回 5, 原序回位), 拍2 冻结复原面; 还原走
    /// harnessRestoreQueue 净零 (52 契约, 不赌 undo 结果)。本体无网络腿
    /// (31/32 免挂流契约)。
    func runQueuePlayNextProbe() async {
        // Serializes with 205's probe (two-gate handoff): the +3s dispatch
        // fires while 205 still holds its ack, so this probe gates on 205's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS queuePlayNextProbe probe: waiting for 205 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("205-history-batch-like-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 队列 sheet 先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preState = player.harnessSnapshotQueue()
        print("HARNESS queuePlayNextProbe probe: snapshot rows=\(player.queue.count) index=\(player.queueIndex), seeding 5-row pane queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 批量下一首 {3,4}: playing=0 之后整段换序, 行数不变。
        player.moveQueueRows([player.queueRowIDs[3], player.queueRowIDs[4]], to: .next)
        try? await Task.sleep(nanoseconds: 600_000_000)
        print("HARNESS queuePlayNextProbe probe: playNext {3,4} count=\(player.queue.count) expected=5 index=\(player.queueIndex) expected=0 armed=\(player.queueUndoOffer != nil), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "206-queue-play-next")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("206-queue-play-next") { cont.resume() }
        }
        // 拍2: 撤销走与 pill 同一 undoQueueChange——换序整段复原。
        let undone = player.undoQueueChange()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS queuePlayNextProbe probe: undo=\(undone) count=\(player.queue.count) expected=5 index=\(player.queueIndex) expected=0 armed=\(player.queueUndoOffer != nil), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "206-queue-play-next-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("206-queue-play-next-settled") { cont.resume() }
        }
        // 还原净零: 关 sheet → harnessRestoreQueue 写回预态 (52 契约)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queuePlayNextProbe probe: restored rows=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1) index=\(player.queueIndex) expected=\(preState.index)"); fflush(stdout)
        player.note("queue play next probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "206-queue-play-next-restored")
        // 链尾 finishSmoke 已移交 207-library-play-next (摘调用不是写
        // 注释, fa90ceb 教训)。
    }

    /// 207-library-play-next (feat 207) 尾窗: 206 承接链尾。曲库多选批量
    /// 下一首净零双拍——61 multiselectDownloadProbe 同构: harnessSeedQueue
    /// 种 5 行免挂流队列 (playing=2), harnessLibrarySelectDrill 侧门让曲库
    /// sheet 直入多选并勾前两行 (title 序), probe 按视图同源投影重算批量
    /// (visibleLibraryIndices 默认 query/过滤/.title), appendToQueue(_,
    /// next: true) 落到 playing 行之后 (count 5→7, playing 游标不动),
    /// 拍1 冻结勾选面; ack 后按 204 契约 removeQueueIndices{3,4} 摘掉
    /// 刚 append 的两行 (append 无撤销 pill, 批量移出纯函数同一域), 还原
    /// 走 harnessRestoreQueue 净零。本体无网络腿 (31/32 免挂流契约)。
    func runLibraryPlayNextProbe() async {
        // Serializes with 206's probe (two-gate handoff): the +3s dispatch
        // fires while 206 still holds its ack, so this probe gates on 206's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS libraryPlayNextProbe probe: waiting for 206 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("206-queue-play-next-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS libraryPlayNextProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), arming drill"); fflush(stdout)
        player.harnessLibrarySelectDrill = true
        player.harnessSeedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        // The drill checks the view's own projection prefix(2); recompute
        // the same batch from the model side so the probe's append matches
        // what the menu button would send (61 同源重算契约).
        let visible = player.visibleLibraryIndices(query: "", likedOnly: false,
                                                   sort: .title)
        let batch = visible.prefix(2).map { player.libraryTracks[$0] }
        print("HARNESS libraryPlayNextProbe probe: library presented drill=\(player.harnessLibrarySelectDrill), batch=\(batch.count), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "207-library-play-next")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("207-library-play-next") { cont.resume() }
        }
        // 批量下一首: playing=2 之后整段插入, 行数 5→7, 游标不动。
        player.appendToQueue(batch, next: true)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS libraryPlayNextProbe probe: appended count=\(player.queue.count) expected=7 index=\(player.queueIndex) expected=2, writing note"); fflush(stdout)
        player.note("library play next probe appended count \(player.queue.count)")
        // 还原净零: 摘掉刚 append 的两行 (playing=2 之后即 3,4), 关 sheet,
        // 写回预态, 旗归零。
        player.removeQueueIndices(indices: [3, 4])
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLibrarySelectDrill = false
        let finalCount = player.queue.count
        print("HARNESS libraryPlayNextProbe probe: removed=2 expected=2, restored rows=\(finalCount) expected=\(preRows.count), drill=\(player.harnessLibrarySelectDrill)"); fflush(stdout)
        player.note("library play next probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "207-library-play-next-restored")
        // 链尾 finishSmoke 已移交 208-staff-credits (摘调用不是写注释)。
    }

    // 208-staff-credits (feat 208 联合投稿贡献者): 207 移交链尾后的双拍
    // 净零探测——200-detail-owner-link 同构。等 207 restored marker (双门
    // 契约, 208 是新链尾), 直注 staff-bearing view 详情 (行1 credits
    // mid=7 title=UP主; 行2 mid 字符串 "99" 无 title——同一 fixture 同时
    // 证 flexibleUInt64 字符串双兼容与角色缺省回退「联合投稿」), 详情卡
    // 贡献者区块 onAppear 武装首行触发器, probe 触发真 Button action:
    // presentedSheet = .spaceVideos(credits, 7)。拍1 走 model 侧
    // creditsRows 重算 (61 同源重算契约), 拍2 走空间页 sheet 推入证据。
    // 还原=收 sheet+触发器出站同口清零+重注 200 的 145 族 bare 详情。
    // 无网络腿。
    func runStaffCreditsProbe() async {
        print("HARNESS staffCreditsProbe: waiting for 207 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("207-library-play-next-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 注入 staff-bearing 详情: 行2 mid 走字符串形状 (int8 序列化同款),
        // 行2 无 title 键走角色回退; 行1 UP主 title 直通。
        let fixture = """
        {"code":0,"data":{"owner":{"name":"credits","mid":7},"cid":9,"pages":[{"cid":9,"page":1,"part":"main","duration":213}],"tags":[],"desc":"","staff":[{"mid":7,"name":"credits","title":"UP主"},{"mid":"99","name":"Alto"}]}}
        """
        player.harnessSetArchiveDetailJSON(fixture)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let rows = player.playingArchive?.detail.map { BiliVideoDetail.creditsRows(detail: $0) } ?? []
        player.note("staff credits planted rows=" + String(rows.count) + " names=" + rows.map(\.name).joined(separator: ",") + " expected=2 credits,Alto")
        player.note("staff credits roles=" + rows.map(\.role).joined(separator: ",") + " expected=UP主,联合投稿")
        // 拍1: 触发器武装即拍 (区块在常驻视频详情卡上, 播放页是基础表面)。
        let armed = TestHarness.staffCreditsTrigger != nil
        player.note("staff credits trigger armed=" + String(armed) + " expected=true")
        TestHarness.writeMarker(mode: "smoke", name: "208-staff-credits")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("208-staff-credits") { cont.resume() }
        }
        // 拍2: 触发首行真 action, presentedSheet 换成空间页 sheet=推入证据
        // (note 链是跨机判据), mid=7 直入无解析腿。
        TestHarness.staffCreditsTrigger?()
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let pushed = player.presentedSheet?.id ?? "nil"
        player.note("staff credits pushed id=" + pushed + " expected=spaceVideos-credits-7")
        TestHarness.writeMarker(mode: "smoke", name: "208-staff-credits-settled")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("208-staff-credits-settled") { cont.resume() }
        }
        // 还原净零: 收 sheet + 触发器出站同口清零 + 重注 200 的 145 族 bare
        // 详情 (staff 键消失, 贡献者区块回落 owner 单行面即基线)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        let bare = """
        {"code":0,"data":{"owner":{"name":"stamps","mid":7},"cid":9,"pages":[{"cid":9,"page":1,"part":"main","duration":213}],"tags":[],"desc":""}}
        """
        player.harnessSetArchiveDetailJSON(bare)
        try? await Task.sleep(nanoseconds: 500_000_000)
        TestHarness.staffCreditsTrigger = nil
        player.note("staff credits probe done restored sheet=nil trigger=nil")
        TestHarness.writeMarker(mode: "smoke", name: "208-staff-credits-restored")
        // 链尾 finishSmoke 已移交 209-subtitle-lang (摘调用不是写注释)。
    }

    // 209-subtitle-lang (feat 209 CC 字幕多语言选择): 208 移交链尾后的
    // 双拍净零探测——171-audio-cellular 同构的 note 链证据窗。等 208
    // restored marker (双门契约, 209 是新链尾), 先快照队列/播表/在播曲,
    // 换种 bvid=0 cid=0 的合成单行队列 (免挂流契约: setSubtitleLanguage
    // 在 cid 门早退, 不起网络腿也不动挂载面); 先复位偏好再开拍 (跨
    // launch 残留铁律, 复位撞脏残留同样走早退路径)。种两行语言菜单
    // (ASCII lanDoc 防 chip 压缩丢字形), 开偏好 sheet 拍1 (菜单纯零面:
    // live/stored 空 + 行数 2); 拍2 走 UI 同款 setSubtitleLanguage 门,
    // 双读回执 live=stored=zh-Hans 且 loadState 原样 (cid 门早退钉)。
    // 还原=行清空+偏好复位+队列快照回写+收 sheet。无网络腿。
    func runSubtitleLangProbe() async {
        print("HARNESS subtitleLangProbe: waiting for 208 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("208-staff-credits-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 快照→换轨: harnessSnapshotQueue 付 opaque 快照, harnessRestoreQueue
        // 同门种合成单行 (bvid=0/cid=0), 曲名 ASCII。
        let (preRows, preIndex, preTrack) = player.harnessSnapshotQueue()
        let base = DemoTrack.bilibiliSample
        let synthetic = DemoTrack(
            title: "sub",
            artist: base.artist,
            artworkURL: base.artworkURL,
            lyrics: base.lyrics,
            bilibiliURL: base.bilibiliURL,
            bvid: "0",
            cid: 0,
            duration: base.duration,
            version: base.version,
            lyricsTranslation: base.lyricsTranslation
        )
        player.harnessRestoreQueue(storedRows: [synthetic], storedIndex: 0, storedTrack: synthetic)
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 脏残留复位: 先回空偏好 (合成轨上即使撞残留也走 cid 门早退)。
        await player.setSubtitleLanguage("")
        try? await Task.sleep(nanoseconds: 300_000_000)
        // 拍1: 种两行语言菜单 → 偏好 sheet 打开 (菜单纯零面)。
        player.subtitles.harnessSeedSubtitleLans([
            BiliDirectClient.BiliSubtitleLanguage(lan: "zh-Hans", lanDoc: "Simplified Chinese"),
            BiliDirectClient.BiliSubtitleLanguage(lan: "en", lanDoc: "English"),
        ])
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.presentedSheet = .preferences
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        let live = player.subtitles.preferredLanguage
        let stored = LocalSubtitleLanguageStore.lan() ?? "nil"
        player.note("subtitle lang baseline live=" + live + " stored=" + stored + " rows=" + String(player.subtitles.languages.count) + " expected live= stored=nil rows=2")
        TestHarness.writeMarker(mode: "smoke", name: "209-subtitle-lang")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("209-subtitle-lang") { cont.resume() }
        }
        // 拍2: UI 同款切换门 (Picker 绑定同一入口), 双读回执 + 状态钉。
        let stateBefore = player.subtitles.state
        await player.setSubtitleLanguage("zh-Hans")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let switched = player.subtitles.preferredLanguage
        let storedSwitched = LocalSubtitleLanguageStore.lan() ?? "nil"
        let stateAfter = player.subtitles.state
        player.note("subtitle lang switch live=" + switched + " stored=" + storedSwitched + " state " + String(describing: stateBefore) + "->" + String(describing: stateAfter) + " expected live=zh-Hans stored=zh-Hans state unchanged")
        TestHarness.writeMarker(mode: "smoke", name: "209-subtitle-lang-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("209-subtitle-lang-2") { cont.resume() }
        }
        // 还原净零: 行清空 (count>1 门收回 picker 行) → 偏好复位 (仍在
        // 合成轨上, 早退路径) → 队列快照回写 (播表+在播曲原样) → 收 sheet。
        player.subtitles.harnessSeedSubtitleLans([])
        try? await Task.sleep(nanoseconds: 300_000_000)
        await player.setSubtitleLanguage("")
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        let finalLive = player.subtitles.preferredLanguage
        let finalStored = LocalSubtitleLanguageStore.lan() ?? "nil"
        player.note("subtitle lang probe done restored live=" + finalLive + " stored=" + finalStored + " expected live= stored=nil")
        TestHarness.writeMarker(mode: "smoke", name: "209-subtitle-lang-restored")
        // 链尾 finishSmoke 已移交 210-subtitle-dual (摘调用不是写注释)。
    }

    // 210-subtitle-dual (feat 210 CC 字幕双语对照): 209 移交链尾后的双拍
    // 净零探测——209 同构的 note 链证据窗 (免挂流契约)。等 209 restored
    // marker (双门分离铁律, 不吃 209 的 ack); 快照队列→换种 bvid=0/cid=0
    // 且 lyrics:[] 的合成轨 (双语门第一腿要求 worker 歌词为空, 209 的
    // 合成轨带 base.lyrics 会被门拒)。种主轨字幕行+两行语言清单 (门三腿
    // 齐), 拍1 模态级钉门 live (dual=true 即三腿合取证据); 拍2 直注已
    // 吸附对照行 (LyricLine time=主轨 time, 秒键自洽), 开歌词 sheet 拍
    // 对照面 + 钉查表命中 (subtitleTranslationBySeconds 主轨秒键直读) 与
    // 开关存储腿 (preference 与 UI toggle 同颗存储)。还原=对照行/主轨行/
    // 语言行清空 + 收 sheet + 队列快照回写。无网络腿。
    func runSubtitleDualProbe() async {
        print("HARNESS subtitleDualProbe: waiting for 209 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("209-subtitle-lang-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 快照→换轨: harnessSnapshotQueue 付 opaque 快照, harnessRestoreQueue
        // 同门种合成单行 (bvid=0/cid=0/lyrics 空), 曲名 ASCII。
        let (preRows, preIndex, preTrack) = player.harnessSnapshotQueue()
        let base = DemoTrack.bilibiliSample
        let synthetic = DemoTrack(
            title: "dual",
            artist: base.artist,
            artworkURL: base.artworkURL,
            lyrics: [LyricLine](),
            bilibiliURL: base.bilibiliURL,
            bvid: "0",
            cid: 0,
            duration: base.duration,
            version: base.version,
            lyricsTranslation: base.lyricsTranslation
        )
        player.harnessRestoreQueue(storedRows: [synthetic], storedIndex: 0, storedTrack: synthetic)
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 种主轨字幕行+两行语言清单 → 双语门三腿齐 (模态级钉门)。
        player.subtitles.harnessSeedSubtitleLyrics([
            LyricLine(time: "00:10.00", text: "p one"),
            LyricLine(time: "00:20.00", text: "p two"),
            LyricLine(time: "00:30.00", text: "p three"),
        ])
        player.subtitles.harnessSeedSubtitleLans([
            BiliDirectClient.BiliSubtitleLanguage(lan: "zh-Hans", lanDoc: "Simplified Chinese"),
            BiliDirectClient.BiliSubtitleLanguage(lan: "en", lanDoc: "English"),
        ])
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("subtitle dual baseline dual=" + String(player.subtitleDualAvailable) + " lans=" + String(player.subtitles.languages.count) + " expected dual=true lans=2")
        TestHarness.writeMarker(mode: "smoke", name: "210-subtitle-dual")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("210-subtitle-dual") { cont.resume() }
        }
        // 拍2: 直注已吸附对照行 (time=主轨 time) → 开歌词 sheet 拍对照面
        // (开关默认开, sheet @State 初始化即真) + 钉查表命中与开关存储腿
        // (翻转在 sheet 开着时做, 视图 @State 不随模型翻转, 截图面不受扰)。
        player.subtitles.harnessSeedSubtitleTranslationLines([
            LyricLine(time: "00:10.00", text: "t one"),
            LyricLine(time: "00:20.00", text: "t two"),
            LyricLine(time: "00:30.00", text: "t three"),
        ])
        LyricsTranslationPreference.set(true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.presentedSheet = .lyrics
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        let table = player.subtitles.translations
        let hit1 = table[10.0] ?? "nil"
        let hit2 = table[20.0] ?? "nil"
        let toggleBefore = LyricsTranslationPreference.isOn()
        LyricsTranslationPreference.set(false)
        let toggleOff = LyricsTranslationPreference.isOn()
        LyricsTranslationPreference.set(true)
        let toggleBack = LyricsTranslationPreference.isOn()
        player.note("subtitle dual table 10=" + hit1 + " 20=" + hit2 + " toggle " + String(toggleBefore) + "->" + String(toggleOff) + "->" + String(toggleBack) + " expected table 10=t one 20=t two toggle true->false->true")
        TestHarness.writeMarker(mode: "smoke", name: "210-subtitle-dual-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("210-subtitle-dual-2") { cont.resume() }
        }
        // 还原净零: 收 sheet → 三种子清空 (count>1 门与双语门同步收回) →
        // 队列快照回写 (播表+在播曲原样)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.subtitles.harnessSeedSubtitleTranslationLines([])
        player.subtitles.harnessSeedSubtitleLyrics([])
        player.subtitles.harnessSeedSubtitleLans([])
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("subtitle dual probe done restored dual=" + String(player.subtitleDualAvailable) + " expected dual=false")
        TestHarness.writeMarker(mode: "smoke", name: "210-subtitle-dual-restored")
        // 链尾 finishSmoke 移交 211 (单点兜底铁律: 只留链尾一处)。
    }

    // 211-library-index: 曲库字母索引条的净零探测——harnessSeedLibraryLetters
    // 种 A…H 八桶各四行的 ASCII 曲库 (fixture 快照护栏, 队列不动), 曲库
    // sheet 呈现后索引条渲染 A–H (首现序=字母序), 探针不能摸到 rail 本
    // 体, 跳转走 harnessLibraryIndexFire 同门 (201 move-fire 同构): 视图
    // onChange 消费火种走真跳转路径并回报落地行标题 (字母锚=首行语义)。
    // 本体无网络腿 (cid 0 免挂流), 队列零触碰, 还原走 fixture 快照回写。
    func runLibraryIndexProbe() async {
        print("HARNESS libraryIndexProbe: waiting for 210 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("210-subtitle-dual-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        player.harnessSeedLibraryLetters()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // 拍1: 索引条渲染 A–H + 火种跳 D 落地首行 d0 (火种被视图消费归零)。
        let lettersOut = player.harnessLibraryIndexLettersOut
        player.harnessLibraryIndexFire = "D"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let jumpedD = player.harnessLibraryIndexJumpedTo
        let fireCleared = player.harnessLibraryIndexFire.isEmpty
        player.note("library index letters=" + lettersOut + " jump D landed=" + jumpedD + " fireCleared=" + String(fireCleared) + " expected letters=ABCDEFGH landed=d0 fireCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "211-library-index")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("211-library-index") { cont.resume() }
        }
        // 拍2: 尾桶 H 同门跳转 (锚=末桶首行 h0, 证明映射两端都活)。
        player.harnessLibraryIndexFire = "H"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let jumpedH = player.harnessLibraryIndexJumpedTo
        player.note("library index jump H landed=" + jumpedH + " expected landed=h0")
        TestHarness.writeMarker(mode: "smoke", name: "211-library-index-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("211-library-index-2") { cont.resume() }
        }
        // 还原净零: 收 sheet → fixture 快照回写曲库 + 三字段清空 (火种
        // 消费门在 sheet 开着时已走, 收起后视图不再回写)。队列零触碰。
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let trioCleared = player.harnessLibraryIndexLettersOut.isEmpty
            && player.harnessLibraryIndexFire.isEmpty
            && player.harnessLibraryIndexJumpedTo.isEmpty
        player.note("library index probe done restored trioCleared=" + String(trioCleared) + " expected trioCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "211-library-index-restored")
    }

    // 212-fav-target: fav-target picker probe on a zero-network lane.
    // harnessSeedFavTargetFolders sets two loaded folders (ASCII names)
    // and pins pending bvid; presentation echoes the row list via Out
    // (shot 1). Shot 2 fire "1" rides the sheet onChange real-callback
    // path (favToBilibili is CI-exempt under -autoSmoke), fired receipt
    // "fid|title|bvid" plus fire/pending double-clear. Restore via
    // harnessClearFavTarget. Tail handoff from 211 (single finisher).
    func runFavTargetProbe() async {
        print("HARNESS favTargetProbe: waiting for 211 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("211-library-index-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense: drop any leftover presentation before seeding.
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        player.harnessClearFavTarget()
        player.harnessSeedFavTargetFolders()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        favoriteTarget = FavoriteTarget(id: "BV1xx411c7mD")
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // Shot 1: onAppear echo of row list + pinned pending bvid.
        let rowsOut = player.harnessFavTargetOut
        let pending = favoriteTarget?.id ?? ""
        player.note("fav target rows=" + rowsOut + " pending=" + pending + " expected rows=Fav One(3),Fav Two(7) pending=BV1xx411c7mD")
        TestHarness.writeMarker(mode: "smoke", name: "212-fav-target")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("212-fav-target") { cont.resume() }
        }
        // Shot 2: fire "1" -> folder index 1 (Fav Two) real callback.
        player.harnessFavTargetFire = "1"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let fired = player.harnessFavTargetFired
        let fireCleared = player.harnessFavTargetFire.isEmpty
        let pendingCleared = favoriteTarget == nil
        player.note("fav target fire 1 landed=" + fired + " fireCleared=" + String(fireCleared) + " pendingCleared=" + String(pendingCleared) + " expected landed=222|Fav Two|BV1xx411c7mD fireCleared=true pendingCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "212-fav-target-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("212-fav-target-2") { cont.resume() }
        }
        // Restore to zero: close sheet then harnessClearFavTarget.
        favoriteTarget = nil
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessClearFavTarget()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessFavTargetOut.isEmpty && player.harnessFavTargetFired.isEmpty && favoriteTarget == nil
        player.note("fav target probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "212-fav-target-restored")
        // 链尾 finishSmoke 不在本窗 (历史叙述已随 213 摘除)。
    }

    // 217-reorder: 歌单页拖动重排的净零探测——harnessClearReorder 归零
    // 页序落盘后 store 级种两探针歌单 (ASCII 名防 Edit CJK 截断) +
    // harnessRefreshPlaylists 重载 (65 同门), 开 .playlistsPage 让
    // onAppear 写 Out。页面既有歌单会混进 Out, 判据走相对序 (Alpha 在
    // Bravo 前) 不做全串等值; fire 的 from|to 由 Out 成员位次现算, 免
    // 预设绝对下标。拍2 fire「iA|iB+1」证 fire 消费走 reorderPlaylistPage
    // 真路径 (onMove 同门, 置顶锁顶/区间外惯性由 core 钉测守), Fired 回
    // 显 + Out 相对序翻转。还原删两探针歌单 + 页序归零 + 三键清零。
    func runReorderProbe() async {
        print("HARNESS reorderProbe: waiting for 212 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("212-fav-target-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: 页序落盘先归空再开拍 (持久态种子教训);
        // 探针歌单若携置顶残留会进锁顶区污染相对序, 先摘钉。
        player.harnessClearReorder()
        if PinnedPlaylistStore.isPinned("RzAlpha") { PinnedPlaylistStore.toggle("RzAlpha") }
        if PinnedPlaylistStore.isPinned("RzBravo") { PinnedPlaylistStore.toggle("RzBravo") }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 种两探针歌单后开页面, onAppear 写 Out。
        LocalPlaylistStore.create("RzAlpha")
        LocalPlaylistStore.create("RzBravo")
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.presentedSheet = .playlistsPage
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outA = player.harnessReorderOut
        let rowsA = outA.split(separator: "|").map(String.init)
        let idxA = rowsA.firstIndex(of: "RzAlpha")
        let idxB = rowsA.firstIndex(of: "RzBravo")
        let baseOK = outA.contains("RzAlpha") && outA.contains("RzBravo") && (idxA ?? -1) < (idxB ?? -1)
        player.note("reorder page out=" + outA + " baseOK=" + String(baseOK) + " expected Alpha before Bravo")
        TestHarness.writeMarker(mode: "smoke", name: "217-reorder")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("217-reorder") { cont.resume() }
        }
        // 拍2: fire「iA|iB+1」把 Alpha 拖到 Bravo 尾侧——SwiftUI onMove
        // 目的地是原空间下标; 消费走 reorderPlaylistPage 真路径, Fired
        // 回显后 Out 重写反映翻转后的行面。
        let fire = (idxA != nil && idxB != nil) ? "\(idxA!)|\(idxB! + 1)" : ""
        player.harnessReorderFire = fire
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outB = player.harnessReorderOut
        let firedB = player.harnessReorderFired
        let fireClearedB = player.harnessReorderFire.isEmpty
        let flippedOK = outB.contains("RzAlpha") && outB.contains("RzBravo")
            && (outB.range(of: "RzBravo")?.lowerBound ?? outB.endIndex) < (outB.range(of: "RzAlpha")?.lowerBound ?? outB.endIndex)
        player.note("reorder moved out=" + outB + " fired=" + firedB + " fireCleared=" + String(fireClearedB) + " flippedOK=" + String(flippedOK) + " expected Bravo before Alpha fired=" + fire)
        TestHarness.writeMarker(mode: "smoke", name: "217-reorder-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("217-reorder-2") { cont.resume() }
        }
        // 还原: 关 sheet + 删两探针歌单 + 页序归零 + 三键清零 (链尾
        // contract: 收笔时呈现栈排空)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        LocalPlaylistStore.delete("RzAlpha")
        LocalPlaylistStore.delete("RzBravo")
        player.harnessClearReorder()
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessReorderOut.isEmpty && player.harnessReorderFired.isEmpty && player.harnessReorderFire.isEmpty && !player.playlists.contains { $0.name == "RzAlpha" || $0.name == "RzBravo" }
        player.note("reorder probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "217-reorder-restored")
    }

    // 218-favsyncs: 收藏夹订阅同步管理页的净零尾窗——呈现态先归零 +
    // 订阅 store 落盘先 clear 再种 (跨 launch 残留教训), 拍1 种两绑定
    // (fidA=RzAlpha/fidB=RzBravo) 开页面证 Out 行面 name:synced:exists
    // 三元组全 :1, 拍2 fire fidA 证真路径解绑 (removeFavSubscription 与
    // 歌单菜单取消订阅同门) Fired 回显 + Out 收缩为 RzBravo 行 +
    // fireCleared; 还原关 sheet + store 清空 + 删探针歌单 + 三键清零
    // allCleared。门走 217 restored marker (双门分离铁律, 不吃 217 的
    // ack)。免挂流列表窗。
    func runFavSyncsProbe() async {
        print("HARNESS favSyncsProbe: waiting for 217 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("217-reorder-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: 订阅 store 与三键先归零再开拍 (持久态种子
        // 教训); 探针歌单防重名残留。
        player.harnessClearFavSyncs()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 种两绑定 + 两探针歌单后开页面, onAppear 写 Out。record()
        // 打 now 戳 → 行面 synced 段是「刚刚」; 歌单同名存在 → 存在段 1。
        player.harnessSeedFavSyncs("fidA=RzAlpha,fidB=RzBravo")
        LocalPlaylistStore.create("RzAlpha")
        LocalPlaylistStore.create("RzBravo")
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.presentedSheet = .favSyncs
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outA = player.harnessFavSyncOut
        let baseOK = outA.contains("RzAlpha:刚刚:1") && outA.contains("RzBravo:刚刚:1") && !outA.contains("从未同步")
        player.note("favsyncs page out=" + outA + " baseOK=" + String(baseOK) + " expected two rows name:刚刚:1")
        TestHarness.writeMarker(mode: "smoke", name: "218-favsyncs")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("218-favsyncs") { cont.resume() }
        }
        // 拍2: fire fidA 解绑 RzAlpha——消费走 removeFavSubscription 真路径,
        // Fired 回显后 Out 重写只剩 RzBravo 行 (解绑当面收缩)。
        player.harnessFavSyncFire = "fidA"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outB = player.harnessFavSyncOut
        let firedB = player.harnessFavSyncFired
        let fireClearedB = player.harnessFavSyncFire.isEmpty
        let shrinkOK = outB.contains("RzBravo:刚刚:1") && !outB.contains("RzAlpha")
        player.note("favsyncs unbound out=" + outB + " fired=" + firedB + " fireCleared=" + String(fireClearedB) + " shrinkOK=" + String(shrinkOK) + " expected RzBravo only")
        TestHarness.writeMarker(mode: "smoke", name: "218-favsyncs-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("218-favsyncs-2") { cont.resume() }
        }
        // 还原: 关 sheet + 订阅 store 清空 + 删两探针歌单 + 三键清零 (链尾
        // contract: 收笔时呈现栈排空)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessClearFavSyncs()
        LocalPlaylistStore.delete("RzAlpha")
        LocalPlaylistStore.delete("RzBravo")
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessFavSyncOut.isEmpty && player.harnessFavSyncFired.isEmpty && player.harnessFavSyncFire.isEmpty && LocalFavSubStore.all().isEmpty && !player.playlists.contains { $0.name == "RzAlpha" || $0.name == "RzBravo" }
        player.note("favsyncs probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "218-favsyncs-restored")
        // Single finisher rule: chain tail moved to 219 (gridProbe).
    }

    // 219-grid: 歌单页网格视图切换的净零尾窗——呈现态先归零 + 显示模式
    // 落盘先归列表 (harnessClearGrid 跨 launch 残留教训), 拍1 开页面证
    // 列表态 Out=list (onAppear 首写), 拍2 fire「toggle」证真路径切网格
    // (togglePlaylistViewMode 与工具栏切换钮同门) Out 翻转 grid + Fired
    // 回显 + fireCleared; 还原关 sheet + harnessClearGrid 归列表 + 三键
    // 清零 allCleared。门走 218 restored marker (双门分离铁律, 不吃 218
    // 的 ack)。免挂流呈现态窗。
    func runGridProbe() async {
        print("HARNESS gridProbe: waiting for 218 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("218-favsyncs-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: 显示模式与三键先归零再开拍 (持久态种子教训)。
        player.harnessClearGrid()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 开歌单页, onAppear 首写列表态基线。
        player.presentedSheet = .playlistsPage
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outA = player.harnessGridOut
        let baseOK = outA == "list"
        player.note("grid page out=" + outA + " baseOK=" + String(baseOK) + " expected list")
        TestHarness.writeMarker(mode: "smoke", name: "219-grid")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("219-grid") { cont.resume() }
        }
        // 拍2: fire「toggle」切网格——消费走 togglePlaylistViewMode 真路径,
        // Fired 回显后 Out 无条件重写翻转为 grid (当面切换)。
        player.harnessGridFire = "toggle"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outB = player.harnessGridOut
        let firedB = player.harnessGridFired
        let fireClearedB = player.harnessGridFire.isEmpty
        let flipOK = outB == "grid"
        player.note("grid toggled out=" + outB + " fired=" + firedB + " fireCleared=" + String(fireClearedB) + " flipOK=" + String(flipOK) + " expected grid")
        TestHarness.writeMarker(mode: "smoke", name: "219-grid-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("219-grid-2") { cont.resume() }
        }
        // 还原: 关 sheet + 显示模式归列表 + 三键清零 (链尾 contract: 收笔
        // 时呈现栈排空)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessClearGrid()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessGridOut.isEmpty && player.harnessGridFired.isEmpty && player.harnessGridFire.isEmpty && !player.playlistViewModeIsGrid
        player.note("grid probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "219-grid-restored")
        // restored marker 直接开 221 的链门 (双门分离契约; 220-similar 已随
        // 艺人功能整体砍除, 221 从此承接 219)。
    }

    /// 221-smart 的 probe 本体：等 219 restored marker (双门分离铁律) →
    /// 呈现态归零 → restore (跨 launch 残留防御: 库快照+摘赞+开关回默认开
    /// +三键先清零) → 种探针行 smarter0 (BV1FT30SmD0, ASCII 名防 Edit 截断,
    /// cid 0 零网络门=73 惰性 false 前例, 本行未赞+开关默认开) →
    /// 拍1 fire「like:BV1FT30SmD0」消费走 toggleLike 真路径 (曲库行点赞
    /// 同门, 内部点亮→smartDownloadLiked→Out=计划行数「1」: 唯一候选行未
    /// 缓存且开关开) → 自驱 marker → ack → 拍2 fire「toggle」消费走开关
    /// didSet 同门 (设置页 Toggle 真路径) → Out=「off」+ Fired 回显 +
    /// fireCleared → 还原 restore (快照归还+摘赞+开关回开+三键清零) →
    /// allCleared → restored marker。净零: 计划面在纯函数钉测, 本窗只证
    /// 记录计划数量后退出，避免在巡检时下载。
    /// 链尾 finishSmoke 由 219 移交至此 (220 已砍, 单点铁律)。
    func runSmartDownloadsProbe() async {
        print("HARNESS smartDownloadsProbe: waiting for 219 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("219-grid-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: 库快照还原+摘赞+开关回开+三键清零。
        player.harnessRestoreSmartDownloads()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 种子: 探针行 smarter0 (未赞+开关默认开)。
        player.harnessSeedSmartDownloads()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: fire「like:」——消费走 toggleLike 真路径, smartDownloadLiked
        // 把计划行数回写 Out (探针行未缓存且开关开→唯一入计划)。
        player.harnessSmartFire = "like:BV1FT30SmD0"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outA = player.harnessSmartOut
        let firedA = player.harnessSmartFired
        let fireClearedA = player.harnessSmartFire.isEmpty
        let planOK = outA == "1"
        player.note("smart plan out=" + outA + " fired=" + firedA + " fireCleared=" + String(fireClearedA) + " planOK=" + String(planOK) + " expected out=1")
        TestHarness.writeMarker(mode: "smoke", name: "221-smart")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("221-smart") { cont.resume() }
        }
        // 拍2: fire「toggle」——消费走开关绑定同门翻转, didSet 持久化后
        // Out 回写 off (设置页 Toggle 同门)。
        player.harnessSmartFire = "toggle"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outB = player.harnessSmartOut
        let firedB = player.harnessSmartFired
        let fireClearedB = player.harnessSmartFire.isEmpty
        let toggleOK = outB == "off"
        player.note("smart toggle out=" + outB + " fired=" + firedB + " fireCleared=" + String(fireClearedB) + " toggleOK=" + String(toggleOK) + " expected out=off")
        TestHarness.writeMarker(mode: "smoke", name: "221-smart-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("221-smart-2") { cont.resume() }
        }
        // 还原: restore 库快照/摘赞/开关回开 + 三键清零 (链尾 contract:
        // 收笔时呈现栈排空)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreSmartDownloads()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessSmartOut.isEmpty && player.harnessSmartFired.isEmpty && player.harnessSmartFire.isEmpty && player.isSmartDownloadsOn && !player.likedBvids.contains("BV1FT30SmD0")
        player.note("smart probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "221-smart-restored")
        // Single finisher rule: chain tail moved to 222 (notifyDownloadProbe).
    }

    /// 222-notify 的 probe 本体：等 221 restored marker (双门分离铁律) →
    /// 呈现态归零 → 三键清零 (通知面无持久状态, restore=清键) →
    /// 拍1 fire「2:3」消费走 notifyDownload 真路径 (批下载收尾同门:
    /// downloadNotifyBody 纯函数出文案→Out=「posted:2 首已下载，1 首失败」
    /// →DownloadNotifier post, 授权拒绝即静默零崩溃) → 自驱 marker →
    /// ack → 拍2 fire「1:1:smooth」证单行带题名面 Out=「posted:已下载
    /// 「smooth」」+ Fired 回显 + fireCleared → 还原三键清零 allCleared →
    /// restored marker。净零: 文案面在纯函数钉测, 本窗只证观察面回写与
    /// 真路径消费; UNUserNotificationCenter add 无网络腿。
    /// 链尾 finishSmoke 由 221 移交 222 再移交 223 (单点铁律)。
    func runNotifyDownloadProbe() async {
        print("HARNESS notifyDownloadProbe: waiting for 221 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("221-smart-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: 三键清零。
        player.harnessClearNotify()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: fire「2:3」——消费走 notifyDownload 真路径, Out 回写 posted:body。
        player.harnessNotifyFire = "2:3"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outA = player.harnessNotifyOut
        let firedA = player.harnessNotifyFired
        let fireClearedA = player.harnessNotifyFire.isEmpty
        let partialOK = outA == "posted:2 首已下载，1 首失败"
        player.note("notify partial out=" + outA + " fired=" + firedA + " fireCleared=" + String(fireClearedA) + " partialOK=" + String(partialOK) + " expected out=posted:2 首已下载，1 首失败")
        TestHarness.writeMarker(mode: "smoke", name: "222-notify")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("222-notify") { cont.resume() }
        }
        // 拍2: fire「1:1:smooth」——单行全成带题名面 (纯函数第三分支)。
        player.harnessNotifyFire = "1:1:smooth"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outB = player.harnessNotifyOut
        let firedB = player.harnessNotifyFired
        let fireClearedB = player.harnessNotifyFire.isEmpty
        let singleOK = outB == "posted:已下载「smooth」"
        player.note("notify single out=" + outB + " fired=" + firedB + " fireCleared=" + String(fireClearedB) + " singleOK=" + String(singleOK) + " expected out=posted:已下载「smooth」")
        TestHarness.writeMarker(mode: "smoke", name: "222-notify-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("222-notify-2") { cont.resume() }
        }
        // 还原: 三键清零 (链尾 contract: 收笔时呈现栈排空)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessClearNotify()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessNotifyOut.isEmpty && player.harnessNotifyFired.isEmpty && player.harnessNotifyFire.isEmpty
        player.note("notify probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "222-notify-restored")
    }

    /// 223-libdl 的 probe 本体 (feat 223 曲库「已下载」筛选): 222 移交
    /// 链尾后的免挂流种子窗——种子 libdl0/libdl1 两行 (libdl0 带 1 字节
    /// 缓存文件入 audioCids, libdl1 裸行), fire 消费走 LibraryView
    /// Toggle 真路径 (211 同门: 先 isLibraryPresented 再 fire), Out=
    /// visibleLibraryIndices 计数。拍1 fire「off」证基线全量 T, 拍2
    /// fire「on」证 Out=T-1——恰 libdl1 被筛出等价于 libdl0 命中缓存
    /// (D1 无缓存文件不可能命中; 恰一行出列排除双留/双出/反向三态,
    /// 差分对前面网络窗留下的缓存污染行免疫)。门走 222 restored
    /// marker (双门分离铁律, 不吃 222 的 ack)。还原: 收曲库页+快照
    /// 回写+摘缓存文件+refresh+三键清零 allCleared。链尾 finishSmoke
    /// 由 222 移交至此 (单点铁律)。
    func runLibDlProbe() async {
        print("HARNESS libDlProbe: waiting for 222 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("222-notify-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: 三键清零。
        player.harnessLibDlFire = ""
        player.harnessLibDlOut = ""
        player.harnessLibDlFired = ""
        // 种子: 两探针行 + libdl0 的 1 字节缓存文件 (0 字节过不了
        // directoryEntries 的 size 门, 空文件永远进不了 audioCids)。
        player.harnessSeedLibDl()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // fire 消费门挂 LibraryView: 先开曲库页再 fire (211 同门)。
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // 拍1: fire「off」——基线全量 T (旗关闭=无第二道门, 纯计数面)。
        player.harnessLibDlFire = "off"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outOff = player.harnessLibDlOut
        let firedOff = player.harnessLibDlFired
        let fireClearedOff = player.harnessLibDlFire.isEmpty
        let offOK = (Int(outOff) ?? 0) > 0
        player.note("libdl off out=" + outOff + " fired=" + firedOff + " fireCleared=" + String(fireClearedOff) + " offOK=" + String(offOK) + " expected out>0")
        TestHarness.writeMarker(mode: "smoke", name: "223-libdl")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("223-libdl") { cont.resume() }
        }
        // 拍2: fire「on」——T-1 面: 恰 libdl1 被筛出 (libdl0 命中缓存)。
        player.harnessLibDlFire = "on"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outOn = player.harnessLibDlOut
        let firedOn = player.harnessLibDlFired
        let fireClearedOn = player.harnessLibDlFire.isEmpty
        let diffOK = (Int(outOn) ?? -1) + 1 == (Int(outOff) ?? -2)
        player.note("libdl on out=" + outOn + " fired=" + firedOn + " fireCleared=" + String(fireClearedOn) + " diffOK=" + String(diffOK) + " expected out=" + String((Int(outOff) ?? 0) - 1))
        TestHarness.writeMarker(mode: "smoke", name: "223-libdl-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("223-libdl-2") { cont.resume() }
        }
        // 还原净零: 收曲库页 + 快照回写曲库 + 摘两枚缓存文件 + refresh
        // + 三键清零 (收笔时呈现栈排空, 队列零触碰)。
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreLibDl()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessLibDlOut.isEmpty && player.harnessLibDlFired.isEmpty && player.harnessLibDlFire.isEmpty
        player.note("libdl probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "223-libdl-restored")
    }

    /// 224-orphan 的 probe 本体 (feat 224 缓存孤儿清理): 223 移交链尾后
    /// 的免挂流种子窗。种子一枚孤儿缓存文件 BV1FT30Orph0-0.audio——合
    /// 成 BV 不在任何播放面 (曲库/歌单/点赞/队列/历史), keep 集必不含;
    /// 前面网络窗遗留的缓存污染行全在 keep 集, 永不成孤儿 → 它是全缓存
    /// 唯一孤儿。fire 消费门挂根层 (清理面无页可开, 不开页也命中)。
    /// 拍1 fire「orphans」证 Out=orphans:1, 拍2 fire「clean」走
    /// cleanOrphanCache 真路径证 Out=cleaned:1 且种子被摘——恰好一枚
    /// 同时排除双删/零删两态。门走 223 restored marker (双门分离铁律,
    /// 不吃 223 的 ack)。还原: 摘种子文件+refresh+三键清零 allCleared。
    /// 链尾 finishSmoke 由 223 移交至此 (单点铁律)。
    func runOrphanProbe() async {
        print("HARNESS orphanProbe: waiting for 223 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("223-libdl-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: 三键清零 + 摘可能残留的种子文件。
        player.harnessOrphanFire = ""
        player.harnessOrphanOut = ""
        player.harnessOrphanFired = ""
        StreamCache.remove("BV1FT30Orph0-0.audio")
        player.refreshCacheStats()
        // 种子: 一枚孤儿缓存文件 (合成 BV, 任何 keep 集都不含)。
        player.harnessSeedOrphan()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: fire「orphans」——检测面: Out=orphans:1 (全缓存唯一孤儿)。
        player.harnessOrphanFire = "orphans"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outDetect = player.harnessOrphanOut
        let firedDetect = player.harnessOrphanFired
        let fireClearedDetect = player.harnessOrphanFire.isEmpty
        let detectOK = outDetect == "orphans:1"
        player.note("orphan detect out=" + outDetect + " fired=" + firedDetect + " fireCleared=" + String(fireClearedDetect) + " detectOK=" + String(detectOK) + " expected out=orphans:1")
        TestHarness.writeMarker(mode: "smoke", name: "224-orphan")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("224-orphan") { cont.resume() }
        }
        // 拍2: fire「clean」——清理面: 走 cleanOrphanCache 真路径 (管理
        // 页菜单项同门), Out=cleaned:1 且种子文件被摘。
        player.harnessOrphanFire = "clean"
        try? await Task.sleep(nanoseconds: 900_000_000)
        let outClean = player.harnessOrphanOut
        let firedClean = player.harnessOrphanFired
        let fireClearedClean = player.harnessOrphanFire.isEmpty
        let goneClean = !StreamCache.has(StreamCache.fileURL(for: "BV1FT30Orph0", cid: 0, kind: "audio"))
        let cleanOK = outClean == "cleaned:1"
        player.note("orphan clean out=" + outClean + " fired=" + firedClean + " fireCleared=" + String(fireClearedClean) + " cleanOK=" + String(cleanOK) + " gone=" + String(goneClean) + " expected out=cleaned:1")
        TestHarness.writeMarker(mode: "smoke", name: "224-orphan-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("224-orphan-2") { cont.resume() }
        }
        // 还原净零: 摘种子文件 (拍2 已删, 防御性再摘) + refresh + 三键
        // 清零 allCleared (收笔时呈现栈排空, 队列零触碰)。
        player.harnessRestoreOrphan()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessOrphanOut.isEmpty && player.harnessOrphanFired.isEmpty && player.harnessOrphanFire.isEmpty
        player.note("orphan probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "224-orphan-restored")
        // Single finisher rule: chain tail moved to 225.
    }

    func runLyricsProbe() async {
        // 链门: 224 的 restored marker (双门分离契约)。
        print("HARNESS lyricsProbe: waiting for 224 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("224-orphan-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        player.isSearchPresented = false
        // 跨 launch 残留防御: 种子/侧门/Out 全清。
        player.harnessRestoreLyrics()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 种子: 两条 ASCII 歌词 (合成 BV 不在任何播放面, 词根 Quartz/Tide
        // 独特, 其他烟窗真词目不会混入命中数)。
        player.harnessSeedLyrics()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 小写查询——不走 runSearch, 网络面保持空结果正是本地命中区
        // 的呈现前提; 检测面 Out=hits:1 (大小写折叠命中 Quartz 行, 恰一
        // 行差分同时排除双留/零命/污染三态)。
        player.harnessLyricsQuery = "quartz"
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        let outFold = player.harnessLyricsOut
        let foldOK = outFold == "hits:1"
        player.note("lyrics fold out=" + outFold + " foldOK=" + String(foldOK) + " expected out=hits:1")
        TestHarness.writeMarker(mode: "smoke", name: "225-lyrics")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("225-lyrics") { cont.resume() }
        }
        // 拍2: 全大写查询——重呈现先关后开 (sheet-and-cover 铁律),
        // COLLIDES 命中第二行 (大小写不敏感面反证, 恰一行差分证查询词
        // 换词时命中跟随而非粘连)。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessLyricsQuery = "COLLIDES"
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        let outCaps = player.harnessLyricsOut
        let capsOK = outCaps == "hits:1"
        player.note("lyrics caps out=" + outCaps + " capsOK=" + String(capsOK) + " expected out=hits:1")
        TestHarness.writeMarker(mode: "smoke", name: "225-lyrics-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("225-lyrics-2") { cont.resume() }
        }
        // 还原净零: 关 sheet + 摘种子 + 清查询/Out (收笔时呈现栈排空,
        // 队列/播放全程零触碰)。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreLyrics()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessLyricsQuery == nil && player.harnessLyricsOut.isEmpty
        player.note("lyrics probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "225-lyrics-restored")
        // Single finisher rule: chain tail moved to 226.
    }

    func runCSVProbe() async {
        // 链门: 225 的 restored marker (双门分离契约)。
        print("HARNESS csvProbe: waiting for 225 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("225-lyrics-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: 种子/侧门/Out 全清 (内存种子幂等)。
        player.harnessRestoreCSV()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 种子: 两枚合成计数 (3/1 两档差分) 直入内存 playCounts——合成
        // BV 不在任何曲库, 题名走回退形状「bvid,,计数,bvid」, 前面网络窗
        // 真曲行文不含 BV1FT30CSV 前缀, contains 判据污染免疫。
        player.harnessSeedCSV()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: plain 火种——根层 onChange 对 listeningReport.csv 逐字 contains
        // 写 Out=plain:1 (a1 行「BV1FT30CSVa1,,3,BV1FT30CSVa1」, 恰一行
        // 差分排除双留/零命/污染三态)。
        player.harnessCSVFire = "csvplain"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outPlain = player.harnessCSVOut
        let plainOK = outPlain == "plain:1"
        player.note("csv plain out=" + outPlain + " plainOK=" + String(plainOK) + " expected out=plain:1")
        TestHarness.writeMarker(mode: "smoke", name: "226-csv")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("226-csv") { cont.resume() }
        }
        // 拍2: esc 火种——b2 行计数 1 (换词跟随非粘连的反证面, 恰一行
        // 差分; fire 消费同门, Fired 回显后同刻清空)。
        player.harnessCSVFire = "csvesc"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outEsc = player.harnessCSVOut
        let escOK = outEsc == "esc:1"
        player.note("csv esc out=" + outEsc + " escOK=" + String(escOK) + " expected out=esc:1")
        TestHarness.writeMarker(mode: "smoke", name: "226-csv-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("226-csv-2") { cont.resume() }
        }
        // 还原净零: 摘两枚合成计数 + 三键清零 allCleared (收笔时呈现栈
        // 排空, 队列/播放全程零触碰; 内存种子无 UserDefaults 残留)。
        player.harnessRestoreCSV()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessCSVOut.isEmpty && player.harnessCSVFired.isEmpty && player.harnessCSVFire.isEmpty
        player.note("csv probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "226-csv-restored")
        // Single finisher rule: chain tail moved to 227.
    }

    func runHeatmapProbe() async {
        // 链门: 226 的 restored marker (双门分离契约)。
        print("HARNESS heatmapProbe: waiting for 226 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("226-csv-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: restore 幂等 (capture 键缺失走单删兜底,
        // 上次窗崩在 restore 前残留的合成库也被清回)。
        player.harnessRestoreHeatmap()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 种子: 整库换成同小时格合成两枚 (真历史先快照进 capture 键,
        // restore 原样写回——histogram 全库纯净, 判据不掺真历史行; 直写
        // storageKey 绕 record 的 isPaused 门, 零旗子副作用)。
        player.harnessSeedHeatmap()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: hot 火种——根层 onChange 对 listenStatsHourBins 真源判
        // 非零格数与计数写 Out=hh:1:2 (零命 hh:0:0/单枚 hh:1:1/双格扩
        // 散 hh:2:* 三态全排除; 判值不判具体小时, 跨小时边界免疫)。
        player.harnessHeatmapFire = "heathot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessHeatmapOut
        let hotOK = outHot == "hh:1:2"
        player.note("heatmap hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=hh:1:2")
        TestHarness.writeMarker(mode: "smoke", name: "227-heatmap")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("227-heatmap") { cont.resume() }
        }
        // 拍2: 摘 b2 重种单枚——heatone 判 Out=hh:1:1 (计数跟随非粘连的
        // 反证面; fire 消费同门, Fired 回显后同刻清空)。
        player.harnessSeedHeatmapOne()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessHeatmapFire = "heatone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessHeatmapOut
        let oneOK = outOne == "hh:1:1"
        player.note("heatmap one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=hh:1:1")
        TestHarness.writeMarker(mode: "smoke", name: "227-heatmap-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("227-heatmap-2") { cont.resume() }
        }
        // 还原净零: capture 写回真历史 + 三键清零 allCleared (收笔时呈现
        // 栈排空, 队列/播放全程零触碰)。
        player.harnessRestoreHeatmap()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessHeatmapOut.isEmpty && player.harnessHeatmapFired.isEmpty && player.harnessHeatmapFire.isEmpty
        player.note("heatmap probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "227-heatmap-restored")
        // Single finisher rule: chain tail moved to 228.
    }

    func runTrendProbe() async {
        // 链门: 227 的 restored marker (双门分离契约)。
        print("HARNESS trendProbe: waiting for 227 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("227-heatmap-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: restore 幂等 (capture 键缺失走单删兜底,
        // 上次窗崩在 restore 前残留的合成库也被清回)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 种子: 整库换成今天+昨天各一枚 (startOfDay+10h 锚日期格, 跨时
        // 区零漂移; 真历史先快照进 capture 键, restore 原样写回——trend
        // 全库纯净判据不掺真历史行; 直写 storageKey 绕 record 的
        // isPaused 门, 零旗子副作用)。
        player.harnessSeedTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: hot 火种——根层 onChange 对 listenStatsDayTrend 与
        // listenStatsStreakDays 真源判形状写 Out=dd:2:2:2 (恰两日两枚连
        // 听 2; 零命 dd:0:0:0/单日 dd:1:1:1/断链连听 1 三态全排除; 判
        // 值不判具体日期, 跨午夜边界免疫)。
        player.harnessTrendFire = "trendhot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessTrendOut
        let hotOK = outHot == "dd:2:2:2"
        player.note("trend hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=dd:2:2:2")
        TestHarness.writeMarker(mode: "smoke", name: "228-trend")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("228-trend") { cont.resume() }
        }
        // 拍2: 摘昨天那枚重种单枚——trendone 判 Out=dd:1:1:1 (连听断裂
        // 跟随非粘连的反证面; fire 消费同门, Fired 回显后同刻清空)。
        player.harnessSeedTrendOne()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessTrendFire = "trendone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessTrendOut
        let oneOK = outOne == "dd:1:1:1"
        player.note("trend one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=dd:1:1:1")
        TestHarness.writeMarker(mode: "smoke", name: "228-trend-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("228-trend-2") { cont.resume() }
        }
        // 还原净零: capture 写回真历史 + 三键清零 allCleared (收笔时呈现
        // 栈排空, 队列/播放全程零触碰)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessTrendOut.isEmpty && player.harnessTrendFired.isEmpty && player.harnessTrendFire.isEmpty
        player.note("trend probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "228-trend-restored")
        // Single finisher rule: chain tail moved to 229.
    }

    func runWeekdayProbe() async {
        // 链门: 228 的 restored marker (双门分离契约)。
        print("HARNESS weekdayProbe: waiting for 228 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("228-trend-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: restore 幂等 (capture 键缺失走单删兜底,
        // 上次窗崩在 restore 前残留的合成库也被清回; weekday 三键同面
        // 清零)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 种子: 复用 228 整库两枚 (今天+昨天, 恒落两个不同星期格——判据
        // 对今天是周几全免疫; 真历史快照进 capture 键, restore 原样写
        // 回——weekdayHistogram 全库纯净判据不掺真历史行; 直写
        // storageKey 绕 record 的 isPaused 门, 零旗子副作用)。
        player.harnessSeedTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: hot 火种——根层 onChange 对 listenStatsWeekdayBins 真源判
        // 形状写 Out=wd:2:2 (恰两格各一枚; 零命 wd:0:0/单格聚合 wd:1:2/
        // 双格扩散 wd:2:>2 三态全排除; 判值不判具体星期, 对今天是周几免
        // 疫)。
        player.harnessWeekdayFire = "weekdayhot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessWeekdayOut
        let hotOK = outHot == "wd:2:2"
        player.note("weekday hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=wd:2:2")
        TestHarness.writeMarker(mode: "smoke", name: "229-weekday")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("229-weekday") { cont.resume() }
        }
        // 拍2: 摘昨天那枚重种单枚——weekdayone 判 Out=wd:1:1 (单格跟随
        // 非粘连的反证面; fire 消费同门, Fired 回显后同刻清空)。
        player.harnessSeedTrendOne()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessWeekdayFire = "weekdayone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessWeekdayOut
        let oneOK = outOne == "wd:1:1"
        player.note("weekday one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=wd:1:1")
        TestHarness.writeMarker(mode: "smoke", name: "229-weekday-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("229-weekday-2") { cont.resume() }
        }
        // 还原净零: capture 写回真历史 + weekday 三键清零 allCleared (收
        // 笔时呈现栈排空, 队列/播放全程零触碰)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessWeekdayOut.isEmpty && player.harnessWeekdayFired.isEmpty && player.harnessWeekdayFire.isEmpty
        player.note("weekday probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "229-weekday-restored")
        // Single finisher rule: chain tail moved to 230.
    }

    func runMonthProbe() async {
        // 链门: 229 的 restored marker (双门分离契约)。
        print("HARNESS monthProbe: waiting for 229 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("229-weekday-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御: restore 幂等 (capture 键缺失走单删兜底;
        // month 三键同面清零)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 种子: 复用 228 整库两枚 (今天+昨天, 同一自然月——月度直方图按
        // 月落格, 两枚恒聚同格; 真历史快照进 capture 键, restore 原样写
        // 回——monthTrend 全库纯净判据不掺真历史行; 直写 storageKey 绕
        // record 的 isPaused 门, 零旗子副作用)。
        player.harnessSeedTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: hot 火种——根层 onChange 对 listenStatsMonthBins 真源判
        // 形状写 Out=mm:1:2 (恰一格计数 2; 零命 mm:0:0/按日误分格
        // mm:2:*/单枚 mm:1:1 三态全排除; 判值不判具体月份, 对今天是几
        // 月全免疫)。
        player.harnessMonthFire = "monthhot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessMonthOut
        let hotOK = outHot == "mm:1:2"
        player.note("month hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=mm:1:2")
        TestHarness.writeMarker(mode: "smoke", name: "230-month")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("230-month") { cont.resume() }
        }
        // 拍2: 摘昨天那枚重种单枚——monthone 判 Out=mm:1:1 (计数跟随非
        // 粘连的反证面; fire 消费同门, Fired 回显后同刻清空)。
        player.harnessSeedTrendOne()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessMonthFire = "monthone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessMonthOut
        let oneOK = outOne == "mm:1:1"
        player.note("month one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=mm:1:1")
        TestHarness.writeMarker(mode: "smoke", name: "230-month-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("230-month-2") { cont.resume() }
        }
        // 还原净零: capture 写回真历史 + month 三键清零 allCleared (收
        // 笔时呈现栈排空, 队列/播放全程零触碰)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessMonthOut.isEmpty && player.harnessMonthFired.isEmpty && player.harnessMonthFire.isEmpty
        player.note("month probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "230-month-restored")
        // Single finisher rule: chain tail moved to 231.
    }

    // 231-records: 全史最高单日+单月收听纪录探测——复用 228/230 的整库
    // 两枚种子 (今天+昨天, 同一自然月), busiestDay 判单日 busiestMonth
    // 判单月; 免挂流纯种子态零网络腿。
    func runRecordsProbe() async {
        // 链门: 230 的 restored marker (双门分离契约)。
        print("HARNESS recordsProbe: waiting for 230 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("230-month-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御 + 种子: 复用 228 整库两枚 (今天+昨天同月),
        // restore 幂等前置, 真历史快照进 capture 键原样写回。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSeedTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: recordshot 火种——判 Out=rr:d1m2 (恰一最高日两枚同月聚
        // 同格; 零命 rr:d0m0/双日扩散 rr:d2*/单月空 rr:*m0 三态全排除)。
        player.harnessRecordsFire = "recordshot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessRecordsOut
        let hotOK = outHot == "rr:d1m2"
        player.note("records hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=rr:d1m2")
        TestHarness.writeMarker(mode: "smoke", name: "231-records")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("231-records") { cont.resume() }
        }
        // 拍2: 摘昨天重种单枚——recordone 判 Out=rr:d1m1 (计数跟随非
        // 粘连; fire 同门, Fired 回显后同刻清空)。
        player.harnessSeedTrendOne()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRecordsFire = "recordone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessRecordsOut
        let oneOK = outOne == "rr:d1m1"
        player.note("records one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=rr:d1m1")
        TestHarness.writeMarker(mode: "smoke", name: "231-records-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("231-records-2") { cont.resume() }
        }
        // 还原净零: capture 写回真历史 + records 三键清零 allCleared。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessRecordsOut.isEmpty && player.harnessRecordsFired.isEmpty && player.harnessRecordsFire.isEmpty
        player.note("records probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "231-records-restored")
        // Single finisher rule: chain tail moved to 232.
    }

    // 232-overview: 收听概览三真源探测 (免挂流纯种子态零网络腿)——跨度
    // 走 LocalPlayHistory (复用 228 种子), 曲种与日均走内存 playCounts
    // (23-recap 同门整库替换, 镜像视图侧不可写由模型代写)。拍1 双腿齐
    // 备判 ov:d2u2a1, 拍2 摘昨日+曲种缩一枚判 ov:d1u1a2, 还原 trend 净
    // 零面盖住 overview 三键+曲种镜像写回。
    func runOverviewProbe() async {
        // 链门: 231 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS overviewProbe: waiting for 231 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("231-records-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御 + restore 幂等前置: 曲种镜像此刻捕获 (种子
        // 只换内存不落盘——免挂流零真播放, recordPlay 不可能重读镜像,
        // 镜像写回即净零; 崩在 restore 前的合成库跨 launch 也被镜像重
        // 建洗回)。
        let mirrorCounts = player.playCounts
        player.harnessRestoreTrend()
        player.harnessRestoreOverviewTally(mirrorCounts)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSeedTrend()
        player.harnessSeedOverviewTally(["BV1FT30OVAa1": 1, "BV1FT30OVAb2": 1])
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: ovshot 火种——判 Out=ov:d2u2a1 (跨度 2/曲种 2/日均 1;
        // 零命 ov:d0u0a0/单日跨度 ov:d1*/曲种粘连 ov:*u1a2 三态全排除)。
        player.harnessOverviewFire = "ovshot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessOverviewOut
        let hotOK = outHot == "ov:d2u2a1"
        player.note("overview hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=ov:d2u2a1")
        TestHarness.writeMarker(mode: "smoke", name: "232-overview")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("232-overview") { cont.resume() }
        }
        // 拍2: 摘昨日重种单枚 + 曲种缩一枚集中 2 次——ovone 判
        // Out=ov:d1u1a2 (跨度 1/曲种 1/日均 2 跟随; fire 同门, Fired 回
        // 显后同刻清空)。
        player.harnessSeedTrendOne()
        player.harnessSeedOverviewTally(["BV1FT30OVAa1": 2])
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessOverviewFire = "ovone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessOverviewOut
        let oneOK = outOne == "ov:d1u1a2"
        player.note("overview one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=ov:d1u1a2")
        TestHarness.writeMarker(mode: "smoke", name: "232-overview-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("232-overview-2") { cont.resume() }
        }
        // 还原净零: trend 写回真历史+两组三键清零 + 曲种镜像写回。
        player.harnessRestoreTrend()
        player.harnessRestoreOverviewTally(mirrorCounts)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessOverviewOut.isEmpty && player.harnessOverviewFired.isEmpty && player.harnessOverviewFire.isEmpty
        player.note("overview probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "232-overview-restored")
        // Single finisher rule: chain tail moved to 233.
    }

    // 233-firstlisten: 首听日期真源探测 (免挂流纯种子态零网络腿)——复用
    // 228 历史种子 (今天+昨天各一枚), firstListen 最早一条=昨天。拍1 判
    // fl:1, 拍2 摘昨日重种单枚判 fl:0, 还原 trend 净零面盖住 firstListen
    // 三键。
    func runFirstListenProbe() async {
        // 链门: 232 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS firstListenProbe: waiting for 232 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("232-overview-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御 + restore 幂等前置 (窗崩在 restore 前残留的
        // 合成库也被清回)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSeedTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: flshot 火种——判 Out=fl:1 (首听=最早一条=昨天, 今天起算
        // 差 1 天; 零命 fl:none/真历史污染 fl:d2+ 两态全排除)。
        player.harnessFirstListenFire = "flshot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessFirstListenOut
        let hotOK = outHot == "fl:1"
        player.note("firstlisten hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=fl:1")
        TestHarness.writeMarker(mode: "smoke", name: "233-firstlisten")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("233-firstlisten") { cont.resume() }
        }
        // 拍2: 摘昨日重种单枚——flone 判 Out=fl:0 (首听=今天, 差 0 天
        // 跟随; fire 同门, Fired 回显后同刻清空)。
        player.harnessSeedTrendOne()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessFirstListenFire = "flone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessFirstListenOut
        let oneOK = outOne == "fl:0"
        player.note("firstlisten one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=fl:0")
        TestHarness.writeMarker(mode: "smoke", name: "233-firstlisten-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("233-firstlisten-2") { cont.resume() }
        }
        // 还原净零: trend 写回真历史 + firstListen 三键清零 allCleared。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessFirstListenOut.isEmpty && player.harnessFirstListenFired.isEmpty && player.harnessFirstListenFire.isEmpty
        player.note("firstlisten probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "233-firstlisten-restored")
        // Single finisher rule: chain tail moved to 234.
    }

    // feat 235 收听次数分布的净零探测——countBuckets 四桶纯种子态: 五键
    // 计数整库替换 (232 同门内存代写, 免库 fixture 纯 tally 域零解析零
    // 挂载), 拍1 判 cb:1:1:2:1 (四桶各有其种), 拍2 缩两键判 cb:1:1:0:0
    // (3-5 与 6+ 清零跟随非粘连), 还原计数镜像净零盖 count 三键。
    func runCountBucketsProbe() async {
        // 链门: 233 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS countProbe: waiting for 233 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("233-firstlisten-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // restore 幂等前置: 计数镜像此刻捕获, 窗崩在 restore 前残留的
        // 种子计数也被镜像写回洗回 (纯 tally 域, 库不动无 fixture)。
        let mirrorCounts = player.playCounts
        player.harnessRestoreCountTally(mirrorCounts)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSeedCountTally()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: cbshot 火种——判 Out=cb:1:1:2:1 (五键 {a:1,b:2,c:3,d:3,
        // e:6} 四桶各有其种; 零命 cb:0:0:0:0/单桶折叠/计数粘连三态排除)。
        player.harnessCountFire = "cbshot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessCountOut
        let hotOK = outHot == "cb:1:1:2:1"
        player.note("count hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=cb:1:1:2:1")
        TestHarness.writeMarker(mode: "smoke", name: "235-count")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("235-count") { cont.resume() }
        }
        // 拍2: 缩两键重种——cbone 判 Out=cb:1:1:0:0 (深两桶清零跟随;
        // fire 同门, Fired 回显后同刻清空)。
        player.harnessSeedCountOne()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessCountFire = "cbone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessCountOut
        let oneOK = outOne == "cb:1:1:0:0"
        player.note("count one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=cb:1:1:0:0")
        TestHarness.writeMarker(mode: "smoke", name: "235-count-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("235-count-2") { cont.resume() }
        }
        // 还原净零: 计数镜像写回 + count 三键清零 allCleared。
        player.harnessRestoreCountTally(mirrorCounts)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessCountOut.isEmpty && player.harnessCountFired.isEmpty && player.harnessCountFire.isEmpty
        player.note("count probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "235-count-restored")
        // Single finisher rule: chain tail moved to 236.
    }

    // 236-lastlisten: 最近收听日期真源探测 (免挂流纯种子态零网络腿)——
    // 233 首听同窗镜像: 种子走 228 的 harnessSeedTrend (今昨两日各一枚,
    // lastListen=最新一条=今天), 拍1 判 ll:0, 拍2 摘今天重种仅昨天
    // (harnessSeedTrendYesterday) 判 ll:1 跟随非粘连, 还原真历史净零盖
    // lastListen 三键。
    func runLastListenProbe() async {
        // 链门: 235 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS lastListenProbe: waiting for 235 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("235-count-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御 + restore 幂等前置 (窗崩在 restore 前残留的
        // 合成条目也被真历史写回洗回)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSeedTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: llshot 火种——判 Out=ll:0 (lastListen=最新一条=今天, 差
        // 0 天; 零命 ll:none/真历史污染 ll:d1+ 两态全排除)。
        player.harnessLastListenFire = "llshot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessLastListenOut
        let hotOK = outHot == "ll:0"
        player.note("lastlisten hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=ll:0")
        TestHarness.writeMarker(mode: "smoke", name: "236-lastlisten")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("236-lastlisten") { cont.resume() }
        }
        // 拍2: 摘今天重种仅昨天——llone 判 Out=ll:1 (lastListen=昨天,
        // 差 1 天跟随; fire 同门, Fired 回显后同刻清空)。
        player.harnessSeedTrendYesterday()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLastListenFire = "llone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessLastListenOut
        let oneOK = outOne == "ll:1"
        player.note("lastlisten one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=ll:1")
        TestHarness.writeMarker(mode: "smoke", name: "236-lastlisten-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("236-lastlisten-2") { cont.resume() }
        }
        // 还原净零: trend 写回真历史 + lastListen 三键清零 allCleared。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessLastListenOut.isEmpty && player.harnessLastListenFired.isEmpty && player.harnessLastListenFire.isEmpty
        player.note("lastlisten probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "236-lastlisten-restored")
    }

    // 237-gap (feat 237 最长空窗) 的净零探测——236 移交链尾的免挂流种子
    // 窗。复用 228 历史种子族 (harnessSeedTrend/harnessSeedTrendYesterday),
    // 真历史快照 harness_trend_capture 键 restore 原样写回; fire 消费门挂
    // SmokeFireGates, 双拍判形状不判具体日期 (跨日界免疫); 本体无网络腿。
    func runGapProbe() async {
        // 链门: 236 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS gapProbe: waiting for 236 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("236-lastlisten-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御 + restore 幂等前置 (窗崩在 restore 前残留的
        // 合成条目也被真历史写回洗回)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSeedTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: gpshot 火种——判 Out=gap:0 (今昨相邻两枚种子, 今天有收听,
        // 零命 gap:none/真历史污染 gap:d1+ 两态全排除)。
        player.harnessGapFire = "gpshot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessGapOut
        let hotOK = outHot == "gap:0"
        player.note("gap hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=gap:0")
        TestHarness.writeMarker(mode: "smoke", name: "237-gap")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("237-gap") { cont.resume() }
        }
        // 拍2: 摘今天重种仅昨天——gpone 判 Out=gap:1 (尾段空窗 1 天跟随,
        // 非粘连; fire 同门, Fired 回显后同刻清空)。
        player.harnessSeedTrendYesterday()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessGapFire = "gpone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessGapOut
        let oneOK = outOne == "gap:1"
        player.note("gap one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=gap:1")
        TestHarness.writeMarker(mode: "smoke", name: "237-gap-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("237-gap-2") { cont.resume() }
        }
        // 还原净零: trend 写回真历史 + lastListen/gap 两组三键清零
        // allCleared (236 漏落的 lastListen 清零随 restore 补齐)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessGapOut.isEmpty && player.harnessGapFired.isEmpty && player.harnessGapFire.isEmpty
        player.note("gap probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "237-gap-restored")
    }

    // 238-streak (feat 238 最长连听) 的净零探测——237 移交链尾的免挂流种
    // 子窗。复用 228 历史种子族 (harnessSeedTrend/harnessSeedTrendYesterday),
    // 真历史快照 harness_trend_capture 键 restore 原样写回; fire 消费门挂
    // SmokeFireGates lateGates, 双拍判形状不判具体日期 (跨日界免疫); 本体
    // 无网络腿。
    func runStreakProbe() async {
        // 链门: 237 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS streakProbe: waiting for 237 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("237-gap-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 跨 launch 残留防御 + restore 幂等前置 (窗崩在 restore 前残留的
        // 合成条目也被真历史写回洗回)。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSeedTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: stshot 火种——判 Out=streak:2 (今昨相邻两枚种子两天都有收
        // 听, 零命 streak:none/真历史污染 streak:dN 两态全排除)。
        player.harnessStreakFire = "stshot"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outHot = player.harnessStreakOut
        let hotOK = outHot == "streak:2"
        player.note("streak hot out=" + outHot + " hotOK=" + String(hotOK) + " expected out=streak:2")
        TestHarness.writeMarker(mode: "smoke", name: "238-streak")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("238-streak") { cont.resume() }
        }
        // 拍2: 摘今天重种仅昨天——stone 判 Out=streak:1 (尾段跟随非粘连;
        // fire 同门, Fired 回显后同刻清空)。
        player.harnessSeedTrendYesterday()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessStreakFire = "stone"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let outOne = player.harnessStreakOut
        let oneOK = outOne == "streak:1"
        player.note("streak one out=" + outOne + " oneOK=" + String(oneOK) + " expected out=streak:1")
        TestHarness.writeMarker(mode: "smoke", name: "238-streak-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("238-streak-2") { cont.resume() }
        }
        // 还原净零: trend 写回真历史 + streak 三键清零 allCleared。
        player.harnessRestoreTrend()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = player.harnessStreakOut.isEmpty && player.harnessStreakFired.isEmpty && player.harnessStreakFire.isEmpty
        player.note("streak probe restored allCleared=" + String(allCleared) + " expected allCleared=true")
        TestHarness.writeMarker(mode: "smoke", name: "238-streak-restored")
        // Single finisher rule: chain tail moved to 243 (next window).
    }

    // 243-lowpower: 低电量自动省流的净零探测——系统低电量与省流开关并联
    // 武装同一挂载门 (dataSaverArmed 的 OR 语义), 模拟器开不了真低电量,
    // 探针经 harnessSetLowPower 直写模型镜像位 (didSet 照走省流反应路径,
    // CI Wi-Fi 下门压不住视频=零网络); 判据走纯函数 dataSaverArmed 的活
    // 旗组合 (toggle off + lowpower on ⇒ 门武装), 播放设置 sheet 截图照
    // 只读 LabeledContent 行; 还原净零 (镜像位回 false + sheet 收起)。
    func runLowPowerProbe() async {
        // 链门: 238 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS lowPowerProbe: waiting for 238 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("238-streak-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 拍1: 种低电量镜像位 ON (用户省流开关保持 off——孤立变量), 播放
        // 设置 sheet 就位——判门武装, 只读行照真态。
        player.harnessSetLowPower(true)
        player.presentedSheet = .preferences
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let armed1 = PlaybackState.dataSaverArmed(dataSaverOn: player.isDataSaverOn, isLowPower: player.isLowPowerMode)
        player.note("lowpower armed=" + String(armed1) + " row=" + (player.isLowPowerMode ? "开" : "关") + " toggle=" + String(player.isDataSaverOn) + " expected armed=true row=开 toggle=false")
        TestHarness.writeMarker(mode: "smoke", name: "243-lowpower")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("243-lowpower") { cont.resume() }
        }
        // 拍2: 还原——低电量镜像位回 false, 门解除, sheet 收起净零。
        player.presentedSheet = nil
        player.harnessSetLowPower(false)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let armed2 = PlaybackState.dataSaverArmed(dataSaverOn: player.isDataSaverOn, isLowPower: player.isLowPowerMode)
        player.note("lowpower restored armed=" + String(armed2) + " toggle=" + String(player.isDataSaverOn) + " expected armed=false toggle=false")
        TestHarness.writeMarker(mode: "smoke", name: "243-lowpower-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("243-lowpower-2") { cont.resume() }
        }
        // 还原净零: 镜像位回 false + 呈现栈收起。
        let allRestored = player.isLowPowerMode == false && player.presentedSheet == nil
        player.note("lowpower probe restored allRestored=" + String(allRestored) + " expected allRestored=true")
        TestHarness.writeMarker(mode: "smoke", name: "243-lowpower-restored")
        // Single finisher rule: chain tail moved to 244.
    }

    // 244-sleeptimer: 睡眠定时器剩余时间指示的净零探测——纯函数
    // SleepTimer.caption 的两个武装面 (分钟制 deadline / 播完本曲旗)
    // 各拍一张指示行照, ceil 舍入让分钟数在窗口内稳定 (1799.5s→
    // "剩余 30 分钟"), 播完本曲旗内部清 deadline 的互斥语义由
    // caption2 一并钉; 指示行住播放页 upNextStrip 上方 (主视图常
    // 驻, 免 sheet 呈现); 还原净零 (双臂全摘 + deadline 归 nil)。
    func runSleepTimerProbe() async {
        // 链门: 243 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS sleepTimerProbe: waiting for 243 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("243-lowpower-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 拍1: 武装 30 分钟定时器——deadline 分支文案 "剩余 30 分钟"。
        player.setSleepTimer(.minutes(30))
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let caption1 = player.sleepTimer.caption(at: Date())
        player.note("sleeptimer armed caption=" + (caption1 ?? "nil") + " expected=剩余 30 分钟")
        TestHarness.writeMarker(mode: "smoke", name: "244-sleeptimer")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("244-sleeptimer") { cont.resume() }
        }
        // 拍2: 播完本曲旗接管 (内部清 deadline)——旗分支文案钉。
        player.setSleepTimer(.afterTrack)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let caption2 = player.sleepTimer.caption(at: Date())
        player.note("sleeptimer flag caption=" + (caption2 ?? "nil") + " expected=播完本曲停止")
        TestHarness.writeMarker(mode: "smoke", name: "244-sleeptimer-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("244-sleeptimer-2") { cont.resume() }
        }
        // 还原净零: 双臂全摘, deadline 归 nil, 指示行消失。
        player.setSleepTimer(.off)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let allRestored = player.sleepTimer == .off && player.presentedSheet == nil
        player.note("sleeptimer probe restored allRestored=" + String(allRestored) + " expected allRestored=true")
        TestHarness.writeMarker(mode: "smoke", name: "244-sleeptimer-restored")
        // 链尾 finishSmoke 已移交 245-playlist-batch (摘调用不是写注释
        // 铁律, fa90ceb 教训: 注释写了移交但代码没摘=抢跑杀链)。
    }

    /// 245-playlist-batch (feat 245) 尾窗: 244 承接链尾。歌单多选批量
    /// 下一首+批量点赞净零双拍——快照队列与 likes 键后 harnessSeedLikedQueue
    /// 种 3 行真 cid 免挂流队列, saveQueueAsPlaylist 把队列本尊种成"批量
    /// 演练"歌单 (行 bvid=队列免挂流契约), drill 复用 60 的 selectDrill
    /// (详情 onAppear 进多选勾前 2 行), 呈现拍1 冻结多选面; ack 后
    /// harnessPlaylistBatchNextFire 消费走与菜单钮同一 appendToQueue
    /// next: (playing 后插 2 行 count 3→5), 拍2 冻结回执面; ack 后
    /// harnessPlaylistBatchLikeFire 消费走同一 likeTrackRows (only-add
    /// 计划, +2), 还原净零 (删除演练歌单+队列快照回写+likes 键回写+
    /// 模型重读+双旗清零)。
    func runPlaylistBatchProbe() async {
        print("HARNESS playlistBatchProbe probe: waiting for 244 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("244-sleeptimer-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现与双旗先归零再开拍。
        player.isPlaylistDetailHarnessPresented = false
        player.harnessPlaylistBatchNextFire = false
        player.harnessPlaylistBatchLikeFire = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let defaults = UserDefaults.standard
        let oldLiked = defaults.object(forKey: LocalLikeStore.storageKey)
        let oldLikeTitles = defaults.object(forKey: LocalLikeStore.titlesKey)
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS playlistBatchProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding"); fflush(stdout)
        // 种子: 3 行真 cid 免挂流队列 → 队列本尊存成歌单 (60 的
        // saveQueueAsPlaylist 种子法, 行 bvid 免挂流契约)。
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seedName = "批量演练"
        player.harnessPlaylistSelectDrill = true
        player.harnessPlaylistDetailName = seedName
        let saved = player.saveQueueAsPlaylist(named: seedName)
        let before = player.likedBvids.count
        player.note("batch probe seeded rows=" + String(player.playlistTracks(name: seedName).count) + " saved=" + String(saved) + " likedBefore=" + String(before))
        print("HARNESS playlistBatchProbe: seeded playlist rows=\(player.playlistTracks(name: seedName).count) saved=\(saved) likedBefore=\(before), presenting detail"); fflush(stdout)
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS playlistBatchProbe: detail presented, writing marker 1"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "245-playlist-batch")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("245-playlist-batch") { cont.resume() }
        }
        // 拍2: 批量下一首 fire 消费走菜单钮同一 appendToQueue next:
        // (前 2 行插到 playing 之后, count 3→5)。
        player.harnessPlaylistBatchNextFire = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let afterNext = player.queue.count
        let nextOK = afterNext == preRows.count + 2 && player.queueIndex == preIndex
        player.note("batch probe next count=" + String(afterNext) + " expected=" + String(preRows.count + 2) + " ok=" + String(nextOK))
        print("HARNESS playlistBatchProbe: next count=\(afterNext) expected=\(preRows.count + 2) ok=\(nextOK), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "245-playlist-batch-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("245-playlist-batch-2") { cont.resume() }
        }
        // 拍3: 批量点赞 fire 消费走菜单钮同一 likeTrackRows——only-add
        // 计划全选行未赞, +2。
        player.harnessPlaylistBatchLikeFire = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let afterLike = player.likedBvids.count
        let likeOK = afterLike == before + 2
        player.note("batch probe like after=" + String(afterLike) + " expected=" + String(before + 2) + " ok=" + String(likeOK))
        print("HARNESS playlistBatchProbe: like after=\(afterLike) expected=\(before + 2) ok=\(likeOK), marker 3"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "245-playlist-batch-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("245-playlist-batch-3") { cont.resume() }
        }
        // 还原净零: 关呈现 → 双旗清零 → 删演练歌单 → 队列快照回写 →
        // likes 键回写 → 模型重读。
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessPlaylistBatchNextFire = false
        player.harnessPlaylistBatchLikeFire = false
        try? await Task.sleep(nanoseconds: 400_000_000)
        player.deletePlaylist(seedName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        if let oldLiked { defaults.set(oldLiked, forKey: LocalLikeStore.storageKey) } else { defaults.removeObject(forKey: LocalLikeStore.storageKey) }
        if let oldLikeTitles { defaults.set(oldLikeTitles, forKey: LocalLikeStore.titlesKey) } else { defaults.removeObject(forKey: LocalLikeStore.titlesKey) }
        player.harnessReloadLikes()
        try? await Task.sleep(nanoseconds: 300_000_000)
        print("HARNESS playlistBatchProbe: restored playlistExists=\(player.playlistTracks(name: seedName).count == 0) queue=\(player.queue.count) expected=\(preRows.count) liked=\(player.likedBvids.count) drill=\(player.harnessPlaylistSelectDrill)"); fflush(stdout)
        player.note("batch probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "245-playlist-batch-restored")
        // 链尾 finishSmoke 已移交 246-remaining (摘调用不是写注释铁律,
        // fa90ceb 教训: 注释写了移交但代码没摘=抢跑杀链)。
    }

    /// 246-remaining (feat 246) 尾窗: 245 承接链尾。进度条右标剩余/总
    /// 时长切换净零双拍——免挂流 (harnessShowSampleHead 同步 track+
    /// resetTimeline, 不挂流不赌 CDN 骰), 呈现 player sheet 后点右标
    /// 翻旗, 两拍各 note scrubTailLabel 同算式文案 (截图面拍进度条区)。
    /// 旗是会话态零持久化, 还原=旗归 false+sheet 关+队列回预态。
    func runRemainingClockProbe() async {
        // 链门: 245 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS remainingClockProbe: waiting for 245 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("245-playlist-batch-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 免挂流腿: 快照预态 → 样例头 (同步 track 侧) → 呈现 player
        // sheet (playbackControls 里的 ScrubSlider 是右标宿主面)。
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessShowSampleHead()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let duration = player.track.duration
        let elapsed = player.elapsedSeconds
        player.isPlayerPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        // 拍1: 总时长形态 (旗缺省 false)——右标应显示无负号钟面。
        let totalLabel = PlaybackState.scrubTailLabel(showsRemaining: player.showsRemainingClock, elapsed: elapsed, duration: duration)
        player.note("remaining probe total label=" + totalLabel + " flag=" + String(player.showsRemainingClock))
        print("HARNESS remainingClockProbe: total label=\(totalLabel) flag=\(player.showsRemainingClock), marker 1"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "246-remaining")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("246-remaining") { cont.resume() }
        }
        // 拍2: 点右标翻旗 (tap 与探针走同一 setRemainingClockShown 真
        // 路径)——右标应显示 "-余量" 形态。
        player.setRemainingClockShown(true)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let remainingLabel = PlaybackState.scrubTailLabel(showsRemaining: player.showsRemainingClock, elapsed: elapsed, duration: duration)
        let flipOK = remainingLabel.hasPrefix("-")
        player.note("remaining probe flipped label=" + remainingLabel + " ok=" + String(flipOK))
        print("HARNESS remainingClockProbe: flipped label=\(remainingLabel) ok=\(flipOK), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "246-remaining-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("246-remaining-2") { cont.resume() }
        }
        // 还原净零: 旗归 false → sheet 关 → 队列回预态。
        player.setRemainingClockShown(false)
        player.isPlayerPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.showsRemainingClock == false && player.isPlayerPresented == false && player.queue.count == preRows.count
        player.note("remaining probe restored restoredOK=" + String(restoredOK))
        print("HARNESS remainingClockProbe: restored flag=\(player.showsRemainingClock) presented=\(player.isPlayerPresented) restoredOK=\(restoredOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "246-remaining-restored")
        // restored marker 直接开 249 的链门 (双门分离契约; 247-artist-sort
        // 已随艺人功能整体砍除, 249 从此承接 246)。
    }

    /// 249-season-sort (feat 249) 尾窗: 246 承接链尾 (原 247 已砍)。合集详情页歌曲排序
    /// 净零两拍——合成 BiliSeason 六行 (bvid b0..b5, cid 0 零网络挂载门,
    /// 行数据走 entry.item 库零触碰; 计数/最近播放在合成 bvid 下恒零,
    /// 其余两档语义由 artistSongRowsChecks 钉测覆盖, 本窗只钉标题序与
    /// entry.item 映射), 直呈 .season sheet 后同真路径 setSeasonSongSort,
    /// 两拍各 note 首行/尾行标题 (目录序 Zebra 开头; 标题序 Apple 开头
    /// Zebra 收尾), 判据走截图面。还原= sort 归 nil+sheet 关。
    func runSeasonSortProbe() async {
        // 链门: 246 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS seasonSortProbe: waiting for 246 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("246-remaining-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        let entries = (0..<6).map { slot -> BiliPlaylistEntry in
            let titles = ["Zebra", "Mango", "Kiwi", "Lemon", "Apple", "Fig"]
            let durations = [200, 300, 100, 400, 250, 150]
            let item = BiliSearchItem(bvid: "b\(slot)", title: titles[slot],
                                      author: "probe", durationSeconds: durations[slot],
                                      pic: nil, play: 0)
            return BiliPlaylistEntry(item: item, cid: 0)
        }
        let season = BiliSeason(id: 249, title: "probeSeasonSort", items: entries, sections: [
            BiliSeasonSection(title: "S1", indices: 0..<3),
            BiliSeasonSection(title: "S2", indices: 3..<6),
        ])
        player.setSeasonSongSort(nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.presentedSheet = .season(season)
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        // 拍1: 目录序 (sort 缺省 nil)——首行应为种子第 1 行 Zebra。
        let catalogItems = player.seasonSongItems(season)
        let catalogFirst = catalogItems.first?.item.title ?? ""
        let catalogOK = catalogFirst == "Zebra" && catalogItems.count == 6
        player.note("season sort probe catalog first=" + catalogFirst + " ok=" + String(catalogOK))
        print("HARNESS seasonSortProbe: catalog first=\(catalogFirst) ok=\(catalogOK), marker 1"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "249-season-sort")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("249-season-sort") { cont.resume() }
        }
        // 拍2: 点标题 pill (tap 与探针走同一 setSeasonSongSort 真路径)
        // ——首行应为标题序顶 Apple, 尾行 Zebra 收尾。
        player.setSeasonSongSort(.title)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let titleItems = player.seasonSongItems(season)
        let titleFirst = titleItems.first?.item.title ?? ""
        let titleLast = titleItems.last?.item.title ?? ""
        let titleOK = titleFirst == "Apple" && titleLast == "Zebra" && titleItems.count == 6
        player.note("season sort probe title first=" + titleFirst + " last=" + titleLast + " ok=" + String(titleOK))
        print("HARNESS seasonSortProbe: title first=\(titleFirst) last=\(titleLast) ok=\(titleOK), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "249-season-sort-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("249-season-sort-2") { cont.resume() }
        }
        // 还原净零: sort 归 nil → sheet 关 (库/计数零触碰, 行数据走 entry.item)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.setSeasonSongSort(nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.seasonSongSort == nil && player.presentedSheet == nil
        player.note("season sort probe restored restoredOK=" + String(restoredOK))
        print("HARNESS seasonSortProbe: restored sort=\(String(describing: player.seasonSongSort)) restoredOK=\(restoredOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "249-season-sort-restored")
        // 链尾 finishSmoke 已移交 250-queue-move (摘调用不是写注释,
        // fa90ceb 教训: 注释写了移交但代码没摘=抢跑杀链)。
    }

    /// 250-queue-move (feat 250) 尾窗: 249 承接链尾。队列批量移到底部
    /// 净零双拍——206 批量同构走播放序空间: 快照 (harnessSnapshotQueue)
    /// 后 harnessSeedIpadPane 种 5 行免挂流队列 (playing=0), 开队列 sheet,
    /// moveQueueIndicesToEnd{1,3} 相对序整段沉到队尾 (count 仍 5, 行不删,
    /// 撤销 pill 就地武装), 拍1 冻结换序面; 5s 快照窗内先 undoQueueChange
    /// 整段复原再等 ack (过期窗击穿判例), 拍2 冻结复原面; 还原走 harnessRestoreQueue 净零
    /// (52 契约, 不赌 undo 结果)。本体无网络腿 (31/32 免挂流契约)。
    func runQueueMoveProbe() async {
        // Serializes with 249's probe (two-gate handoff): the +3s dispatch
        // fires while 249 still holds its ack, so this probe gates on 249's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS queueMoveProbe probe: waiting for 249 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("249-season-sort-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 队列 sheet 先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isQueuePresented = false
        // 随机态残留防御 (264 同款): isShuffle 跨窗/跨 launch 持久, 前面
        // shuffle 种子窗的 harnessRestoreQueue 不清它——50205936107 实测
        // 250 跑在 shuffle-ON 下, plan 在 shuffledOrder 空间折叠出 [0,2,4,3,1]。
        // 先条件拨关 (清残留而非造残留), 再快照。
        if player.isShuffle { player.toggleShuffle() }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preState = player.harnessSnapshotQueue()
        print("HARNESS queueMoveProbe probe: snapshot rows=\(player.queue.count) index=\(player.queueIndex), seeding 5-row pane queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // 种序投影锚: 各行 cid 互异 (harnessSeedIpadPane cid=base+i), 把活
        // 队列投影回种子下标空间——queuePlaybackOrder 在非随机态恒返
        // identity (死读面, 数组重排读不出), 必须走 cid 投影。
        let seededCids = player.queue.map(\.cid)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 批量移到底部 {1,3}: 相对序整段沉尾, 行数不变。
        player.moveQueueRows([player.queueRowIDs[1], player.queueRowIDs[3]], to: .end)
        try? await Task.sleep(nanoseconds: 600_000_000)
        let order1 = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok1 = order1 == [0, 2, 4, 1, 3] && player.queue.count == 5 && player.queueIndex == 0 && player.queueUndoOffer != nil
        print("HARNESS queueMoveProbe probe: moveEnd order=\(order1) expected=[0, 2, 4, 1, 3] count=\(player.queue.count) expected=5 index=\(player.queueIndex) expected=0 armed=\(player.queueUndoOffer != nil) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("queue move probe order=" + order1.map(String.init).joined(separator: ",") + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "250-queue-move")
        // 拍2 撤销必须落在 5s 快照窗内: undoQueueChange 的快照带 5s 过期
        // Task (MusicPlayerModel undoDismissal), waitForAck 往返可能超窗
        // (50205936107 实测 undo=false 即 ack 延迟击穿)——先撤销再等 ack,
        // 两拍语义由 ok 事实承载于 note, 不赌 runner 截图时机。
        let undone = player.undoQueueChange()
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("250-queue-move") { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order2 = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok2 = undone && order2 == [0, 1, 2, 3, 4] && player.queue.count == 5 && player.queueIndex == 0 && player.queueUndoOffer == nil
        print("HARNESS queueMoveProbe probe: undo=\(undone) order=\(order2) expected=[0, 1, 2, 3, 4] count=\(player.queue.count) index=\(player.queueIndex) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("queue move probe undo order=" + order2.map(String.init).joined(separator: ",") + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "250-queue-move-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("250-queue-move-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → harnessRestoreQueue 写回预态 (52 契约)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queueMoveProbe probe: restored rows=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1) index=\(player.queueIndex) expected=\(preState.index)"); fflush(stdout)
        player.note("queue move probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "250-queue-move-restored")
        // 链尾 finishSmoke 已移交 251-playlist-undo (摘调用不是写注释,
        // fa90ceb 教训: 注释写了移交但代码没摘=抢跑杀链)。
    }

    /// 251-playlist-undo (feat 251) 尾窗: 250 承接链尾。歌单移除撤销 pill
    /// 净零双拍——245 种子法: harnessSeedLikedQueue 种 3 行真 cid 免挂流
    /// 队列, saveQueueAsPlaylist 把队列本尊存成"移除撤销演练"歌单 (行
    /// bvid 免挂流契约), 呈现详情 sheet 后 removePlaylistTracks 前两行
    /// (走与行内滑删/批量移除同一入口, 撤销 pill 就地武装, 后序门
    /// playlistUndoEligible 留原行 store 3→1), 拍1 冻结 pill 武装面;
    /// ack 后 undoPlaylistChange 整段插回原位 (原序原数), 拍2 冻结复原
    /// 面; 还原净零 (删演练歌单+队列快照回写)。本体无网络腿。
    func runPlaylistUndoProbe() async {
        // Serializes with 250's probe (two-gate handoff): the +3s dispatch
        // fires while 250 still holds its ack, so this probe gates on 250's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS playlistUndoProbe probe: waiting for 250 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("250-queue-move-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let preRows = player.queue
        let preIndex = player.queueIndex
        print("HARNESS playlistUndoProbe probe: snapshot rows=\(preRows.count) index=\(preIndex), seeding"); fflush(stdout)
        // 种子: 3 行真 cid 免挂流队列 → 队列本尊存成歌单 (60 种子法)。
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seedName = "移除撤销演练"
        player.harnessPlaylistDetailName = seedName
        _ = player.saveQueueAsPlaylist(named: seedName)
        let before = player.playlistTracks(name: seedName).map(\.mediaID)
        player.note("playlist undo probe seeded rows=" + String(before.count))
        print("HARNESS playlistUndoProbe: seeded rows=\(before.count), presenting detail"); fflush(stdout)
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 移除前 2 行: 与行内滑删同一 removePlaylistTracks 入口 (pill
        // 就地武装, undo 走 undo.rows 整段插回)。
        let removed = Set(player.playlistTracks(name: seedName).prefix(2).map(\.bvid))
        let count = player.removePlaylistTracks(name: seedName, ids: removed)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let live1 = player.playlistTracks(name: seedName).map(\.mediaID)
        let ok1 = count == 2 && live1 == Array(before.suffix(1)) && player.playlistUndoOffer(for: seedName) != nil
        print("HARNESS playlistUndoProbe probe: removed=\(count) expected=2 live=\(live1.count) expected=1 armed=\(player.playlistUndoOffer(for: seedName) != nil) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("playlist undo probe removed=" + String(count) + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "251-playlist-undo")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("251-playlist-undo") { cont.resume() }
        }
        // 拍2: 撤销走与 pill 同一 undoPlaylistChange——undo.rows 整段插回
        // 原位 (原序原数), pill 退役。
        let undone = player.undoPlaylistChange(in: seedName)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let live2 = player.playlistTracks(name: seedName).map(\.mediaID)
        let ok2 = undone && live2 == before && player.playlistUndoOffer(for: seedName) == nil
        print("HARNESS playlistUndoProbe probe: undo=\(undone) rows=\(live2.count) expected=\(before.count) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("playlist undo probe undo=" + String(undone) + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "251-playlist-undo-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("251-playlist-undo-2") { cont.resume() }
        }
        // 还原净零: 关呈现 → 删演练歌单 → 队列快照回写 (52 契约)。
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.deletePlaylist(seedName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: nil)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS playlistUndoProbe probe: restored playlistExists=\(player.playlistTracks(name: seedName).count == 0) rows=\(player.queue.count) expected=\(preRows.count)"); fflush(stdout)
        player.note("playlist undo probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "251-playlist-undo-restored")
        // 链尾 finishSmoke 移交: 单点兜底铁律, 251 移交入 252-signout
        // probe 自身完成路径 (105+ 次教训: 只摘调用不写注释)。
    }

    /// 252-signout: 退出登录净零双拍——251 移交链尾后的免挂流账号页窗。
    /// harnessSignInCredentials 回种凭据 (非空 save 顺带证清旗路径) →
    /// 开账号页拍凭据行+退出按钮 (拍1, 行可见性只挂本地 hasCredential
    /// 读腿, 不赌 nav 网络腿); ack 后 signOutBiliCredentials 清两键+
    /// 落旗, 收页再开页让 .task refresh 重读翻面拍未登录形状 (拍2, 退出
    /// 按钮消失); 还原净零 (键归 absent+旗清, 回 -autoSmoke 车道无凭据
    /// 无旗的出厂形状)。门走 251 restored marker, finishSmoke 单点兜底
    /// 随本 probe 完成路径。
    func runSignOutProbe() async {
        // 链门: 251 的 restored marker (双门分离契约)。
        print("HARNESS signOutProbe: waiting for 251 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("251-playlist-undo-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 账号页呈现旗跨 launch 不持久; 凭据/旗若跨 launch 残留,
        // 拍1 回种本身幂等覆盖 (非空 save 同时清旗), 还原段收尾归净零。
        if player.isAccountPresented {
            player.isAccountPresented = false
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 拍1: 回种凭据 → 开账号页——refresh() 首读 hasCredential=true,
        // 退出登录按钮就位。
        player.harnessSignInCredentials(sessdata: "harness-signout-sessdata", jct: "harness-signout-jct")
        player.isAccountPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("sign out probe seeded hasCredential=\(BiliSessdataKey.value() != nil) signedOut=\(BiliCredentialsSignOut.isSignedOut()) expected=true/false")
        TestHarness.writeMarker(mode: "smoke", name: "252-signout")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("252-signout") { cont.resume() }
        }
        // 拍2: 退出登录走与 alert 确认同一 signOutBiliCredentials——清两键
        // +落旗; 收页再开页, .task refresh 重读 hasCredential=false 翻面。
        player.signOutBiliCredentials()
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.isAccountPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.isAccountPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("sign out probe cleared hasCredential=\(BiliSessdataKey.value() != nil) signedOut=\(BiliCredentialsSignOut.isSignedOut()) expected=false/true")
        TestHarness.writeMarker(mode: "smoke", name: "252-signout-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("252-signout-2") { cont.resume() }
        }
        // 还原净零: 收账号页 sheet → 键归 absent+旗清 (空 save 不清旗,
        // 必须走 harnessClearBiliCredentials)。
        player.isAccountPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessClearBiliCredentials()
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS signOutProbe probe: restored hasCredential=\(BiliSessdataKey.value() != nil) signedOut=\(BiliCredentialsSignOut.isSignedOut()) expected=false/false"); fflush(stdout)
        player.note("sign out probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "252-signout-restored")
        // 链尾 finishSmoke 移交: 单点兜底铁律, 252 移交入 253-mixrefresh
        // probe 自身完成路径。
    }


    /// 253-mixrefresh (feat 253 换一批): 主屏两张混播卡 (每日混合/超级混合)
    /// 的换一批按钮把两条死模型路径 reshuffleDailyMix/rerollSupermix 接上
    /// UI, 附带 youtubemusic.open 快捷动作路由补面。等 252 的 restored
    /// marker (双门深锚), 种子复用 25 窗 supermix 法 (点赞+计数两镜像,
    /// 曲库 fixture 供 catalogBvids), 拍前/拍后双池计数与 roll 计数器
    /// 1/1 bump——序变是数据依存概率面, note 只报事实不 precondition。
    /// 拍1 关 player cover 回 home tab 冻结两卡换一批按钮就位; 拍2
    /// QuickActionRoute.route("youtubemusic.open") 前台化正在播放 cover。
    /// 还原净零: open 旗归 false、tally store 回快照、镜像走
    /// harnessRestoreSupermix (双 roll 计数器归零, 内存态跨 launch 自灭)。
    /// 链尾: finishSmoke 由 252 移交入本 probe。
    func runMixRefreshProbe() async {
        print("HARNESS mixRefreshProbe: waiting for 252 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("252-signout-restored", retries: 7200) { cont.resume() }
        }
        if player.isPlayerPresented {
            player.isPlayerPresented = false
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        let preTab = player.selectedTab
        let likedBvid = player.queue.first?.bvid ?? player.libraryTracks.first?.bvid ?? ""
        guard !likedBvid.isEmpty else {
            print("HARNESS mixRefreshProbe: no seed bvid in queue/library, aborting"); fflush(stdout)
            return
        }
        let wasLiked = player.likedBvids.contains(likedBvid)
        let oldTally = UserDefaults.standard.object(forKey: LocalPlayCounter.storageKey)
        let oldCounts = player.playCounts
        player.harnessSeedSupermix(likedBvid: likedBvid, tallyBvid: likedBvid, tallyCount: 7)
        let preDaily = player.dailyMixBvids
        let preSuper = player.supermixBvids
        player.reshuffleDailyMix()
        player.rerollSupermix()
        let postDaily = player.dailyMixBvids
        let postSuper = player.supermixBvids
        player.note("mix refresh probe seeded daily=\(preDaily.count) super=\(preSuper.count) after=\(postDaily.count)/\(postSuper.count) rolls=\(player.mixReshuffles)/\(player.supermixRolls) dailyMoved=\(preDaily != postDaily) superMoved=\(preSuper != postSuper) expected=1/1 nonempty")
        player.selectedTab = .home
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS mixRefreshProbe: feed up tab=\(player.selectedTab), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "253-mixrefresh")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("253-mixrefresh") { cont.resume() }
        }
        // 拍2: 快捷动作 youtubemusic.open 正在播放 → 前台化 cover 呈现,
        // 截图面 = home tab 上盖着正在播放页 (路由判据挂本地旗不赌呈现腿)。
        QuickActionRoute.route("youtubemusic.open", into: player)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("mix refresh probe quickaction open presented=\(player.isPlayerPresented) expected=true")
        print("HARNESS mixRefreshProbe: open routed presented=\(player.isPlayerPresented), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "253-mixrefresh-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("253-mixrefresh-2") { cont.resume() }
        }
        // 还原净零: open 旗归 false → tally store 先回快照 (store 层),
        // 点赞/计数镜像走 model harness 方法 (双 roll 计数器归零), tab 回
        // 拍前形状。
        player.isPlayerPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        if let oldTally {
            UserDefaults.standard.set(oldTally, forKey: LocalPlayCounter.storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: LocalPlayCounter.storageKey)
        }
        player.harnessRestoreSupermix(likedBvid: likedBvid, wasLiked: wasLiked, mirrorCounts: oldCounts)
        player.selectedTab = preTab
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS mixRefreshProbe: restored rolls=\(player.mixReshuffles)/\(player.supermixRolls) tab=\(player.selectedTab) presented=\(player.isPlayerPresented)"); fflush(stdout)
        player.note("mix refresh probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "253-mixrefresh-restored")
        // 链尾 finishSmoke 移交 254 (单点兜底铁律: 全链只留链尾一处)。
    }

    // 254-play-selected: 多选播放选中的净零探测——253 移交链尾后的双面窗,
    // 种子走 62 真挂载法 (harnessSeedShuffleQueue 种 6 行共享
    // bilibiliSample 真 cid, mount 必成, 走 03-lyrics 已证 resolve 路由):
    // 拍1 曲库 harnessLibrarySelectDrill 进多选, isLibraryPresented 切
    // library tab 冻结勾圈+批量 pills (播放选中住菜单首位); ack 后按 61
    // 同源契约重算前两行 (visibleLibraryIndices 投影 → libraryTracks),
    // playTracks 接管队列判 count=2/index=0/track=首行 (真挂载); 关曲库;
    // 拍2 31 歌单 drill (saveQueueAsPlaylist 收当前 2 行队列) 冻结歌单
    // 多选面同款菜单; 还原净零 (歌单删、双 drill 归 false、tab 回快照、
    // 队列走 harnessRestoreQueue 回 253 形状)。门走 253 restored marker,
    // finishSmoke 单点兜底随本 probe 自身完成路径。本体一次真挂载腿。
    func runPlaySelectedProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("253-mixrefresh-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        let preTab = player.selectedTab
        player.harnessSeedShuffleQueue()
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.harnessLibrarySelectDrill = true
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("play selected probe library drill queue=\(player.queue.count) tab=library")
        print("HARNESS playSelectedProbe: library multiselect up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "254-play-selected")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("254-play-selected") { cont.resume() }
        }
        // 功能腿: 61 同源重算契约——与曲库菜单动作同一投影
        // (visibleLibraryIndices 默认序), 前两行经 playTracks 接管队列
        // (真 cid 挂载), 播放选中即接管非分叉。
        let visible = player.visibleLibraryIndices()
        let batch = visible.prefix(2).map { player.libraryTracks[$0] }
        await player.playTracks(batch)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        player.note("play selected probe batch=\(batch.count) queue=\(player.queue.count)/\(player.queueIndex) track=\(player.track.title) expected=2/2/0/row0")
        print("HARNESS playSelectedProbe: batch=\(batch.count) queue=\(player.queue.count) index=\(player.queueIndex) title=\(player.track.title)"); fflush(stdout)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        // 拍2: 歌单面——当前队列 (2 行) 存为演练歌单, 31 drill 进歌单
        // 多选, 冻结勾圈+批量 pills (播放选中同位住菜单首位)。
        let seedName = "播放选中演练"
        player.harnessPlaylistSelectDrill = true
        player.harnessPlaylistDetailName = seedName
        player.saveQueueAsPlaylist(named: seedName)
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.note("play selected probe playlist rows=\(player.playlistTracks(name: seedName).count) expected=2")
        print("HARNESS playSelectedProbe: playlist multiselect rows=\(player.playlistTracks(name: seedName).count), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "254-play-selected-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("254-play-selected-2") { cont.resume() }
        }
        // 还原净零: 歌单删 (31 同构), 双 drill 归 false, tab 回 253 快照,
        // 队列走 harnessRestoreQueue——播放态随之回免挂流形状。
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.deletePlaylist(seedName)
        player.harnessPlaylistSelectDrill = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessLibrarySelectDrill = false
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        player.isLibraryPresented = preTab == .library
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS playSelectedProbe: restored queue=\(player.queue.count) index=\(player.queueIndex) tab=\(player.selectedTab)"); fflush(stdout)
        player.note("play selected probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "254-play-selected-restored")
        // finishSmoke 移交 255-library-like (链尾单点铁律)。
    }

    // 255-library-like: 曲库多选批量点赞的净零探测——254 移交链尾后的单面
    // 窗, 门走 254-play-selected-restored 双门深锚 (retries 7200)。拍面走
    // 60 drill 同源 (harnessLibrarySelectDrill 预选前两行 + isLibraryPresented
    // 冻结多选面, 点赞住菜单), 断据走 72 同构 only-add 契约: 残留防御先剥
    // 目标行旧赞 → oldLiked 快照 → fire 门 (Menu 无法被 probe 强开, 205/245
    // 同门) 经 LibraryView 消费侧走 likeTrackRows 只加管道 → liked 集合恰 =
    // oldLiked ∪ 目标 bvids; 还原 unlike 新增行+drill 归 false+tab 回快照。
    // 本窗零队列腿 (点赞只写 LocalLikeStore), 队列保持 254 还原后的 253
    // 形状。finishSmoke 单点兜底随本 probe 完成路径。
    func runLibraryLikeProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("254-play-selected-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 (火种跨窗): 链上任何前窗都可能留过 true。
        player.harnessLibraryLikeFire = false
        let preTab = player.selectedTab
        // 61 同源投影: 与曲库 drill 预选的同一 visibleLibraryIndices 默认序。
        let targets = player.visibleLibraryIndices().prefix(2).map { player.libraryTracks[$0] }
        let targetBvids = targets.map(\.bvid)
        guard targetBvids.count == 2, Set(targetBvids).count == 2 else {
            // Parking contract (72 同构): a degenerate catalog still owes
            // the base marker first — the runner screenshots smoke/
            // 255-library-like.png off its ack, and the final audit fails
            // on a never-taken png (run 50365351988: restored-only parking
            // left the base name blocked until done.txt broke the loop) —
            // then the restored marker, and, as chain tail, the finalizer.
            player.harnessLibrarySelectDrill = false
            player.isLibraryPresented = preTab == .library
            player.note("library like probe targets short=\(targetBvids.count)")
            print("HARNESS libraryLikeProbe: targets short=\(targetBvids.count), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "255-library-like")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("255-library-like") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "255-library-like-restored")
            // 链尾 finishSmoke 已移交 256-selection-bar (parking 仍还 restored
            // marker, 由后窗补放行)。
            return
        }
        // 残留防御 (点赞 store 跨 launch, 72 同构): 目标行若已带旧赞先剥
        // 净, 只加断据的方向才确定。剥掉的就是还原态, teardown 不回种。
        for bvid in targetBvids where LocalLikeStore.isLiked(bvid) {
            player.toggleLike(bvid: bvid)
        }
        let oldLiked = Set(LocalLikeStore.liked())
        player.harnessLibrarySelectDrill = true
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("library like probe drill targets=\(targetBvids.joined(separator: ","))")
        print("HARNESS libraryLikeProbe: multiselect up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "255-library-like")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("255-library-like") { cont.resume() }
        }
        // 功能腿: fire 门经 LibraryView 消费侧走点赞按钮同一 only-add 管道
        // (likeTrackRows), 恰加两行——liked 集合 = oldLiked ∪ 目标即证明。
        player.harnessLibraryLikeFire = true
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let addedOnly = Set(LocalLikeStore.liked()) == oldLiked.union(targetBvids)
            && LocalLikeStore.isLiked(targetBvids[0])
            && LocalLikeStore.isLiked(targetBvids[1])
        player.note("library like probe addedOnly=\(addedOnly) count=\(LocalLikeStore.liked().count) old=\(oldLiked.count)")
        print("HARNESS libraryLikeProbe: addedOnly=\(addedOnly) count=\(LocalLikeStore.liked().count) old=\(oldLiked.count)"); fflush(stdout)
        // 还原净零: unlike 两目标行 (每个 toggle 都刷新 likedBvids 镜像),
        // drill 归 false, tab 回快照。队列零腿——保持 254 还原后的形状。
        player.toggleLike(bvid: targetBvids[0])
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.toggleLike(bvid: targetBvids[1])
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.harnessLibrarySelectDrill = false
        player.isLibraryPresented = preTab == .library
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS libraryLikeProbe: restored liked=\(LocalLikeStore.liked().count) old=\(oldLiked.count) tab=\(player.selectedTab)"); fflush(stdout)
        player.note("library like probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "255-library-like-restored")
        // 链尾 finishSmoke: 单点兜底铁律, 255 移交 256-selection-bar。
    }

    // 256-selection-bar: 多选底栏统一的净零探测——UI 三面 (曲库/歌单/队列)
    // 的已选操作从节头/长条搬到 .safeAreaInset(edge: .bottom) 底栏 (HistoryPage
    // 形状: 左已选计数、右全选+批量操作 Menu), 纯呈现改动零数据腿。拍1 走
    // 60 drill 冻结曲库多选面拍底栏; ack 后关曲库再重开 (drill 已归 false,
    // onAppear 不再预选 → 普通面: songControls 回节头、底栏净零) 拍普通面
    // (拍2)。还原 drill 归 false+tab 回快照。门走 255 restored marker,
    // finishSmoke 单点兜底随本 probe 完成路径。本体抽离 body 同悬崖契约。
    func runSelectionBarProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("255-library-like-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 (drill 跨窗): 链上任何前窗都可能留过 true。
        player.harnessLibrarySelectDrill = false
        let preTab = player.selectedTab
        let targets = player.visibleLibraryIndices().prefix(2).map { player.libraryTracks[$0] }
        guard targets.count == 2 else {
            // Parking contract (72 同构): a degenerate catalog still owes
            // the restored marker. Chain-tail finalizer migrated to
            // 257-playlist-sort (摘调用非注释, fa90ceb 教训)。
            player.harnessLibrarySelectDrill = false
            player.isLibraryPresented = preTab == .library
            player.note("selection bar probe targets short=\(targets.count)")
            print("HARNESS selectionBarProbe: targets short=\(targets.count), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "256-selection-bar")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("256-selection-bar") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "256-selection-bar-restored")
            return
        }
        player.harnessLibrarySelectDrill = true
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("selection bar probe multiselect targets=\(targets.map(\.bvid).joined(separator: ","))")
        print("HARNESS selectionBarProbe: multiselect up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "256-selection-bar")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("256-selection-bar") { cont.resume() }
        }
        // 拍2 普通面: 关曲库销 sheet (isSelecting @State 随之重置), 重开时
        // drill 已归 false, onAppear 不预选 → songControls 回节头、底栏净零。
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessLibrarySelectDrill = false
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("selection bar probe normal face restored, drill=false")
        print("HARNESS selectionBarProbe: normal face up, writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "256-selection-bar-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("256-selection-bar-2") { cont.resume() }
        }
        // 还原净零: drill 归 false, tab 回快照。零数据腿——保持 255 还原
        // 后的形状。
        player.isLibraryPresented = preTab == .library
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS selectionBarProbe: restored tab=\(player.selectedTab)"); fflush(stdout)
        player.note("selection bar probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "256-selection-bar-restored")
        // 链尾 finishSmoke 单点兜底已移交 257-playlist-sort (摘调用非注释,
        // fa90ceb 教训; 本 probe 从此是中段链窗)。
    }

    // 257-playlist-sort (feat 257 歌单排序持久化) 尾窗: 256 移交链尾。净零
    // 双拍——合成歌单 probeSortSet (三行标题插入序 zebra/mango/lemon, 标题
    // 序 lemon/mango/zebra 两两不同), 呈现 .playlist sheet 后经
    // setPlaylistSort (.title) 走菜单 Binding 同一真路径; 拍2 关 sheet 重
    // 开 (模拟离开再回来), sortKey 仍 = title 即持久化证据。还原 =
    // harnessClearPlaylistSorts+删歌单+sheet 关, 零队列腿。门走 256
    // restored marker, finishSmoke 单点兜底随本窗完成路径。本体抽离 body
    // 同悬崖契约。
    func runPlaylistSortProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("256-selection-bar-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        player.harnessClearPlaylistSorts()
        let preCount = player.playlists.count
        player.deletePlaylist("probeSortSet")
        let sortItems = [
            BiliSearchItem(bvid: "BV1probeSortZ01", title: "ProbeZebra", author: "probe uploader",
                           durationSeconds: 305, pic: nil, play: 12000),
            BiliSearchItem(bvid: "BV1probeSortM01", title: "ProbeMango", author: "probe uploader",
                           durationSeconds: 642, pic: nil, play: 8000),
            BiliSearchItem(bvid: "BV1probeSortL01", title: "ProbeLemon", author: "probe uploader",
                           durationSeconds: 198, pic: nil, play: 5000),
        ]
        let sortEntries = sortItems.enumerated().map { BiliPlaylistEntry(item: $0.element, cid: UInt64(9201 + $0.offset)) }
        let sortTracks = player.playlistTracks(sortEntries)
        let seeded = player.createPlaylist(named: "probeSortSet", tracks: sortTracks)
        guard seeded == 3 else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            player.harnessClearPlaylistSorts()
            player.deletePlaylist("probeSortSet")
            player.note("playlist sort probe seed short rows=\(seeded)")
            print("HARNESS playlistSortProbe: seed short=\(seeded), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "257-playlist-sort")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("257-playlist-sort") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "257-playlist-sort-restored")
            // 链尾 finishSmoke 已移交后续尾窗: parking 分支不再兜底
            // (摘调用不是写注释, fa90ceb 教训)。
            return
        }
        // 拍1: 排序面——setPlaylistSort 走菜单 Binding 同一真路径, 键
        // custom→title 转折即勾选落盘。
        player.presentedSheet = .playlist("probeSortSet")
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let before = player.playlistSortKey(for: "probeSortSet")
        player.setPlaylistSort(.title, for: "probeSortSet")
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let after = player.playlistSortKey(for: "probeSortSet")
        let pickOK = before == .custom && after == .title
        player.note("playlist sort probe pick before=\(before.rawValue) after=\(after.rawValue) ok=\(pickOK)")
        print("HARNESS playlistSortProbe: pick before=\(before.rawValue) after=\(after.rawValue) ok=\(pickOK), marker 1"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "257-playlist-sort")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("257-playlist-sort") { cont.resume() }
        }
        // 拍2: 持久化证据——关 sheet (离开歌单页) 再重开, sortKey 仍 =
        // title; 视图经 player.playlistSortKey 读侧重渲染, 行序随键走。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.presentedSheet = .playlist("probeSortSet")
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let reopened = player.playlistSortKey(for: "probeSortSet")
        let persistedOK = reopened == .title
        player.note("playlist sort probe reopened key=\(reopened.rawValue) ok=\(persistedOK)")
        print("HARNESS playlistSortProbe: reopened key=\(reopened.rawValue) ok=\(persistedOK), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "257-playlist-sort-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("257-playlist-sort-2") { cont.resume() }
        }
        // 还原净零: 清排序键+删歌单+关 sheet。
        player.harnessClearPlaylistSorts()
        player.deletePlaylist("probeSortSet")
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredKey = player.playlistSortKey(for: "probeSortSet")
        let restoredOK = restoredKey == .custom && player.presentedSheet == nil && player.playlists.count == preCount
        player.note("playlist sort probe restored key=\(restoredKey.rawValue) ok=\(restoredOK)")
        print("HARNESS playlistSortProbe: restored key=\(restoredKey.rawValue) lists=\(player.playlists.count)/\(preCount) ok=\(restoredOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "257-playlist-sort-restored")
        // 链尾 finishSmoke 已移交后续尾窗 (摘调用不是写注释, fa90ceb
        // 教训: 注释写了移交但代码没摘=抢跑杀链)。
    }

    // 259-group-reset: 分组顺序恢复默认的净零探测 (84 模板)。84 的复原面
    // 一直只有 resetPlaylistGroupOrder 的 harness 入口, 本特性把它长成
    // contextMenu 的「恢复默认顺序」用户脸——probe 走 model 同一真路径
    // (movePlaylistGroup 铺自定义序 → resetPlaylistGroupOrder 清回默认),
    // 截图面呈现队列 sheet 底部歌单段分组块回默认排布。还原删两 probe
    // 歌单+队列回快照; 门走 257 restored marker (双门分离), finishSmoke
    // 单点兜底随本窗完成路径 (停车分支同样收链)。
    func runGroupResetProbe() async {
        print("HARNESS groupResetProbe: waiting for 257 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("257-playlist-sort-restored", retries: 7200) { cont.resume() }
        }
        // Residue defense (跨 launch 残留铁律): leftover probe lists would
        // re-enter the legs with orphan bindings, and a crashed run's
        // custom order would pre-arrange the blocks — sweep both.
        let listA = "probe 259 gA"
        let listB = "probe 259 gB"
        for name in [listA, listB] {
            LocalPlaylistStore.delete(name)
            LocalPlaylistGroupStore.unassign(name)
        }
        player.resetPlaylistGroupOrder()
        player.harnessRefreshPlaylists()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seedBvids = player.queue.map({ $0.bvid })
        guard seedBvids.count >= 2 else {
            // Parking contract: restore, write the restored marker, and
            // finish the chain (259 owns the single finalizer now).
            player.note("group reset probe seed short=" + String(seedBvids.count))
            print("HARNESS groupResetProbe: seed short=" + String(seedBvids.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "259-group-reset")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("259-group-reset") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "259-group-reset-restored")
            // finishSmoke 单点兜底已移交 260 (摘调用不是写注释)。
            return
        }
        // One row each through the store the 歌单 section reads; the rows
        // share the seeded queue's real cid even though no mount leg runs
        // here (reset never touches playback, so 免挂流 holds).
        LocalPlaylistStore.create(listA)
        LocalPlaylistStore.append(bvids: [seedBvids[0]], name: listA)
        LocalPlaylistStore.create(listB)
        LocalPlaylistStore.append(bvids: [seedBvids[1]], name: listB)
        let rockGroup = "probe 259 rock"
        let jazzGroup = "probe 259 jazz"
        player.assignPlaylist(listA, to: rockGroup)
        player.assignPlaylist(listB, to: jazzGroup)
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // Present the queue sheet and hard-scroll to the bottom: the 歌单
        // section's group blocks are the visual anchor (84 的爬物化契约).
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        // 拍1: 铺自定义序——rock 上移一位, playlistGroupOrder 落出全量数组
        // (持久化键非空正是「恢复默认顺序」行出现的门)。
        player.movePlaylistGroup(rockGroup, up: true)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let orderCustom = player.playlistGroupOrder
        let customOK = !orderCustom.isEmpty
        player.note("group reset probe custom order=\(orderCustom.joined(separator: ",")) ok=\(customOK)")
        print("HARNESS groupResetProbe: custom order=\(orderCustom.joined(separator: ",")) ok=\(customOK), marker 1"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "259-group-reset")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("259-group-reset") { cont.resume() }
        }
        // 拍2: 恢复默认——同一 model 真路径清回空序, 分组块回码点默认排布。
        player.resetPlaylistGroupOrder()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let resetOK = player.playlistGroupOrder.isEmpty
        player.note("group reset probe reset ok=\(resetOK)")
        print("HARNESS groupResetProbe: reset ok=\(resetOK), marker 2"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.scrollFirstListToBottom { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "259-group-reset-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("259-group-reset-2") { cont.resume() }
        }
        // Teardown: drop the sheet, remove the probe lists (their group
        // bindings die with them), the order is already default, hand the
        // queue back to exactly what 258's window left behind.
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        LocalPlaylistStore.delete(listA)
        LocalPlaylistStore.delete(listB)
        player.harnessRefreshPlaylists()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsClean = !player.playlists.contains(where: { $0.name == listA || $0.name == listB })
        let bindingsClean = LocalPlaylistGroupStore.group(for: listA) == nil
            && LocalPlaylistGroupStore.group(for: listB) == nil
        let orderClean = player.playlistGroupOrder.isEmpty
        player.note("group reset probe teardown lists=\(listsClean) bindings=\(bindingsClean) order=\(orderClean)")
        print("HARNESS groupResetProbe: teardown lists=\(listsClean) bindings=\(bindingsClean) order=\(orderClean)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "259-group-reset-restored")
        // finishSmoke 单点兜底已移交 260 (摘调用不是写注释)。
    }

    // 260-append-dup: 加歌重复反馈的净零探测。append 的重复计数住在 model
    // 真路径 (appendToQueue 插队前先算 overlap, 文案由 PlaybackState.appendToast
    // 拼装), 本窗把两条确认拍进截图面: 拍1 普通追加队列前两行 (全已存在) →
    // 「已把 2 首加入队列(全部已在队列)」, 拍2 play-next 追加同两行 →
    // 「接下来播放 2 首(全部已在队列)」。种子走 harnessSeedLikedQueue 免挂流,
    // 追加行直接复用队列前两行 (真实种子行零合成); toast 2s 自灭, 判据挂
    // note 链的 appendToast 字符串, 落 marker 前重刷一次展示窗口给截图腿。
    // 还原 = 队列回快照 (零存储残留); 门走 259 restored marker (双门分离),
    // finishSmoke 单点兜底随本窗完成路径 (停车分支同样收链)。
    func runAppendDupProbe() async {
        print("HARNESS appendDupProbe: waiting for 259 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("259-group-reset-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let dupRows = Array(player.queue.prefix(2))
        guard dupRows.count >= 2 else {
            // Parking contract: restore and write the restored marker only —
            // finishSmoke ownership already moved to 261 (摘调用不是写注释);
            // the marker still lands because 261's deep anchor gates on it.
            player.note("append dup probe seed short=" + String(dupRows.count))
            print("HARNESS appendDupProbe: seed short=" + String(dupRows.count) + ", parking chain"); fflush(stdout)
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "260-append-dup")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("260-append-dup") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "260-append-dup-restored")
            return
        }
        // 拍1: 普通追加——两行都已在队列, 计数面长出「全部已在队列」尾巴。
        player.appendToQueue(dupRows)
        try? await Task.sleep(nanoseconds: 600_000_000)
        let toast1 = player.appendToast ?? "nil"
        player.note("append dup probe toast1=\(toast1)")
        print("HARNESS appendDupProbe: toast1=\(toast1), marker 1"); fflush(stdout)
        player.showAppendToast(toast1 == "nil" ? "已把 2 首加入队列" : toast1)
        TestHarness.writeMarker(mode: "smoke", name: "260-append-dup")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("260-append-dup") { cont.resume() }
        }
        // 拍2: play-next 追加——同两行换「接下来播放」前缀, 尾巴同长。
        player.appendToQueue(dupRows, next: true)
        try? await Task.sleep(nanoseconds: 600_000_000)
        let toast2 = player.appendToast ?? "nil"
        player.note("append dup probe toast2=\(toast2)")
        print("HARNESS appendDupProbe: toast2=\(toast2), marker 2"); fflush(stdout)
        player.showAppendToast(toast2 == "nil" ? "接下来播放 2 首" : toast2)
        TestHarness.writeMarker(mode: "smoke", name: "260-append-dup-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("260-append-dup-2") { cont.resume() }
        }
        // Teardown: the queue goes back to exactly what 259's window left
        // behind; no stores were touched, so the restored marker is the
        // only residue this window leaves.
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queue.count == preRows.count
        player.note("append dup probe restored ok=\(restoredOK)")
        print("HARNESS appendDupProbe: restored ok=\(restoredOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "260-append-dup-restored")
        // 链尾移交 261: finishSmoke 单点兜底由 261-radio-source 承接,
        // 本窗只负责把 restored marker 交出去 (摘调用不是写注释)。
    }

    // 261-radio-source: 接续播放来源行的净零探测。caption 拼装住在
    // PlaybackState.radioSourceCaption 纯函数, UI 侧 radio 行读
    // player.radioSeedTitle; 本窗把两态拍进 playerLinkRows 宿主面: 拍1
    // 种来源标题「晴天」→「接续播放中 · 晴天」, 拍2 清回 nil → 裸
    // 「接续播放中」(261 前的旧形状)。种子走 harnessSeedRadioSource
    // 免挂流 (只写 model 内存, LocalRadioStore 来源键全程不碰——
    // CI store 本来就是空集, 还原零存储残留); radio 行在折叠态
    // DisclosureGroup 里, 判据挂 note 链 caption 字符串 (200 先例:
    // 内容不必像素可见), harnessExpandTrackDetails(true) 展开面顺带给
    // 截图腿。门走 260 restored marker (双门分离); finishSmoke 单点
    // 兜底由本窗完成路径承接 (260 移交)。
    func runRadioSourceProbe() async {
        print("HARNESS radioSourceProbe: waiting for 260 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("260-append-dup-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 拍1: 种来源标题——caption 长出「 · 晴天」尾巴。
        player.harnessSeedRadioSource(seedTitle: "晴天")
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessShowSampleHead()
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.isPlayerPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        // showsTrackDetails 是 View 侧 @State, harnessExpandTrackDetails
        // 住在 MusicHomeView 本体 (261 首拍即败实证: player. 前缀错域)。
        harnessExpandTrackDetails(true)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let cap1 = PlaybackState.radioSourceCaption(seedTitle: player.radioSeedTitle) ?? "nil"
        player.note("radio source probe caption1=\(cap1)")
        print("HARNESS radioSourceProbe: caption1=\(cap1), marker 1"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "261-radio-source")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("261-radio-source") { cont.resume() }
        }
        // 拍2: 清回 nil——caption 退回裸句。
        player.harnessSeedRadioSource(seedTitle: nil)
        try? await Task.sleep(nanoseconds: 600_000_000)
        let cap2 = PlaybackState.radioSourceCaption(seedTitle: player.radioSeedTitle) ?? "nil"
        player.note("radio source probe caption2=\(cap2)")
        print("HARNESS radioSourceProbe: caption2=\(cap2), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "261-radio-source-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("261-radio-source-2") { cont.resume() }
        }
        // Teardown: radio 态与队列各回各的快照; store 键全程未碰,
        // restored marker 是本窗唯一残留。
        harnessExpandTrackDetails(false)
        player.isPlayerPresented = false
        player.harnessRestoreRadioSource()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.radioSeedTitle == nil && player.queue.count == preRows.count
        player.note("radio source probe restored ok=\(restoredOK)")
        print("HARNESS radioSourceProbe: restored ok=\(restoredOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "261-radio-source-restored")
        // 链尾移交 262: finishSmoke 单点兜底由 262-queue-origin 承接
        // (摘调用不是写注释)。
    }


    // 262-queue-origin: 队列来源行的净零探测 (261 同构家族)。caption
    // 拼装住在 PlaybackState.queueOriginCaption 纯函数, UI 侧队列头
    // 读 player.queueOrigin; 本窗把两态拍进 player sheet 面: 拍1
    // 种来源「深夜歌单」→「来自 深夜歌单」, 拍2 清回 nil → 行消失
    // (262 前的旧形状)。种子走 harnessSeedQueueOrigin 免挂流 (只写
    // model 内存, LocalQueueStore 持久键全程不碰——CI store 本来就
    // 是空集, 还原零存储残留); 判据挂 note 链 caption 字符串 (200
    // 先例: 内容不必像素可见)。门走 261 restored marker (双门分离);
    // finishSmoke 单点兜底由本窗完成路径承接 (261 移交)。
    func runQueueOriginProbe() async {
        print("HARNESS queueOriginProbe: waiting for 261 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("261-radio-source-restored", retries: 7200) { cont.resume() }
        }
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        // 拍1: 种来源——caption 长出「来自 深夜歌单」。
        player.harnessSeedQueueOrigin(origin: "深夜歌单")
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessShowSampleHead()
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.isPlayerPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        let cap1 = PlaybackState.queueOriginCaption(origin: player.queueOrigin) ?? "nil"
        player.note("queue origin probe caption1=\(cap1)")
        print("HARNESS queueOriginProbe: caption1=\(cap1), marker 1"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "262-queue-origin")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("262-queue-origin") { cont.resume() }
        }
        // 拍2: 清回 nil——caption 行消失。
        player.harnessSeedQueueOrigin(origin: nil)
        try? await Task.sleep(nanoseconds: 600_000_000)
        let cap2 = PlaybackState.queueOriginCaption(origin: player.queueOrigin) ?? "nil"
        player.note("queue origin probe caption2=\(cap2)")
        print("HARNESS queueOriginProbe: caption2=\(cap2), marker 2"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "262-queue-origin-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("262-queue-origin-2") { cont.resume() }
        }
        // Teardown: origin 与队列各回各的快照; store 键全程未碰,
        // restored marker 是本窗唯一残留。
        player.harnessRestoreQueueOrigin()
        player.isPlayerPresented = false
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.queueOrigin == nil && player.queue.count == preRows.count
        player.note("queue origin probe restored ok=\(restoredOK)")
        print("HARNESS queueOriginProbe: restored ok=\(restoredOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "262-queue-origin-restored")
        // 链尾移交 263: finishSmoke 单点兜底由 263-queue-top 承接
        // (摘调用不是写注释)。
    }

    /// 264-queue-shuffle (feat 264) 尾窗: 263 承接链尾。队列头随机播放
    /// 切换净零双拍——播放页 shuffle 钮走同一 toggleShuffle 真路径, 队列
    /// sheet 头长出图标钮+165 副行徽记尾缀「 · 随机播放中」。快照
    /// (harnessSnapshotQueue) 后 harnessSeedIpadPane 种 5 行免挂流队列
    /// (playing=0), 开队列 sheet; 残留防御: isShuffle 挂
    /// LocalPlaybackModeStore 跨 launch 持久, 种子前条件拨关。拍1 开随机:
    /// 不钉精确洗牌序 (1/24 与恒等序重合的反例陷阱), 钉 order[0]==0
    /// (makeShuffleOrder 把在播行钉在队首)+行数 5+集合等于{0..4}+徽记
    /// 尾缀在场; ack 后拍2 关随机: shuffledOrder 归 nil, 恒等序逐位复原
    /// [0,1,2,3,4]+徽记消散; 还原净零: 强制 isShuffle=false (清残留而非
    /// 造残留)+关 sheet+harnessRestoreQueue 写回预态 (52 契约)。本体无
    /// 网络腿 (31/32 免挂流契约)。
    func runQueueShuffleProbe() async {
        // Serializes with 263's probe (two-gate handoff): the +3s dispatch
        // fires while 263 still holds its ack, so this probe gates on 263's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS queueShuffleProbe probe: waiting for 263 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("263-queue-top-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 随机态跨 launch 持久 (LocalPlaybackModeStore), 先条件
        // 拨关; 队列 sheet 先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.isShuffle { player.toggleShuffle() }
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preState = player.harnessSnapshotQueue()
        print("HARNESS queueShuffleProbe probe: snapshot rows=\(player.queue.count) index=\(player.queueIndex) shuffle=\(player.isShuffle), seeding 5-row pane queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 开随机——走与播放页按钮同一 toggleShuffle 真路径。
        if !player.isShuffle { player.toggleShuffle() }
        try? await Task.sleep(nanoseconds: 600_000_000)
        let order1 = player.queuePlaybackOrder
        let summary1 = PlaybackState.queueDurationSummary(
            order: order1,
            durations: player.queue.map(\.duration),
            currentIndex: player.queueIndex)
        let label1 = PlaybackState.queueDurationLabel(
            count: player.queue.count,
            total: summary1.total,
            remaining: summary1.remaining,
            isShuffle: player.isShuffle)
        let ok1 = player.isShuffle && order1.count == 5 && order1.first == 0 && Set(order1) == Set([0, 1, 2, 3, 4]) && label1.contains("随机播放中")
        print("HARNESS queueShuffleProbe probe: on count=\(order1.count) first=\(order1.first ?? -1) set=\(Set(order1) == Set([0, 1, 2, 3, 4])) label=\(label1) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("queue shuffle probe on count=\(order1.count) first=\(order1.first ?? -1) label=\(label1) ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "264-queue-shuffle")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("264-queue-shuffle") { cont.resume() }
        }
        // 拍2: 关随机——shuffledOrder 归 nil, 恒等序逐位复原。
        if player.isShuffle { player.toggleShuffle() }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order2 = player.queuePlaybackOrder
        let summary2 = PlaybackState.queueDurationSummary(
            order: order2,
            durations: player.queue.map(\.duration),
            currentIndex: player.queueIndex)
        let label2 = PlaybackState.queueDurationLabel(
            count: player.queue.count,
            total: summary2.total,
            remaining: summary2.remaining,
            isShuffle: player.isShuffle)
        let ok2 = !player.isShuffle && order2 == [0, 1, 2, 3, 4] && !label2.contains("随机播放中")
        print("HARNESS queueShuffleProbe probe: off order=\(order2) expected=[0, 1, 2, 3, 4] label=\(label2) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("queue shuffle probe off order=" + order2.map(String.init).joined(separator: ",") + " label=" + label2 + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "264-queue-shuffle-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("264-queue-shuffle-2") { cont.resume() }
        }
        // 还原净零: 强制随机关 (清残留而非造残留) → 关 sheet →
        // harnessRestoreQueue 写回预态 (52 契约)。
        if player.isShuffle { player.toggleShuffle() }
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queueShuffleProbe probe: restored rows=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1) index=\(player.queueIndex) expected=\(preState.index) shuffle=\(player.isShuffle) expected=false"); fflush(stdout)
        player.note("queue shuffle probe restored shuffle=" + String(player.isShuffle))
        TestHarness.writeMarker(mode: "smoke", name: "264-queue-shuffle-restored")
    }

    /// 265-volume-mute (feat 265 静音 toggle) 尾窗: 264 承接链尾。音量行
    /// 左图标 Button 净零双拍——残留防御: isMuted 跨 launch 持久
    /// (LocalVolumeStore.mutedKey), 种子前条件拨关; volume 快照预值后设
    /// 已知 0.75 (二进制精确, 浮点相等比较无 0.6 十进制不精确风险)。
    /// 拍1 开静音: toggleMute 真路径, 判 isMuted==true+volume 恒等 0.75
    /// (引擎 choke 乘零不写 volume——滑条值与 lastNonZeroVolume 永不被
    /// 静音销毁, 本特性核心契约)+字形 speaker.slash.fill; ack 后拍2 关
    /// 静音: volume 恒等复原+字形 speaker.wave.3.fill; 还原净零: 强制
    /// 拨关+volume 写回预值 (didSet 持久化+sync)。判据挂 note 链
    /// (200 先例: 内容不必像素可见)。本体无网络腿无呈现面 (31/32 免挂
    /// 流契约)。
    func runVolumeMuteProbe() async {
        // Serializes with 264's probe (two-gate handoff): the +3s dispatch
        // fires while 264 still holds its ack, so this probe gates on 264's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS volumeMuteProbe probe: waiting for 264 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("264-queue-shuffle-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: isMuted 跨 launch 持久 (LocalVolumeStore.mutedKey),
        // 先条件拨关再快照预值 (防御可能写 volume 恢复 lastNonZero, 快照
        // 在防御后保证预值可信); 已知量 0.75 二进制精确。
        if player.isMuted { player.toggleMute() }
        let preVolume = player.volume
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS volumeMuteProbe probe: snapshot volume=\(preVolume) muted=\(player.isMuted), seeding known 0.75"); fflush(stdout)
        player.volume = 0.75
        try? await Task.sleep(nanoseconds: 800_000_000)
        // 拍1: 开静音——走与音量行按钮同一 toggleMute 真路径。
        if !player.isMuted { player.toggleMute() }
        try? await Task.sleep(nanoseconds: 600_000_000)
        let glyph1 = PlaybackState.volumeGlyph(volume: player.volume, isMuted: player.isMuted)
        let ok1 = player.isMuted && player.volume == 0.75 && glyph1 == "speaker.slash.fill"
        print("HARNESS volumeMuteProbe probe: on volume=\(player.volume) muted=\(player.isMuted) glyph=\(glyph1) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("volume mute probe on volume=" + String(player.volume) + " glyph=" + glyph1 + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "265-volume-mute")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("265-volume-mute") { cont.resume() }
        }
        // 拍2: 关静音——volume 恒等复原 (didSet 无写入, sync 重放), 字形
        // 回满量程波纹 (0.75 > 0.67 门)。
        if player.isMuted { player.toggleMute() }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let glyph2 = PlaybackState.volumeGlyph(volume: player.volume, isMuted: player.isMuted)
        let ok2 = !player.isMuted && player.volume == 0.75 && glyph2 == "speaker.wave.3.fill"
        print("HARNESS volumeMuteProbe probe: off volume=\(player.volume) muted=\(player.isMuted) glyph=\(glyph2) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("volume mute probe off volume=" + String(player.volume) + " glyph=" + glyph2 + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "265-volume-mute-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("265-volume-mute-2") { cont.resume() }
        }
        // 还原净零: 强制静音关 (清残留而非造残留) → volume 写回预值
        // (didSet 持久化+sync, 52 契约精神——不赌 toggle 结果)。
        if player.isMuted { player.toggleMute() }
        player.volume = preVolume
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS volumeMuteProbe probe: restored volume=\(player.volume) expected=\(preVolume) muted=\(player.isMuted) expected=false"); fflush(stdout)
        player.note("volume mute probe restored volume=" + String(player.volume) + " muted=" + String(player.isMuted))
        TestHarness.writeMarker(mode: "smoke", name: "265-volume-mute-restored")
        // 链尾移交 266: finishSmoke 单点兜底由 266-queue-played-dim 承
        // 接 (摘调用不是写注释)。
    }

    /// 266-queue-played-dim (feat 266 已播行淡显) 尾窗: 265 承接链尾。
    /// Played rows follow playback order, including when shuffled.
    func runQueuePlayedDimProbe() async {
        // Serializes with 265's probe (two-gate handoff): the +3s dispatch
        // fires while 265 still holds its ack, so this probe gates on 265's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS queuePlayedDimProbe probe: waiting for 265 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("265-volume-mute-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 队列 sheet 先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preState = player.harnessSnapshotQueue()
        print("HARNESS queuePlayedDimProbe probe: snapshot rows=\(player.queue.count) index=\(player.queueIndex), seeding pane queue cursor=2"); fflush(stdout)
        player.harnessSeedIpadPane(playingIndex: 2)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 已播面成立——0/1 行严格小于游标 2 淡显, 在播行 2 与接续
        // 行 3/4 不淡显。
        let played1 = player.playbackOrder.played
        let ok1 = player.queue.count == 5 && player.queueIndex == 2
            && played1 == player.queuePlaybackOrder.prefix(while: { $0 != 2 })
        print("HARNESS queuePlayedDimProbe probe: on count=\(player.queue.count) index=\(player.queueIndex) played=\(played1) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("queue played dim probe on index=" + String(player.queueIndex) + " played=" + played1.map(String.init).joined(separator: ",") + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "266-queue-played-dim")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("266-queue-played-dim") { cont.resume() }
        }
        // 拍2: 游标回 0——已播集合清空, 全行不淡显。harnessRestoreQueue
        // 注入换游标 (不走 play 真路径免网络腿, 52 注入契约同源)。
        player.harnessRestoreQueue(
            storedRows: player.queue,
            storedIndex: 0,
            storedTrack: player.queue.first)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let played2 = player.playbackOrder.played
        let ok2 = player.queue.count == 5 && player.queueIndex == 0 && played2.isEmpty
        print("HARNESS queuePlayedDimProbe probe: cursor0 index=\(player.queueIndex) played=\(played2) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("queue played dim probe cursor0 index=" + String(player.queueIndex) + " played=" + played2.map(String.init).joined(separator: ",") + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "266-queue-played-dim-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("266-queue-played-dim-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → harnessRestoreQueue 写回预态 (52 契约)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queuePlayedDimProbe probe: restored rows=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1) index=\(player.queueIndex) expected=\(preState.index)"); fflush(stdout)
        player.note("queue played dim probe restored rows=" + String(player.queue.count) + " index=" + String(player.queueIndex))
        TestHarness.writeMarker(mode: "smoke", name: "266-queue-played-dim-restored")
        // 链尾移交 267: finishSmoke 单点兜底由 267-related-shelf 承接
        // (摘调用不是写注释)。
    }

    /// Capture the queue tail and its recommendations without issuing a live playback request.
    func runRelatedShelfProbe() async {
        // Serializes with 266's probe (two-gate handoff): the +3s dispatch
        // fires while 266 still holds its ack, so this probe gates on 266's
        // restored marker — ack would resume both windows at the same
        // instant (cross-probe race, CI 47941000118).
        print("HARNESS relatedShelfProbe probe: waiting for 266 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("266-queue-played-dim-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: sheet 栈跨窗残留先归零再开拍。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 注入面: target 钉在队尾 bvid——loadPlayerRelated 撞 target 命中即
        // 短路才不撕注入 (网络腿禁令); 曲无 bvid 时首门早退。
        let snapshot = player.harnessSnapshotQueue()
        player.harnessRestoreQueue(storedRows: [DemoTrack.bilibiliSample], storedIndex: 0,
                                   storedTrack: DemoTrack.bilibiliSample)
        let originalRepeat = player.repeatMode
        player.repeatMode = .off
        let seedBvid = player.relatedSeed?.bvid ?? player.track.bvid
        let injected: [BiliRelatedRow] = [
            BiliRelatedRow(item: BiliSearchItem(bvid: "BVrel0", title: "海岸线", author: "测试歌手 A",
                                                durationSeconds: 60, pic: nil, play: 0), cid: 999921),
            BiliRelatedRow(item: BiliSearchItem(bvid: "BVrel1", title: "午后电台", author: "测试歌手 B",
                                                durationSeconds: 60, pic: nil, play: 0), cid: 999922),
            BiliRelatedRow(item: BiliSearchItem(bvid: "BVrel2", title: "城市晚风", author: "测试歌手 C",
                                                durationSeconds: 60, pic: nil, play: 0), cid: 999923),
        ]
        player.harnessSetPlayerRelated(injected, for: seedBvid)
        player.presentedSheet = .queue
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 注入面成立——3 行进 shelf, 注入没被 loadPlayerRelated 撕掉
        // (短路面即 .task 消费注入的真实接线证据)。
        let bvids1 = player.playerRelatedRows?.map { $0.item.bvid } ?? []
        let ok1 = bvids1 == ["BVrel0", "BVrel1", "BVrel2"]
        print("HARNESS relatedShelfProbe probe: shelf rows=\(bvids1) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("related shelf probe rows=" + String(player.playerRelatedRows?.count ?? 0) + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "267-related-shelf")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("267-related-shelf") { cont.resume() }
        }
        // 拍2: 清注入判空态兜底面——rows 空时显示重试。
        player.harnessSetPlayerRelated([], for: seedBvid)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let ok2 = player.playerRelatedRows?.isEmpty == true
        print("HARNESS relatedShelfProbe probe: empty rows=\(player.playerRelatedRows?.count ?? 0) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("related shelf probe empty rows=" + String(player.playerRelatedRows?.count ?? 0) + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "267-related-shelf-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("267-related-shelf-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → 注入归默认 (rows=[] target="", 52 契约)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessSetPlayerRelated([], for: "")
        player.repeatMode = originalRepeat
        player.harnessRestoreQueue(storedRows: snapshot.rows, storedIndex: snapshot.index, storedTrack: snapshot.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS relatedShelfProbe probe: restored rows=\(player.playerRelatedRows?.count ?? 0) expected=0"); fflush(stdout)
        player.note("related shelf probe restored rows=" + String(player.playerRelatedRows?.count ?? 0))
        TestHarness.writeMarker(mode: "smoke", name: "267-related-shelf-restored")
    }

    /// 268-queue-add (feat 268 曲库加歌到队列) 尾窗: 267 承接链尾。
    /// 免挂流注入窗 (31/32 契约): harnessSeedQueueAddFixture 种 5 行队列
    /// (游标 0) + 曲库尾挂 fixture 行 (title "fixture track", bvid/cid
    /// 独立于队列行), harnessOpenAddQueue(query: "fixture") 把队列 sheet
    /// 开进搜索态。拍1 走钉测真路径判候选恰 fixture 一行 (队列 5 拷贝被
    /// mediaID 剔) → 268-queue-add; waitForAck 后拍2 addRow 同真路径
    /// appendToQueue 接行, 判 count 6 + 候选清空 → 268-queue-add-2; 还原
    /// 净零=关 sheet+filter 旗归默认+harnessRestoreQueue 回写快照 (52 契
    /// 约) → 268-queue-add-restored, finishSmoke 单点兜底随本窗 (267 移交)。
    func runQueueAddProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("267-related-shelf-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 267 已还原关 sheet, 呈现前条件归零。
        if player.presentedSheet != nil { player.presentedSheet = nil }
        try? await Task.sleep(nanoseconds: 600_000_000)
        let preState = player.harnessSnapshotQueue()
        player.harnessSeedQueueAddFixture()
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessOpenAddQueue(query: "fixture")
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        // 拍1: 注入面成立——候选恰 fixture 一行 (钉测真路径)。
        let cands1 = PlaybackState.queueLibraryAddCandidates(
            library: player.libraryTracks, queue: player.queue, query: "fixture")
        let ok1 = cands1 == [5] && player.queue.count == 5
            && player.libraryTracks[5].bvid == "BV1FT30QFix0"
        print("HARNESS queueAddProbe probe: cands=\(cands1) queue=\(player.queue.count) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("queue add probe cands=" + String(cands1.count) + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "268-queue-add")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("268-queue-add") { cont.resume() }
        }
        // 拍2: addRow 同真路径 appendToQueue 接行 (bounds guard 防越界)。
        if let idx = cands1.first, idx < player.libraryTracks.count {
            player.appendToQueue([player.libraryTracks[idx]])
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cands2 = PlaybackState.queueLibraryAddCandidates(
            library: player.libraryTracks, queue: player.queue, query: "fixture")
        let ok2 = player.queue.count == 6 && cands2.isEmpty
        print("HARNESS queueAddProbe probe: queue=\(player.queue.count) cands=\(cands2.count) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("queue add probe queue=" + String(player.queue.count) + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "268-queue-add-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("268-queue-add-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → filter 旗/查询归默认 → 快照回写 (52 契约)。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessQueueAdd = false
        player.harnessQueueAddQuery = nil
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queueAddProbe probe: restored queue=\(player.queue.count) expected=5"); fflush(stdout)
        player.note("queue add probe restored queue=" + String(player.queue.count))
        TestHarness.writeMarker(mode: "smoke", name: "268-queue-add-restored")
        // 链尾移交 269: finishSmoke 单点兜底由 269-queue-search-add 承接
        // (摘调用不是写注释)。
    }

    /// 269-queue-search-add (feat 269 队列页搜索加歌·站外搜索面) 尾窗:
    /// 268 承接链尾, finishSmoke 单点兜底随本窗完成路径。免挂流注入窗
    /// (31/32 契约): harnessQueueSearchHits 直注两命中行 (队列共享
    /// bvid 的折叠行 + 独立新鲜行), harnessOpenAddQueue(query:) 复用
    /// 开队列 sheet 进搜索态。拍1 走真源纯函数判准入恰剩新鲜一行 (队列
    /// bvid 被 mediaID 剔, 注入面即折叠面证据) → 269-queue-search-add;
    /// waitForAck 后拍2 knownCID 短路网络腿, handleVideo 同真
    /// 路径接行, 判 count 6 + 候选清空 → 269-queue-search-add-2; 还原
    /// 净零 = 关 sheet + 拆注入旗 + add 旗/查询归默认 + 快照回写 (52
    /// 契约) → 269-queue-search-add-restored, finishSmoke 单点兜底
    /// (268 移交, 摘调用不是写注释)。
    func runQueueSearchAddProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("268-queue-add-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 268 已还原关 sheet, 呈现前条件归零。
        if player.presentedSheet != nil { player.presentedSheet = nil }
        try? await Task.sleep(nanoseconds: 600_000_000)
        let preState = player.harnessSnapshotQueue()
        player.harnessSeedQueueAddFixture()
        try? await Task.sleep(nanoseconds: 600_000_000)
        // 注入面: 命中行 bvid 钉队列共享 bvid (5 行同源) + 独立新鲜行。
        let hitDup = BiliSearchItem(bvid: "BV1d6Et6WE8E", title: "search dup", author: "probe", durationSeconds: 60, pic: nil, play: 0)
        let hitFresh = BiliSearchItem(bvid: "BV1FT30QSrhA", title: "search fresh", author: "probe", durationSeconds: 60, pic: nil, play: 0)
        player.harnessQueueSearchHits = [hitDup, hitFresh]
        player.harnessOpenAddQueue(query: "fixture")
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        // 拍1: 准入纯函数真路径收窄到新鲜行, 队列原样 5 行。
        let hits = [hitDup, hitFresh]
        let admitted1 = PlaybackState.queueCatalogAddAdmissions(hits: hits, queue: player.queue)
        let ok1 = admitted1 == [hitFresh] && player.queue.count == 5
        print("HARNESS queueSearchAddProbe probe: admitted=\(admitted1.count) queue=\(player.queue.count) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("queue search add probe admitted=" + String(admitted1.count) + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "269-queue-search-add")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("269-queue-search-add") { cont.resume() }
        }
        // 拍2: handleVideo 同真路径接行——knownCID 走种子 cid 豁免
        // (免挂流契约), appendToQueue 落点使准入面清空 (mediaID 去重面)。
        await player.handleVideo(hitFresh, pages: [], fallbackCID: 38935396652, action: .enqueue(next: false))
        try? await Task.sleep(nanoseconds: 800_000_000)
        let admitted2 = PlaybackState.queueCatalogAddAdmissions(hits: hits, queue: player.queue)
        let ok2 = player.queue.count == 6 && admitted2.isEmpty
        print("HARNESS queueSearchAddProbe probe: queue=\(player.queue.count) admitted=\(admitted2.count) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("queue search add probe queue=" + String(player.queue.count) + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "269-queue-search-add-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("269-queue-search-add-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → 拆注入旗 + add 旗/查询归默认 → 快照回写。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessQueueSearchHits = nil
        player.harnessQueueAdd = false
        player.harnessQueueAddQuery = nil
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queueSearchAddProbe probe: restored queue=\(player.queue.count) expected=5"); fflush(stdout)
        player.note("queue search add probe restored queue=" + String(player.queue.count))
        TestHarness.writeMarker(mode: "smoke", name: "269-queue-search-add-restored")
        // finishSmoke 已移交 270-history-play-all (摘调用不是写注释)。
    }

    /// The visible history contains one unavailable row and two playable videos.
    /// The older video must resolve to its last played part, not the first part.
    func runHistoryPlayAllProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("269-queue-search-add-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 269 已还原关 sheet, 呈现前条件归零。
        if player.presentedSheet != nil { player.presentedSheet = nil }
        try? await Task.sleep(nanoseconds: 600_000_000)
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let preShuffle = player.isShuffle
        let preState = player.harnessSnapshotQueue()
        player.harnessSeedQueueAddFixture()
        try? await Task.sleep(nanoseconds: 600_000_000)
        // 历史种子: 键只取两个不同 bvid——队列共享行族 5 行全 bvid=
        // base.bvid (268/269 契约, 三键取 suffix(3) 会三同键撞字典字面
        // 量 Fatal), QFix0 是库尾独立行。base.bvid (-2h) + QFix0 (now)
        // + 孤儿条目夹在 -30min (库中无行 → 折出面)。快照题图钉孤儿行。
        let now = Date()
        let baseBvid = player.queue.first?.bvid ?? DemoTrack.bilibiliSample.bvid
        let fixtureBvid = "BV1FT30QFix0"
        let entries: [String: Double] = [
            baseBvid: now.addingTimeInterval(-7200).timeIntervalSince1970,
            fixtureBvid: now.timeIntervalSince1970,
            "BV1FT30Orphan0": now.addingTimeInterval(-1800).timeIntervalSince1970,
        ]
        LocalPlayHistory.saveTitle("历史播放全部孤儿样例", for: "BV1FT30Orphan0")
        LocalPlayHistory.savePic("https://images.unsplash.com/photo-1519608487953-e999c86e7455?w=1200&q=80", for: "BV1FT30Orphan0")
        let lastPart = player.queue[3].cid
        player.harnessSeedHistoryPage(entries: entries, parts: [baseBvid: lastPart])
        try? await Task.sleep(nanoseconds: 800_000_000)
        let plan = player.recentBvids.compactMap { player.historyTrack(bvid: $0) }.filter(\.hasPlaybackSource)
        let planBvids = plan.map(\.bvid)
        let ok1 = planBvids == [fixtureBvid, baseBvid] && plan.last?.cid == lastPart && player.queue.count == 5
        print("HARNESS historyPlayAllProbe probe: plan=\(planBvids.count) queue=\(player.queue.count) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("history play all probe plan=" + String(planBvids.count) + " ok=" + String(ok1))
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "270-history-play-all")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("270-history-play-all") { cont.resume() }
        }
        // 测试曲目可能解析失败并自动跳到第二首，保留两个合法位置。
        await player.playHistoryAll(plan, shuffle: false)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let took = player.queue.map(\.bvid)
        let ok2 = player.queue.count == 2
            && took == [fixtureBvid, baseBvid]
            && player.queue.last?.cid == lastPart
            && player.queueIndex <= 1
            && player.isShuffle == false
        print("HARNESS historyPlayAllProbe probe: took=\(took.count) index=\(player.queueIndex) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("history play all probe took=" + String(player.queue.count) + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "270-history-play-all-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("270-history-play-all-2") { cont.resume() }
        }
        // 还原净零: 呈现序关双层 sheet → 历史库回写 → shuffle 守卫 →
        // 队列快照回写 (52 契约)。
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS historyPlayAllProbe probe: restored queue=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1) history exists=\(defaults.object(forKey: LocalPlayHistory.storageKey) != nil)"); fflush(stdout)
        player.note("history play all probe restored queue=" + String(player.queue.count))
        TestHarness.writeMarker(mode: "smoke", name: "270-history-play-all-restored")
        // 链尾 finishSmoke 已移交 272-route-resume (摘调用不是写注释)。
    }

    func runRouteResumeProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("270-history-play-all-restored", retries: 7200) { cont.resume() }
        }
        let preRouteResume = player.isRouteResumeOn
        player.setRouteResume(true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.smokePauseForResume(.device)
        let ok1 = player.routeChangeTick(.deviceConnected)
        print("HARNESS routeResumeProbe probe: tickFired=\(ok1), writing marker"); fflush(stdout)
        player.note("route resume probe tick=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "272-route-resume")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("272-route-resume") { cont.resume() }
        }
        let ok2 = !player.routeChangeTick(.deviceConnected)
        print("HARNESS routeResumeProbe probe: repeatRejected=\(ok2), writing marker"); fflush(stdout)
        player.note("route resume probe repeat=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "272-route-resume-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("272-route-resume-2") { cont.resume() }
        }
        if player.isRouteResumeOn != preRouteResume { player.setRouteResume(preRouteResume) }
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS routeResumeProbe probe: restored flag=\(player.isRouteResumeOn) expected=\(preRouteResume)"); fflush(stdout)
        player.note("route resume probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "272-route-resume-restored")
        // 链尾 finishSmoke 已移交 273-network-resume (摘调用不是写注释)。
    }

    func runNetworkResumeProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("272-route-resume-restored", retries: 7200) { cont.resume() }
        }
        let preNetworkResume = player.isNetworkResumeOn
        player.setNetworkResume(true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.smokePauseForResume(.network)
        let ok1 = player.networkChangeTick(.recovered)
        print("HARNESS networkResumeProbe probe: tickFired=\(ok1), writing marker"); fflush(stdout)
        player.note("network resume probe tick=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "273-network-resume")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("273-network-resume") { cont.resume() }
        }
        let ok2 = !player.networkChangeTick(.recovered)
        print("HARNESS networkResumeProbe probe: repeatRejected=\(ok2), writing marker"); fflush(stdout)
        player.note("network resume probe repeat=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "273-network-resume-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("273-network-resume-2") { cont.resume() }
        }
        if player.isNetworkResumeOn != preNetworkResume { player.setNetworkResume(preNetworkResume) }
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS networkResumeProbe probe: restored flag=\(player.isNetworkResumeOn) expected=\(preNetworkResume)"); fflush(stdout)
        player.note("network resume probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "273-network-resume-restored")
        // 链尾 finishSmoke 已移交 274-home-refresh (摘调用不是写注释)。
    }

    /// 274-home-refresh (feat 274 首页下拉刷新) 尾窗: 273 承接链尾,
    /// finishSmoke 单点兜底随本窗完成路径。纯接线零网络窗: 探针直驱
    /// refreshHomeFeed (与 refreshable 手势同一入口, 253 瓦片级换一批
    /// 是定点刷新, 本窗是整页语义), 判据走 note 面——拍1: 双种子
    /// (mixReshuffles/supermixRolls) 各 +1 且 note 顶含「home feed
    /// refreshed」; 拍2: 同手势再拍再 +1 (刷新是幂等重复拍面, 重复下拉
    /// 不被否决, 故无字节对比诉求——与 272/273 的消费型拍2 不同)。
    /// 还原: 计数器回拍前原值 (内存态覆盖赋值, 幂等, 非字典种子面)。
    func runHomeFeedRefreshProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("273-network-resume-restored", retries: 7200) { cont.resume() }
        }
        let preMix = player.mixReshuffles
        let preRolls = player.supermixRolls
        player.showTab(.home)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.refreshHomeFeed()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let ok1 = player.diagnostics.contains("home feed refreshed")
            && player.mixReshuffles == preMix + 1
            && player.supermixRolls == preRolls + 1
        print("HARNESS homeFeedRefreshProbe probe: refreshed=\(ok1), writing marker"); fflush(stdout)
        player.note("home feed refresh probe refreshed=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "274-home-refresh")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("274-home-refresh") { cont.resume() }
        }
        // 拍2: 同一手势再拍, 计数器再 +1。
        player.refreshHomeFeed()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let ok2 = player.mixReshuffles == preMix + 2 && player.supermixRolls == preRolls + 2
        print("HARNESS homeFeedRefreshProbe probe: repeatBumped=\(ok2), writing marker"); fflush(stdout)
        player.note("home feed refresh probe repeat=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "274-home-refresh-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("274-home-refresh-2") { cont.resume() }
        }
        // 还原净零: 计数器回拍前原值。
        player.mixReshuffles = preMix
        player.supermixRolls = preRolls
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS homeFeedRefreshProbe probe: restored mix=\(player.mixReshuffles) expected=\(preMix) rolls=\(player.supermixRolls) expected=\(preRolls)"); fflush(stdout)
        player.note("home feed refresh probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "274-home-refresh-restored")
    }

    /// 275-download-queue (feat 275 下载队列管理) 尾窗: 274 承接链尾。
    /// 净零双拍——CacheView 下载队列节的查看/取消/暂停面: smokeSeedDownloadQueue
    /// 种 3 行合成队列 (bvid=0/cid 1..3, 曲名 ASCII, 排水循环不踢——种子只写
    /// smartQueue 不 kick), 开缓存管理页 sheet (isCacheManagerPresented 呈现,
    /// 免挂流契约零网络腿), 拍1 cancelQueuedDownload 首行判 count==2 且
    /// diagnostics 含 cancelled note, 拍2 setDownloadQueuePaused(true) 判旗+
    /// diagnostics 含 paused note; 还原净零=clearDownloadQueue 先清空再
    /// setDownloadQueuePaused(false)——顺序关键: unpause 时队列已空,
    /// shouldResumeDownloadQueue 的 queueCount>0 门不过, 排水循环零踢
    /// (反序会把队列交给真排水腿), 关 sheet; finishSmoke 单点兜底随本窗。
    func runDownloadQueueProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("274-home-refresh-restored", retries: 7200) { cont.resume() }
        }
        // 残余呈现防御: 系列窗卸载面竞态时顶住 sheet 栈。
        player.presentedSheet = nil
        let base = DemoTrack.bilibiliSample
        let dlTitles = ["dlone", "dltwo", "dlthree"]
        let seedRows: [DemoTrack] = (1...3).map { i in
            let title = dlTitles[i - 1]
            return DemoTrack(title: title,
                      artist: base.artist,
                      artworkURL: base.artworkURL,
                      lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL,
                      bvid: "0", cid: UInt64(i),
                      duration: base.duration,
                      version: base.version,
                      lyricsTranslation: base.lyricsTranslation)
        }
        player.smokeSeedDownloadQueue(seedRows)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        // 拍1: 取消首行排队, 队列 3→2。
        if !player.downloadQueue.isEmpty { player.cancelQueuedDownload(player.downloadQueue[0]) }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let ok1 = player.downloadQueue.count == 2
            && player.diagnostics.contains("download queue cancelled")
        print("HARNESS downloadQueueProbe probe: cancelled=\(ok1), writing marker"); fflush(stdout)
        player.note("download queue probe cancelled=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "275-download-queue")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("275-download-queue") { cont.resume() }
        }
        // 拍2: 暂停队列, 旗立+note 上诊断栏, 行数不动。
        player.setDownloadQueuePaused(true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let ok2 = player.isDownloadQueuePaused && player.downloadQueue.count == 2
            && player.diagnostics.contains("download queue paused=true")
        print("HARNESS downloadQueueProbe probe: paused=\(ok2), writing marker"); fflush(stdout)
        player.note("download queue probe paused=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "275-download-queue-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("275-download-queue-2") { cont.resume() }
        }
        // 还原净零: 先清空队列再关暂停旗——unpause 时队列已空,
        // shouldResumeDownloadQueue 的 queueCount>0 门不过, 排水零踢。
        player.clearDownloadQueue()
        player.setDownloadQueuePaused(false)
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS downloadQueueProbe probe: restored queue=\(player.downloadQueue.count) paused=\(player.isDownloadQueuePaused)"); fflush(stdout)
        player.note("download queue probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "275-download-queue-restored")
        // 链尾 finishSmoke 已移交 276 (摘调用不是写注释)。
    }

    /// 276-history-csv (feat 276 播放历史导出 CSV) 尾窗: 275 承接链尾。
    /// 免挂流零网络窗: harnessSeedHistoryCSV 种两条合成历史 (bvid
    /// BV1FT30CSVa1/BV1FT30CSVb2 合成键不入库, historyTrack 恒 nil→
    /// 行形确定; 标题一裸一含逗号+引号), 走 226 fire-gate 族三键
    /// (Fire/Fired/Out) 根层 onChange 消费: 拍1 plain 出行判
    /// Out=="plain:1", 拍2 esc 验 CSV 引号翻倍逃逸判 Out=="esc:1";
    /// 还原 harnessRestoreHistoryCSV 捕获回写+三 fire 键清零净零,
    /// finishSmoke 单点兜底随本窗 (275 移交——摘调用不是写注释)。
    func runHistoryCSVProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("275-download-queue-restored", retries: 7200) { cont.resume() }
        }
        // 残余呈现防御: 系列窗卸载面竞态时顶住 sheet 栈。
        player.presentedSheet = nil
        player.harnessRestoreHistoryCSV()
        player.harnessSeedHistoryCSV()
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: plain 行直出。
        player.harnessHistoryCSVFire = "historycsvplain"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let ok1 = player.harnessHistoryCSVOut == "plain:1"
        print("HARNESS historyCSVProbe probe: plain=\(ok1), writing marker"); fflush(stdout)
        player.note("history csv probe plain=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "276-history-csv")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("276-history-csv") { cont.resume() }
        }
        // 拍2: 逗号+引号标题包引号翻倍逃逸。
        player.harnessHistoryCSVFire = "historycsvesc"
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let ok2 = player.harnessHistoryCSVOut == "esc:1"
        print("HARNESS historyCSVProbe probe: esc=\(ok2), writing marker"); fflush(stdout)
        player.note("history csv probe esc=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "276-history-csv-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("276-history-csv-2") { cont.resume() }
        }
        // 还原净零: 捕获回写 + 三 fire 键清零。
        player.harnessRestoreHistoryCSV()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let ok3 = player.harnessHistoryCSVFire.isEmpty
            && player.harnessHistoryCSVFired.isEmpty
            && player.harnessHistoryCSVOut.isEmpty
        print("HARNESS historyCSVProbe probe: restored allCleared=\(ok3)"); fflush(stdout)
        player.note("history csv probe restored allCleared=" + String(ok3))
        TestHarness.writeMarker(mode: "smoke", name: "276-history-csv-restored")
        // 链尾 finishSmoke 移交 277: 由 runPlaylistDurationProbe 的完成
        // 路径单点兜底(摘调用不是写注释, 95/96 判例)。
    }

    /// 277-playlist-duration (feat 277 歌单详情总时长) 尾窗: 276 承接
    /// 链尾。行形双拍——harnessSeedIpadPane 种 5 行样例(每行 181s),
    /// saveQueueAsPlaylist 存成歌单, PlaylistDetailView 头部经
    /// playlistDurationLabel 走精确 m:ss(181×5=905s→15:05,
    /// queueSummary 的分钟取整 15 会漂到 15:45), 拍2
    /// removePlaylistTracks 抽一行验证行数联动(181×4=724s→12:04)。
    /// 还原净零: 关 sheet+deletePlaylist+harnessRestoreQueue 回写
    /// 快照; 链尾 finishSmoke 单点兜底随本窗(276 移交)。
    func runPlaylistDurationProbe() async {
        print("HARNESS playlistDurationProbe probe: waiting for 276 restored"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("276-history-csv-restored", retries: 7200) { cont.resume() }
        }
        // 残余呈现防御 + 残歌单防御: 跨 launch 残留会破坏行数镜像。
        player.presentedSheet = nil
        player.deletePlaylist("probe 总时长歌单")
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let saved = player.saveQueueAsPlaylist(named: "probe 总时长歌单")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let rows = player.playlistTracks(name: "probe 总时长歌单")
        let ok1 = saved == 5 && rows.count == 5
            && rows.map(\.duration) == [181.0, 181.0, 181.0, 181.0, 181.0]
            && PlaybackState.playlistDurationLabel(count: rows.count, durations: rows.map(\.duration)) == "共 5 首 · 总时长 15:05"
        player.harnessPlaylistDetailName = "probe 总时长歌单"
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.note("playlist duration probe beat1 rows=\(rows.count) ok1=\(ok1)")
        print("HARNESS playlistDurationProbe probe: beat1=\(ok1), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "277-playlist-duration")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("277-playlist-duration") { cont.resume() }
        }
        // 拍2: removePlaylistTracks 抽首行, 行数与总时长联动降级。
        let target = Set(rows.map(\.bvid).prefix(1))
        let removed = player.removePlaylistTracks(name: "probe 总时长歌单", ids: target)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let rows2 = player.playlistTracks(name: "probe 总时长歌单")
        let ok2 = removed == 1 && rows2.count == 4
            && PlaybackState.playlistDurationLabel(count: rows2.count, durations: rows2.map(\.duration)) == "共 4 首 · 总时长 12:04"
        player.note("playlist duration probe beat2 removed=\(removed) rows=\(rows2.count) ok2=\(ok2)")
        print("HARNESS playlistDurationProbe probe: beat2=\(ok2), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "277-playlist-duration-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("277-playlist-duration-2") { cont.resume() }
        }
        // 还原净零: 关 sheet + 删 probe 歌单 + 队列快照回写。
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.deletePlaylist("probe 总时长歌单")
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let playlistGone = player.playlistTracks(name: "probe 总时长歌单").isEmpty
        print("HARNESS playlistDurationProbe probe: restored rows=\(player.queue.count) expected=\(preRows.count) playlistGone=\(playlistGone)"); fflush(stdout)
        player.note("playlist duration probe restored playlistGone=" + String(playlistGone))
        TestHarness.writeMarker(mode: "smoke", name: "277-playlist-duration-restored")
        // 链尾 finishSmoke 已移交 278(摘调用不是写注释, fa90ceb 教训)。
    }

    /// 278-playlist-sort-stats (feat 278 歌单按最近/最常播放排序) 尾窗: 277
    /// 承接链尾, finishSmoke 单点兜底随本窗完成路径。拍面走 257 同一
    /// setPlaylistSort 真路径(sheet 呈现 + 键经 LocalPlaylistSortStore
    /// set→all() 重验→mirror 往返, 本窗集成证明), 但判据落在统计键的行序
    /// 镜像上: 视图 sortedTracks 内联组合 PlaybackState.playlistSorted +
    /// playCounts/recentBvids(PlaylistViews:967 同源), probe 用同一组装
    /// 逐字镜像并断言 bvid 序。种子 3 行插入序 Z→M→L(Zebra 305s / Mango
    /// 642s / Lemon 198s), 统计种子 harnessSeedRecap: history Mango=now、
    /// Zebra=now-86400、Lemon 缺席(覆盖「碰过胜未碰」), tally Lemon=7 >
    /// Mango=3 > Zebra=1(互异无并列, 标题回退不参与判定)。拍1 recent 键
    /// 期望 [M,Z,L], 拍2 plays 键期望 [L,M,Z]——两拍互异且均异于插入序
    /// [Z,M,L]。还原净零: harnessRestoreRecap 回写快照(nil→removeObject)
    /// + harnessClearPlaylistSorts + deletePlaylist + 关 sheet(空值前提
    /// 重建, 种子跨 launch 残留判例)。门走 277 restored marker(双门分离:
    /// waitForMarker 非 waitForAck, 同瞬放行竞争判例)。本体无网络腿
    /// (31/32 免挂流契约)。
    func runPlaylistSortStatsProbe() async {
        // Serializes with 277's probe (two-gate handoff): the +3s dispatch
        // fires while 277 still holds its ack, so this probe gates on 277's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS playlistSortStatsProbe: waiting for 277 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("277-playlist-duration-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: sheet 栈跨窗残留 + 排序键/歌单名幂等 (种子跨 launch
        // 残留判例)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        player.harnessClearPlaylistSorts()
        player.deletePlaylist("probeSortStats")
        let preCount = player.playlists.count
        // 统计面快照 (recap 种子双键, 23 模板): 还原走 harnessRestoreRecap。
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldCounts = player.playCounts
        let oldRecent = player.recentBvids
        let sortStatsItems = [
            BiliSearchItem(bvid: "BV1probeStatZ01", title: "ProbeZebra", author: "probe",
                           durationSeconds: 305, pic: nil, play: 12000),
            BiliSearchItem(bvid: "BV1probeStatM01", title: "ProbeMango", author: "probe",
                           durationSeconds: 642, pic: nil, play: 8000),
            BiliSearchItem(bvid: "BV1probeStatL01", title: "ProbeLemon", author: "probe",
                           durationSeconds: 198, pic: nil, play: 5000),
        ]
        let sortStatsEntries = sortStatsItems.enumerated().map {
            BiliPlaylistEntry(item: $0.element, cid: UInt64(9301 + $0.offset))
        }
        let sortStatsTracks = player.playlistTracks(sortStatsEntries)
        let seeded = player.createPlaylist(named: "probeSortStats", tracks: sortStatsTracks)
        guard seeded == 3 else {
            // Parking contract (257 同构): a degenerate seed still owes the
            // restored marker; finishSmoke 已移交后续尾窗, 分支不再兜底。
            player.harnessClearPlaylistSorts()
            player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                       mirrorCounts: oldCounts, mirrorRecent: oldRecent)
            player.deletePlaylist("probeSortStats")
            player.note("playlist sort stats probe seed short rows=\(seeded)")
            print("HARNESS playlistSortStatsProbe: seed short=\(seeded), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "278-playlist-sort-stats")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("278-playlist-sort-stats") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "278-playlist-sort-stats-restored")
            return
        }
        // 统计种子: history Mango=now、Zebra=now-86400、Lemon 缺席(碰过
        // 胜未碰); tally Lemon=7 > Mango=3 > Zebra=1(互异, 标题回退不判)。
        let nowEpoch = Date().timeIntervalSince1970
        player.harnessSeedRecap(
            tally: ["BV1probeStatZ01": 1, "BV1probeStatM01": 3, "BV1probeStatL01": 7],
            history: ["BV1probeStatZ01": nowEpoch - 86400, "BV1probeStatM01": nowEpoch]
        )
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 视图 sortedTracks 的内联组合逐字镜像(标题走 displayName 同源)。
        func statsSorted(_ key: PlaylistSortKey) -> [String] {
            let rows = sortStatsTracks.enumerated().map { index, item in
                (index: index, title: item.title, artist: item.artist, duration: item.duration)
            }
            return PlaybackState.playlistSorted(
                rows, key: key,
                bvids: sortStatsTracks.map(\.bvid),
                counts: key == .plays ? player.playCounts : [:],
                recentBvids: key == .recent ? player.recentBvids : []
            ).map { sortStatsTracks[$0].bvid }
        }
        // 拍1: recent 键——presentedSheet 呈现 + setPlaylistSort 走菜单
        // Binding 同一真路径, 键往返 LocalPlaylistSortStore(本窗集成证明)。
        player.presentedSheet = .playlist("probeSortStats")
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.setPlaylistSort(.recent, for: "probeSortStats")
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let key1 = player.playlistSortKey(for: "probeSortStats")
        let order1 = statsSorted(key1)
        let ok1 = key1 == .recent && order1 == ["BV1probeStatM01", "BV1probeStatZ01", "BV1probeStatL01"]
        player.note("playlist sort stats probe beat1 key=\(key1.rawValue) order=\(order1.joined(separator: ",")) ok=\(ok1)")
        print("HARNESS playlistSortStatsProbe: beat1 key=\(key1.rawValue) order=\(order1.joined(separator: ",")) ok=\(ok1), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "278-playlist-sort-stats")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("278-playlist-sort-stats") { cont.resume() }
        }
        // 拍2: plays 键——同一 sheet 换键, 行序随统计镜像重排(YTM 语义面)。
        player.setPlaylistSort(.plays, for: "probeSortStats")
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let key2 = player.playlistSortKey(for: "probeSortStats")
        let order2 = statsSorted(key2)
        let ok2 = key2 == .plays && order2 == ["BV1probeStatL01", "BV1probeStatM01", "BV1probeStatZ01"]
        player.note("playlist sort stats probe beat2 key=\(key2.rawValue) order=\(order2.joined(separator: ",")) ok=\(ok2)")
        print("HARNESS playlistSortStatsProbe: beat2 key=\(key2.rawValue) order=\(order2.joined(separator: ",")) ok=\(ok2), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "278-playlist-sort-stats-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("278-playlist-sort-stats-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → 统计面回写快照(nil→removeObject)→ 清排序键
        // → 删歌单, 空值前提重建(种子跨 launch 残留判例)。
        player.presentedSheet = nil
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: oldCounts, mirrorRecent: oldRecent)
        player.harnessClearPlaylistSorts()
        player.deletePlaylist("probeSortStats")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredKey = player.playlistSortKey(for: "probeSortStats")
        let playlistGone = player.playlistTracks(name: "probeSortStats").isEmpty
        let restoredOK = restoredKey == .custom && playlistGone &&
            player.presentedSheet == nil && player.playlists.count == preCount
        player.note("playlist sort stats probe restored key=\(restoredKey.rawValue) gone=\(playlistGone) ok=\(restoredOK)")
        print("HARNESS playlistSortStatsProbe: restored key=\(restoredKey.rawValue) gone=\(playlistGone) lists=\(player.playlists.count)/\(preCount) ok=\(restoredOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "278-playlist-sort-stats-restored")
        // 链尾移交 279: finishSmoke 单点兜底由 279-playlist-picker 承接
        // (摘调用不是写注释)。
    }

    /// 279-playlist-picker (feat 279 选歌单面板统一搜索) 尾窗: 278 承接链尾。
    /// 免挂流零网络窗——统一 SaveToPlaylistSheet 的呈现面挂载 + 模型合同:
    /// 种 3 个空歌单 + 5 行免挂流队列, 开队列 sheet 后 presentPlaylistPicker
    /// (.queueIndices{1,2}), 拍1 冻结挂载面 (旗+载荷) 与搜索过滤面 (空查询
    /// 全通过 / "存档" 只剩干扰行, sheet 的 TextField 直接绑同一
    /// pickerSearchQuery, 截图即可目检过滤形状); 拍2 走 sheet 行按钮同款
    /// 模型合同 addIndicesToPlaylist (2 行入 A, composite key 去重不撞) +
    /// toggle 面 (queue[0] mediaID 双向翻转, isInPlaylist 镜像); 还原净零
    /// (关 picker → 关队列 sheet → 删 3 歌单 → harnessRestoreQueue 52 契约)。
    /// 随机态残留防御照 263 家族: isShuffle 条件拨关——addIndicesToPlaylist
    /// 的位置索引投影走 queuePlaybackOrder, 洗牌空间会把 {1,2} 投错行
    /// (9a87f50 判例)。Move/Copy 双 sheet 的过滤谓词已由核心 6 钉覆盖,
    /// 本窗只证统一面板本体。
    func runPlaylistPickerProbe() async {
        // Serializes with 278's probe (two-gate handoff): the +3s dispatch
        // fires while 278 still holds its ack, so this probe gates on 278's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS playlistPickerProbe probe: waiting for 278 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("278-playlist-sort-stats-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: picker 旗/查询词先归零 (present 合同本会清, 但跨 launch
        // 残留判例要求空值前提重建), 队列 sheet 同理先归零再开拍。
        probePicker.request = nil
        player.isQueuePresented = false
        // 随机态残留防御 (263 同款): isShuffle 跨窗/跨 launch 持久,
        // addIndicesToPlaylist 按位置索引取行, 先条件拨关再种队列。
        if player.isShuffle { player.toggleShuffle() }
        // 种子幂等: 先删同名残留再种 (烟窗种子覆盖赋值禁 += 判例)。
        let pickerNames = ["烟选歌单 A", "烟选歌单 B", "干扰存档"]
        for name in pickerNames { player.deletePlaylist(name) }
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preCount = player.playlists.count
        let preState = player.harnessSnapshotQueue()
        for name in pickerNames { LocalPlaylistStore.create(name) }
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsSeeded = player.playlists.count == preCount + 3
        print("HARNESS playlistPickerProbe probe: lists=\(player.playlists.count) expected=\(preCount + 3) seed=\(listsSeeded), seeding 5-row pane queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 批量面挂载 + 搜索过滤面。present 清查询词 (合同), sheet 的
        // TextField 同源绑 pickerSearchQuery——设 "存档" 后呈现面即过滤,
        // 判据走同一谓词的镜像数组 (核心 6 钉同源)。
        let chosen = player.queuePlaybackOrder.filter { [1, 2].contains($0) }.map { player.queue[$0] }
        probePicker.present(.add(chosen, onFinish: {}))
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        var modeOK = false
        if case .add(let tracks, _) = probePicker.request?.mode {
            modeOK = tracks.map(\.mediaID) == chosen.map(\.mediaID)
        }
        let passesAll = pickerNames.map { PlaybackState.playlistPickerPasses(name: $0, query: "") }
        probePicker.request?.query = "存档"
        try? await Task.sleep(nanoseconds: 400_000_000)
        let passesFiltered = pickerNames.map { PlaybackState.playlistPickerPasses(name: $0, query: "存档") }
        let ok1 = probePicker.request != nil && modeOK && passesAll == [true, true, true]
            && passesFiltered == [false, false, true]
        print("HARNESS playlistPickerProbe probe: mounted=\(probePicker.request != nil) mode=\(modeOK) all=\(passesAll) filtered=\(passesFiltered) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("playlist picker probe mounted mode=" + String(modeOK) + " filter=" + passesFiltered.map { $0 ? "1" : "0" }.joined() + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "279-playlist-picker")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("279-playlist-picker") { cont.resume() }
        }
        // 拍2: 批量收尾 + 单曲 toggle——SaveToPlaylistSheet 行按钮的同款
        // 模型合同 (addIndicesToPlaylist/togglePlaylist), 数据面即判据;
        // 清查询词再写 marker, 截图呈现全 3 行 (A 已勾 2 首)。
        let added = player.addTracksToPlaylist("烟选歌单 A", tracks: chosen)
        let aCount = player.playlistTracks(name: "烟选歌单 A").count
        let item = player.queue[0]
        let before = player.isInPlaylist("烟选歌单 A", bvid: item.bvid)
        player.togglePlaylist("烟选歌单 A", item: item)
        let after = player.isInPlaylist("烟选歌单 A", bvid: item.bvid)
        probePicker.request?.query = ""
        try? await Task.sleep(nanoseconds: 400_000_000)
        let ok2 = added == 2 && aCount == 2 && !before && after
        print("HARNESS playlistPickerProbe probe: added=\(added) count=\(aCount) toggle \(before)->\(after) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("playlist picker probe added=" + String(added) + " toggle=" + String(after) + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "279-playlist-picker-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("279-playlist-picker-2") { cont.resume() }
        }
        // 还原净零: 关 picker (内层) → 关队列 sheet (外层) → 删 3 歌单 →
        // harnessRestoreQueue 写回预态 (52 契约), 空值前提重建。
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        for name in pickerNames { player.deletePlaylist(name) }
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.playlists.count == preCount && probePicker.request == nil
            && player.isQueuePresented == false
        print("HARNESS playlistPickerProbe probe: restored lists=\(player.playlists.count)/\(preCount) ok=\(restoredOK)"); fflush(stdout)
        player.note("playlist picker probe restored ok=" + String(restoredOK))
        TestHarness.writeMarker(mode: "smoke", name: "279-playlist-picker-restored")
        // finishSmoke 移交 280 (摘调用不是写注释——fa90ceb 判例)。
    }

    /// 280-season-shelf-more (feat 280 货架翻页) 尾窗: 279 承接链尾。免挂流
    /// 零网络窗——「更多合集」chip 挂载 + 真点按翻页通路: 种 2 行合成
    /// summary + 侧门 harnessSpaceSeasonsHasMore=true 点亮 chip (2<20 但
    /// 种子覆写优先, 正是覆写契约的证明面), chip onAppear 注册
    /// seasonShelfMoreTrigger 并回报; 拍1 冻结挂载面 (报告+trigger 注册);
    /// 拍2 真调 trigger 走 loadMoreSeasons 同一通路——侧门
    /// harnessSpaceSeasonsNext 直注 1 行短页, SeasonShelfPlan 并入 (keep-
    /// first 去重) 后 hasMore=false 收 chip, 判据走 seasonShelfReport 同
    /// 通道的 "merged [...] hasMore=false" 报告 (报告由 applySeasonPage
    /// 同步发, hasMore=false 本身即 chip 收掉的证据; 容器 onDisappear 不
    /// 触发所以 trigger 归 nil 只进 note 不进门)。报告在 chip 挂载瞬间
    /// 发——seasonShelfReport 必须在呈现前装好, 挂载报告才接得住 (138 模
    /// 板装在后, 本窗判据依赖报告故收紧时序)。本体零网络腿。
    func runSeasonShelfMoreProbe() async {
        // Serializes with 279's probe (two-gate handoff): the +3s dispatch
        // fires while 279 still holds its ack, so this probe gates on 279's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS seasonShelfMoreProbe: waiting for 279 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("279-playlist-picker-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 侧门/registry 先归零再种 (烟窗种子覆盖赋值禁 += 判
        // 例), sheet 同理先归零再呈现 (重呈现前先置 nil 再唤起判例)。
        TestHarness.harnessSpaceSeasonsNext = nil
        TestHarness.harnessSpaceSeasonsHasMore = nil
        TestHarness.seasonShelfTrigger = nil
        TestHarness.seasonShelfMoreTrigger = nil
        player.presentedSheet = nil
        // 拍1: chip 挂载——2 行 summary + hasMore 侧门覆写点亮「更多合
        // 集」。report 闭包在呈现前装好 (chip onAppear 挂载瞬间发报告)。
        print("HARNESS seasonShelfMoreProbe: presenting spaceVideos sheet with more chip"); fflush(stdout)
        let shelf = [
            BiliSeasonSummary(seasonId: 401, title: "probe more one", total: 3, bvid: "BV1probeMore01"),
            BiliSeasonSummary(seasonId: 402, title: "probe more two", total: 5, bvid: "BV1probeMore02"),
        ]
        TestHarness.harnessSpaceSeasons = shelf
        TestHarness.harnessSpaceSeason = nil
        TestHarness.harnessSpaceSeasonsHasMore = true
        TestHarness.harnessSpaceSeasonsNext = [BiliSeasonSummary(seasonId: 403, title: "probe more three", total: 2, bvid: "BV1probeMore03")]
        var mountReports: [String] = []
        var mountResumed = false
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.seasonShelfReport = { text in
                if text.contains("more-chip") {
                    mountReports.append(text)
                    if !mountResumed { mountResumed = true; cont.resume(returning: ()) }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                if !mountResumed {
                    mountResumed = true
                    mountReports.append("more-chip-missing-fallback")
                    cont.resume(returning: ())
                }
            }
            player.presentedSheet = .spaceVideos("Seed Artist", 2)
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let triggerRegistered = TestHarness.seasonShelfMoreTrigger != nil
        let mountJoined = mountReports.joined(separator: " | ")
        let chipOK = mountJoined.contains("more-chip on") && triggerRegistered
        print("HARNESS seasonShelfMoreProbe: beat1 reports=[\(mountJoined)] trigger=\(triggerRegistered) ok=\(chipOK)"); fflush(stdout)
        player.note("season shelf more probe chip report=" + (mountJoined.contains("more-chip on") ? "on" : "missing") + " trigger=" + String(triggerRegistered) + " ok=" + String(chipOK))
        TestHarness.writeMarker(mode: "smoke", name: "280-season-shelf-more")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("280-season-shelf-more") { cont.resume() }
        }
        // 拍2: 真点按——trigger 调用走 chip 注册的同一 loadMoreSeasons 通
        // 路, 侧门短页 (1 行 < pageSize 20) 直注免网络; plan 并入后货架
        // [401,402,403] + hasMore=false 收 chip (applySeasonPage 同步报
        // 告, 报告文本即判据)。
        print("HARNESS seasonShelfMoreProbe: tapping more chip"); fflush(stdout)
        var mergeReport = "merge-missing"
        var mergeResumed = false
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.seasonShelfReport = { text in
                if text.contains("merged") {
                    mergeReport = text
                    if !mergeResumed { mergeResumed = true; cont.resume(returning: ()) }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
                if !mergeResumed {
                    mergeResumed = true
                    mergeReport = "merge-missing-fallback"
                    cont.resume(returning: ())
                }
            }
            TestHarness.seasonShelfMoreTrigger?()
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let triggerCleared = TestHarness.seasonShelfMoreTrigger == nil
        let mergedOK = mergeReport.contains("merged [401,402,403] hasMore=false")
        print("HARNESS seasonShelfMoreProbe: beat2 merge=\(mergeReport) triggerCleared=\(triggerCleared) ok=\(mergedOK), restoring"); fflush(stdout)
        player.note("season shelf more probe merged=" + (mergedOK ? "3" : "missing") + " hasMore=false triggerCleared=" + String(triggerCleared) + " ok=" + String(mergedOK))
        TestHarness.writeMarker(mode: "smoke", name: "280-season-shelf-more-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("280-season-shelf-more-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → 清全部货架种子/侧门/registry 空值前提重建。
        player.presentedSheet = nil
        TestHarness.harnessSpaceSeasons = nil
        TestHarness.harnessSpaceSeason = nil
        TestHarness.harnessSpaceSeasonsNext = nil
        TestHarness.harnessSpaceSeasonsHasMore = nil
        TestHarness.seasonShelfTrigger = nil
        TestHarness.seasonShelfMoreTrigger = nil
        TestHarness.seasonShelfReport = nil
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("season shelf more probe done restored")
        TestHarness.writeMarker(mode: "smoke", name: "280-season-shelf-more-restored")
        // 链尾移交 281: finishSmoke 单点兜底由 281-lyrics-cache 承接
        // (摘调用不是写注释)。
    }

    /// 281-lyrics-cache (feat 281 歌词载荷缓存) 尾窗: 280 承接链尾。免挂流
    /// 零网络窗——缓存命中腿全通: 种 LocalLyricsStore 载荷 (bvid/cid 合成,
    /// 曲也合成 lyrics 空), 同步换曲 (track=+resetTimeline 零挂载契约,
    /// harnessShowSampleHead 判例——play 路径的 WAF/CDN 掷骰禁入) 后
    /// player.loadSubtitlesIfNeeded() (歌词 sheet onAppear 的同一产品入口)
    /// 命中缓存即 loaded, 网络腿零触发。拍1 全词面: 3 cue+3 行+2 段译文
    /// (词面回填+双面译文+CC 时间轴 text(at:) 直读), 呈现歌词 sheet 冻结
    /// 词面截图; 拍2 纯 CC: 第二曲载荷 lines 空——track.lyrics 空但词面不
    /// 回填、CC 面照出、state 照 loaded (LRC 网络回退不触发=零网络的证明
    /// 面, translations 段数 0 钉), CC text(at:) 换曲换词验证载荷键各归
    /// 各位。判据全走 note 链 (跨机判据铁律), 报告在呈现前装好 (280 模板
    /// 挂载报告先行的同款时序)。还原: 收 sheet+reset(keepLanguages:)+
    /// 两个载荷键 remove (烟窗种子残留跨 launch 判例)+曲面回样例头。本体
    /// 零网络腿。
    func runLyricsCacheProbe() async {
        // Two-gate handoff: the +3s dispatch fires while 280 still holds its
        // ack, so this probe gates on 280's restored marker before seeding.
        print("HARNESS lyricsCacheProbe: waiting for 280 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("280-season-shelf-more-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 载荷键先清再种 (烟窗种子覆盖赋值禁 += 判例), 呈现面/
        // 会话面先归零 (重呈现前先置 false 再唤起判例)。
        LocalLyricsStore.remove(bvid: "BV1probeLyr01", cid: 281_001)
        LocalLyricsStore.remove(bvid: "BV1probeLyr02", cid: 281_002)
        player.subtitles.reset()
        player.isLyricsPresented = false
        let base = DemoTrack.bilibiliSample
        // 拍1: 全词面载荷 (cue 3 段 + LRC 3 行 + 译文 2 段)。合成曲 lyrics
        // 空, 缓存分支的词面回填门 (track.lyrics.isEmpty) 因此打开。
        LocalLyricsStore.save(bvid: "BV1probeLyr01", cid: 281_001, payload: .make(
            cues: [SubtitleCue(from: 0.5, to: 2.0, text: "CC0"),
                   SubtitleCue(from: 2.0, to: 4.0, text: "CC1"),
                   SubtitleCue(from: 4.0, to: 6.0, text: "CC2")],
            lyrics: [LyricLine(time: "00:01.00", text: "cache hit one"),
                     LyricLine(time: "00:02.00", text: "cache hit two"),
                     LyricLine(time: "00:03.00", text: "cache hit three")],
            translations: [1.0: "一", 2.0: "二"], lan: "en"))
        let hitTrack = DemoTrack(title: "probe cache hit", artist: base.artist, artworkURL: base.artworkURL,
                                 lyrics: [], bilibiliURL: base.bilibiliURL, bvid: "BV1probeLyr01",
                                 cid: 281_001, duration: base.duration, version: base.version,
                                 lyricsTranslation: [])
        print("HARNESS lyricsCacheProbe: beat1 seeding full payload, switching track"); fflush(stdout)
        player.harnessShowTrack(hitTrack)
        await player.loadSubtitlesIfNeeded()
        let s1 = player.subtitles
        let beat1OK = s1.state == .loaded && s1.lyrics.count == 3 && s1.translations.count == 2
            && s1.timeline.cue(at: 1.0)?.text == "CC0"
        print("HARNESS lyricsCacheProbe: beat1 state=\(s1.state) lyrics=\(s1.lyrics.count) translations=\(s1.translations.count) cueText=\(s1.timeline.cue(at: 1.0)?.text ?? "nil") ok=\(beat1OK)"); fflush(stdout)
        player.note("lyrics cache probe full face lyrics=3 translations=2 cc=CC0 ok=" + String(beat1OK))
        // 词面报告先装好再呈现 (280 挂载报告先行的同款时序), sheet onAppear
        // 的幂等 load (state==.loaded 直接 return) 不二次触腿。
        player.harnessPresentLyrics()
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "281-lyrics-cache")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("281-lyrics-cache") { cont.resume() }
        }
        // 拍2: 纯 CC 载荷第二曲 (lines 空)——reset 后重走 load, 词面不回填
        // 而 CC 时间轴生效、state 照 loaded; 译文段数 0 钉死 LRC 网络回退
        // 未触发 (零网络保证的证明面)。
        player.isLyricsPresented = false
        player.subtitles.reset()
        LocalLyricsStore.save(bvid: "BV1probeLyr02", cid: 281_002, payload: .make(
            cues: [SubtitleCue(from: 0.0, to: 1.0, text: "CCB0"),
                   SubtitleCue(from: 1.0, to: 3.0, text: "CCB1")],
            lyrics: [], translations: [:], lan: "en"))
        let ccTrack = DemoTrack(title: "probe cache cc", artist: base.artist, artworkURL: base.artworkURL,
                                lyrics: [], bilibiliURL: base.bilibiliURL, bvid: "BV1probeLyr02",
                                cid: 281_002, duration: base.duration, version: base.version,
                                lyricsTranslation: [])
        print("HARNESS lyricsCacheProbe: beat2 seeding cues-only payload"); fflush(stdout)
        player.harnessShowTrack(ccTrack)
        await player.loadSubtitlesIfNeeded()
        let s2 = player.subtitles
        let beat2OK = s2.state == .loaded && s2.lyrics.isEmpty && s2.translations.isEmpty
            && s2.timeline.cue(at: 1.5)?.text == "CCB1"
        print("HARNESS lyricsCacheProbe: beat2 state=\(s2.state) lyrics=\(s2.lyrics.count) translations=\(s2.translations.count) cueText=\(s2.timeline.cue(at: 1.5)?.text ?? "nil") ok=\(beat2OK)"); fflush(stdout)
        player.note("lyrics cache probe cues-only face lyrics=0 translations=0 cc=CCB1 ok=" + String(beat2OK))
        player.harnessPresentLyrics()
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        TestHarness.writeMarker(mode: "smoke", name: "281-lyrics-cache-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("281-lyrics-cache-2") { cont.resume() }
        }
        // 还原净零: 收 sheet + 会话 reset + 载荷键双 remove + 曲面回样例头。
        player.isLyricsPresented = false
        player.subtitles.reset(keepLanguages: true)
        LocalLyricsStore.remove(bvid: "BV1probeLyr01", cid: 281_001)
        LocalLyricsStore.remove(bvid: "BV1probeLyr02", cid: 281_002)
        player.harnessShowTrack(.bilibiliSample)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("lyrics cache probe done restored")
        TestHarness.writeMarker(mode: "smoke", name: "281-lyrics-cache-restored")
        // 链尾移交 282-sleep-queue: finishSmoke 单点兜底由 282 承接。
        // (摘调用不是写注释, fa90ceb 教训。)
    }

    // 282-sleep-queue (feat 282 睡眠定时第三档播完队列停止) 尾窗:
    // 281 承接链尾。睡眠定时双拍净零 (同族 244-sleeptimer 样板):
    // 拍1 武装播完队列旗——第三臂文案 "播完队列停止" + deadline 归
    // nil 互斥面 (setSleepTimer 已钉, 此窗钉
    // 第三臂的武装方向); 拍2 分钟制定时器接管 (内部清旗)——caption
    // 回 "剩余 30 分钟" + 旗已摘的反向互斥面; 指示行住播放页
    // upNextStrip 上方 (主视图常驻, 免 sheet 呈现), 判据走 note 链。
    // 还原净零 (三臂全摘 + deadline 归 nil); 免挂流零网络窗。
    func runSleepQueueProbe() async {
        // 链门: 281 的 restored marker (双门分离契约, 不吃前一窗 ack)。
        print("HARNESS sleepQueueProbe: waiting for 281 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("281-lyrics-cache-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 拍1: 武装播完队列旗——第三臂文案 + deadline 已被互斥清空。
        player.setSleepTimer(.afterQueue)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let caption1 = player.sleepTimer.caption(at: Date())
        player.note("sleepqueue armed caption=" + (caption1 ?? "nil") + " deadlineNil=" + String(player.sleepTimer.deadline == nil) + " expected=播完队列停止 deadlineNil=true")
        TestHarness.writeMarker(mode: "smoke", name: "282-sleep-queue")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("282-sleep-queue") { cont.resume() }
        }
        // 拍2: 分钟制定时器接管 (内部清旗)——caption 回分钟面 + 旗已摘。
        player.setSleepTimer(.minutes(30))
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let caption2 = player.sleepTimer.caption(at: Date())
        player.note("sleepqueue minutes caption=" + (caption2 ?? "nil") + " queueFlag=" + String(player.sleepTimer == .afterQueue) + " expected=剩余 30 分钟 queueFlag=false")
        TestHarness.writeMarker(mode: "smoke", name: "282-sleep-queue-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("282-sleep-queue-2") { cont.resume() }
        }
        // 还原净零: 三臂全摘, deadline 归 nil, 指示行消失。
        player.setSleepTimer(.off)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let allRestored = player.sleepTimer == .off && player.presentedSheet == nil
        player.note("sleepqueue probe restored allRestored=" + String(allRestored) + " expected allRestored=true")
        TestHarness.writeMarker(mode: "smoke", name: "282-sleep-queue-restored")
        // 链尾移交 283-cache-meter (摘调用不是写注释, fa90ceb 判例)。
    }

    /// 283-cache-meter (feat 283) 尾窗: 282 承接链尾, finishSmoke 单点兜底
    /// 随本窗。本地种子零网络窗: 清流缓存后播种 4×25 MB 合成文件, 仪表节拍
    /// 走 caption/fillRatio note 判据, 还原删文件回净零。
    private func runCacheMeterProbe() async {
        // 双门深锚: 等 282 的 restored marker (重试预算按链长定标)。
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("282-sleep-queue-restored", retries: 7200) { cont.resume() }
        }
        // 残余 sheet 防御。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 净零: 清流缓存 (62 真挂载等旧窗残留), 档位回默认, 种子面确定性。
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 播种 4×26,214,400 B (25 MB)。Caches/streams 全仓唯一创建点是
        // AudioCache.download, 播种前必须自建目录 (281 判例)。
        var seeded = 0
        do {
            try FileManager.default.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
            for i in 0..<4 {
                let data = Data(count: 26_214_400)
                let name = "BV1cacheM8" + String(i) + "-28300" + String(i) + ".audio"
                try data.write(to: StreamCache.directory.appendingPathComponent(name))
                seeded += 1
            }
        } catch {
            player.note("cachemeter seed failed seeded=" + String(seeded) + " error=" + String(describing: error))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 拍1: 200 MB 档半满仪表 (caption+比例条都在)。
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let used1 = player.cacheBytesUsed
        let quota1 = player.cacheQuotaChoice
        let ratio1 = PlaybackState.CacheUsageMeter.fillRatio(usedBytes: used1, quotaBytes: quota1.bytes)
        let cap1 = PlaybackState.CacheUsageMeter.caption(
            usedLabel: StreamCache.formattedSize(used1),
            quotaLabel: quota1.rawValue == 0 ? nil : quota1.label)
        player.note("cachemeter beat1 used=" + String(used1) + " caption=" + cap1 + " ratio=" + String(format: "%.3f", ratio1 ?? -1) + " expected=已用 100.0 MB / 200 MB ratio=0.500 seeded=" + String(seeded))
        TestHarness.writeMarker(mode: "smoke", name: "283-cache-meter")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("283-cache-meter") { cont.resume() }
        }
        // 拍2: 不限档——caption 去上限段, fillRatio nil 不画条 (note 落 -1.000)。
        player.setCacheQuota(.unlimited)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let quota2 = player.cacheQuotaChoice
        let ratio2 = PlaybackState.CacheUsageMeter.fillRatio(usedBytes: player.cacheBytesUsed, quotaBytes: quota2.bytes)
        let cap2 = PlaybackState.CacheUsageMeter.caption(
            usedLabel: StreamCache.formattedSize(player.cacheBytesUsed),
            quotaLabel: quota2.rawValue == 0 ? nil : quota2.label)
        player.note("cachemeter beat2 caption=" + cap2 + " ratio=" + String(format: "%.3f", ratio2 ?? -1) + " expected=已用 100.0 MB ratio=-1.000")
        TestHarness.writeMarker(mode: "smoke", name: "283-cache-meter-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("283-cache-meter-2") { cont.resume() }
        }
        // 还原净零: 档位回默认, 删种子文件, 收 sheet。
        player.setCacheQuota(.mb200)
        for i in 0..<4 {
            let name = "BV1cacheM8" + String(i) + "-28300" + String(i) + ".audio"
            try? FileManager.default.removeItem(at: StreamCache.directory.appendingPathComponent(name))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let restored = player.cacheBytesUsed == 0 && player.cacheQuotaChoice == .mb200 && player.presentedSheet == nil
        player.note("cachemeter probe restored restored=" + String(restored) + " expected restored=true")
        TestHarness.writeMarker(mode: "smoke", name: "283-cache-meter-restored")
        // 链尾移交 284-cache-wipe (摘调用不是写注释, fa90ceb 判例)。
    }

    /// 284-cache-wipe (feat 284 缓存清除二次确认) 尾窗: 283 承接链尾,
    /// finishSmoke 单点兜底随本窗。本地种子零网络窗: 播种 2×26 MB 合成
    /// 孤儿文件, 两拍 note 判据——拍1 begin 只挂闸字节不动 (倒挂修复判
    /// 据), 拍2 取消回 nil + 确认 .orphans 真清归零, 还原净零写 marker。
    private func runCacheWipeProbe() async {
        // Serializes with 283's probe (two-gate handoff): the +3s dispatch
        // fires while 283 still holds its ack, so this probe gates on 283's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS cacheWipeProbe probe: waiting for 283 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("283-cache-meter-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 缓存 sheet 先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isCacheManagerPresented = false
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 种子 2×26_214_400 合成文件 (StreamCache.parsed 契约: 末段 dash
        // 分 bvid/cid); bvid 不在任何播放面 = 必然孤儿集。先 createDirectory
        // (281 判例: 目录全仓唯一创建点是 AudioCache.download)。
        var seeded = 0
        do {
            try FileManager.default.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
            for i in 0..<2 {
                let name = "BV1wipe28" + String(i) + "-28400" + String(i) + ".audio"
                try Data(count: 26_214_400).write(to: StreamCache.directory.appendingPathComponent(name))
                seeded += 1
            }
        } catch {
            player.note("cachewipe seed failure seeded=" + String(seeded) + " error=" + String(describing: error))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let usedSeed = player.cacheBytesUsed
        // 拍1: begin 只挂闸——pendingCacheWipe 置位且字节不动 (倒挂修复
        // 判据: 旧菜单路径此刻已清空)。
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.beginCacheWipe(.all)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let pending = player.pendingCacheWipe == .all && player.cacheBytesUsed == usedSeed && seeded == 2
        player.note("cachewipe beat1 pending=" + String(player.pendingCacheWipe == .all) + " bytesUnchanged=" + String(player.cacheBytesUsed == usedSeed) + " used=" + String(player.cacheBytesUsed) + " expected used=" + String(usedSeed) + " seeded=" + String(seeded) + " ok=" + String(pending))
        TestHarness.writeMarker(mode: "smoke", name: "284-cache-wipe")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("284-cache-wipe") { cont.resume() }
        }
        // 拍2: 取消回 nil 不动文件; 再挂 .orphans 走确认真清——孤儿集含
        // 两个种子 bvid, confirmCacheWipe 摘闸后归零。
        player.cancelCacheWipe()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let cancelled = player.pendingCacheWipe == nil && player.cacheBytesUsed == usedSeed
        player.beginCacheWipe(.orphans)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.confirmCacheWipe()
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let wiped = cancelled && player.pendingCacheWipe == nil && player.cacheBytesUsed == 0
        player.note("cachewipe beat2 cancelled=" + String(cancelled) + " used=" + String(player.cacheBytesUsed) + " expected used=0 ok=" + String(wiped))
        TestHarness.writeMarker(mode: "smoke", name: "284-cache-wipe-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("284-cache-wipe-2") { cont.resume() }
        }
        // 还原净零: 收 sheet; 闸门已空, 字节已被 confirm 清零。
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let restored = player.presentedSheet == nil && player.pendingCacheWipe == nil && player.cacheBytesUsed == 0 && player.cacheQuotaChoice == .mb200
        player.note("cachewipe probe restored restored=" + String(restored) + " expected restored=true")
        TestHarness.writeMarker(mode: "smoke", name: "284-cache-wipe-restored")
        // 链尾移交 285-queue-undo (摘调用不是写注释, fa90ceb 判例)。
    }

    /// 285-queue-undo (feat 285) 尾窗: 284 承接链尾。队列三破坏动作
    /// (清待播/清已播/去重) 补 undoable 撤销对齐——263-queue-top 同构,
    /// 一颗种子三拍: harnessSeedQueue 种 5 行免挂流队列 (playing=2,
    /// played={0,1}, upcoming={3,4}), 拍1 clearUpNext 清 upcoming
    /// (count 5→3, 撤销 pill 就地武装) → undo 复原; 拍2 clearPlayed 清
    /// played 前缀 (count 5→3, 游标重映射 2→0, keepQueueRows 语义) →
    /// undo 复原; 拍3 harnessSeedQueueWithDuplicate 重种 (row4=row0
    /// mediaID 拷贝, 准入面拒重复行故只能种子造) 走 deduplicateQueue
    /// (count 5→4 keep-first) → undo 复原。每拍动作→marker→undo→ack
    /// 同 tick 串 (undo 5s 窗判据, 263 实测 ack 往返击穿教训); 还原走
    /// harnessRestoreQueue 净零 (52 契约)。本体无网络腿。
    func runQueueUndoTripleProbe() async {
        // Serializes with 284's probe (two-gate handoff): the +3s dispatch
        // fires while 284 still holds its ack, so this probe gates on 284's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS queueUndoTripleProbe probe: waiting for 284 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("284-cache-wipe-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 队列 sheet 先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isQueuePresented = false
        // 随机态残留防御 (264 同款): isShuffle 跨窗持久, 先条件拨关,
        // played/upcoming 才在原序空间合同。
        if player.isShuffle { player.toggleShuffle() }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preState = player.harnessSnapshotQueue()
        print("HARNESS queueUndoTripleProbe probe: snapshot rows=\(player.queue.count), seeding 5-row queue"); fflush(stdout)
        player.harnessSeedQueue()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let seededCids = player.queue.map(\.cid)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1 clearUpNext: 清 upcoming {3,4}, 保留 {0,1,2}, 游标不动。
        player.clearUpNext()
        try? await Task.sleep(nanoseconds: 600_000_000)
        let order1 = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok1 = order1 == [0, 1, 2] && player.queue.count == 3 && player.queueIndex == 2 && player.queueUndoOffer != nil
        print("HARNESS queueUndoTripleProbe probe: clearUpNext order=\(order1) expected=[0, 1, 2] count=\(player.queue.count) expected=3 index=\(player.queueIndex) expected=2 armed=\(player.queueUndoOffer != nil) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("queue undo probe clearUpNext count=" + String(player.queue.count) + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "285-queue-undo")
        // undo 落 5s 窗内 (undoDismissal 过期 Task, 263 判例): 先撤销再等 ack。
        let undone1 = player.undoQueueChange()
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("285-queue-undo") { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order1b = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok1b = undone1 && order1b == [0, 1, 2, 3, 4] && player.queue.count == 5 && player.queueIndex == 2 && player.queueUndoOffer == nil
        print("HARNESS queueUndoTripleProbe probe: undo1=\(undone1) order=\(order1b) expected=[0, 1, 2, 3, 4] count=\(player.queue.count) index=\(player.queueIndex) ok=\(ok1b), writing marker"); fflush(stdout)
        player.note("queue undo probe clearUpNext undone ok=" + String(ok1b))
        TestHarness.writeMarker(mode: "smoke", name: "285-queue-undo-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("285-queue-undo-2") { cont.resume() }
        }
        // 拍2 clearPlayed: 清 played 前缀 {0,1}, 保留 {2,3,4}, 游标经
        // keepQueueRows 重映射 2→0。
        player.clearPlayed()
        try? await Task.sleep(nanoseconds: 600_000_000)
        let order2 = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok2 = order2 == [2, 3, 4] && player.queue.count == 3 && player.queueIndex == 0 && player.queueUndoOffer != nil
        print("HARNESS queueUndoTripleProbe probe: clearPlayed order=\(order2) expected=[2, 3, 4] count=\(player.queue.count) expected=3 index=\(player.queueIndex) expected=0 armed=\(player.queueUndoOffer != nil) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("queue undo probe clearPlayed count=" + String(player.queue.count) + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "285-queue-clearplayed")
        let undone2 = player.undoQueueChange()
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("285-queue-clearplayed") { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order2b = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok2b = undone2 && order2b == [0, 1, 2, 3, 4] && player.queue.count == 5 && player.queueIndex == 2 && player.queueUndoOffer == nil
        print("HARNESS queueUndoTripleProbe probe: undo2=\(undone2) order=\(order2b) expected=[0, 1, 2, 3, 4] count=\(player.queue.count) index=\(player.queueIndex) ok=\(ok2b), writing marker"); fflush(stdout)
        player.note("queue undo probe clearPlayed undone ok=" + String(ok2b))
        TestHarness.writeMarker(mode: "smoke", name: "285-queue-clearplayed-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("285-queue-clearplayed-2") { cont.resume() }
        }
        // 拍3 deduplicateQueue: 重种 row4=row0 拷贝 (准入面拒重复行,
        // 重复只能种子造), keep-first 去重剔 index 4, 游标不动。
        player.harnessSeedQueueWithDuplicate()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.deduplicateQueue()
        try? await Task.sleep(nanoseconds: 600_000_000)
        let order3 = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok3 = order3 == [0, 1, 2, 3] && player.queue.count == 4 && player.queueIndex == 2 && player.queueUndoOffer != nil
        print("HARNESS queueUndoTripleProbe probe: dedupe order=\(order3) expected=[0, 1, 2, 3] count=\(player.queue.count) expected=4 index=\(player.queueIndex) expected=2 armed=\(player.queueUndoOffer != nil) ok=\(ok3), writing marker"); fflush(stdout)
        player.note("queue undo probe dedupe count=" + String(player.queue.count) + " ok=" + String(ok3))
        TestHarness.writeMarker(mode: "smoke", name: "285-queue-dedupe")
        let undone3 = player.undoQueueChange()
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("285-queue-dedupe") { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order3b = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok3b = undone3 && order3b == [0, 1, 2, 3, 0] && player.queue.count == 5 && player.queueIndex == 2 && player.queueUndoOffer == nil
        print("HARNESS queueUndoTripleProbe probe: undo3=\(undone3) order=\(order3b) expected=[0, 1, 2, 3, 0] count=\(player.queue.count) index=\(player.queueIndex) ok=\(ok3b), writing marker"); fflush(stdout)
        player.note("queue undo probe dedupe undone ok=" + String(ok3b))
        TestHarness.writeMarker(mode: "smoke", name: "285-queue-dedupe-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("285-queue-dedupe-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → harnessRestoreQueue 写回预态 (52 契约)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = player.isQueuePresented == false && player.queueUndoOffer == nil
            && player.queue.count == (preState.rows as? [DemoTrack])?.count
        print("HARNESS queueUndoTripleProbe probe: restored rows=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1) ok=\(restored)"); fflush(stdout)
        player.note("queue undo probe restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "285-queue-undo-restored")
        // 链尾 finishSmoke 已移交 286-history-gate (摘调用, 不是写注释)。
    }

    /// 286-history-gate (feat 286 清除播放历史二次确认) 尾窗: 285 承接链尾。
    func runHistoryClearGateProbe() async {
        print("HARNESS historyClearGateProbe: waiting for 285 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("285-queue-undo-restored", retries: 7200) { cont.resume() }
        }
        player.isHistoryPresented = false
        player.isLibraryPresented = false
        player.pendingHistoryClear = false
        let oldHistory = UserDefaults.standard.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = UserDefaults.standard.object(forKey: LocalPlayHistory.picsKey)
        let oldTitles = UserDefaults.standard.object(forKey: LocalPlayHistory.titlesKey)
        let oldRecent = player.recentBvids
        let entries: [String: Double] = [
            "BV1FT30HGate0": Date(timeIntervalSinceNow: 0).timeIntervalSince1970,
            "BV1FT30HGate1": Date(timeIntervalSinceNow: -3600).timeIntervalSince1970,
            "BV1FT30HGate2": Date(timeIntervalSinceNow: -2 * 86400).timeIntervalSince1970
        ]
        LocalPlayHistory.saveTitle("Gate Track Zero", for: "BV1FT30HGate0")
        LocalPlayHistory.saveTitle("Gate Track One", for: "BV1FT30HGate1")
        LocalPlayHistory.saveTitle("Gate Track Two", for: "BV1FT30HGate2")
        player.harnessSeedHistoryPage(entries: entries)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.isHistoryPresented = true
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        player.beginHistoryClear()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let gateUp = player.pendingHistoryClear && player.isHistoryPresented
        print("HARNESS historyClearGateProbe probe: gate=\(gateUp) pending=\(String(describing: player.pendingHistoryClear)), writing marker"); fflush(stdout)
        player.note("history clear gate begin ok=" + String(gateUp))
        TestHarness.writeMarker(mode: "smoke", name: "286-history-gate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("286-history-gate") { cont.resume() }
        }
        // 拍2 cancel: 闸体退场 (confirmationDialog dismiss), 历史页原样保留。
        player.cancelHistoryClear()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cancelOk = !player.pendingHistoryClear && player.isHistoryPresented
            && LocalPlayHistory.recentBvids().count == 3
        print("HARNESS historyClearGateProbe probe: cancel pending=\(String(describing: player.pendingHistoryClear)) page=\(player.isHistoryPresented) rows=\(LocalPlayHistory.recentBvids().count) ok=\(cancelOk), writing marker"); fflush(stdout)
        player.note("history clear gate cancel ok=" + String(cancelOk))
        TestHarness.writeMarker(mode: "smoke", name: "286-history-gate-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("286-history-gate-2") { cont.resume() }
        }
        // 拍3 begin+confirm: 重挂闸再确认 (292 绿样板)——cancel 拍已摘
        // 闸, 裸 confirm 被 guard 挡住删除永不执行 (50547534765 判例)。
        player.beginHistoryClear()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.confirmHistoryClear()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cleared = !player.pendingHistoryClear
            && LocalPlayHistory.recentBvids().isEmpty
            && player.recentBvids.isEmpty
            && player.isHistoryPresented
        print("HARNESS historyClearGateProbe probe: confirm rows=\(LocalPlayHistory.recentBvids().count) expected=0 recent=\(player.recentBvids.count) expected=0 pending=\(String(describing: player.pendingHistoryClear)) ok=\(cleared), writing marker"); fflush(stdout)
        player.note("history clear gate confirm ok=" + String(cleared))
        TestHarness.writeMarker(mode: "smoke", name: "286-history-gate-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("286-history-gate-3") { cont.resume() }
        }
        // 还原净零: 关页 → defaults 三个键回写 → harnessRestoreHistoryPage
        // (镜像快照 + recentBvids 回种) → -restored marker。
        player.isHistoryPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        if let oldTitles {
            UserDefaults.standard.set(oldTitles, forKey: LocalPlayHistory.titlesKey)
        } else {
            UserDefaults.standard.removeObject(forKey: LocalPlayHistory.titlesKey)
        }
        if let oldPics {
            UserDefaults.standard.set(oldPics, forKey: LocalPlayHistory.picsKey)
        } else {
            UserDefaults.standard.removeObject(forKey: LocalPlayHistory.picsKey)
        }
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = player.pendingHistoryClear == false
            && player.isHistoryPresented == false
            && player.isLibraryPresented == false
            && player.recentBvids == oldRecent
        print("HARNESS historyClearGateProbe probe: restored ok=\(restored)"); fflush(stdout)
        player.note("history clear gate restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "286-history-gate-restored")
        // 链尾 finishSmoke 已移交 287-playlist-delete-gate (摘调用, 不是写注释)。
    }

    /// 287-playlist-delete-gate (feat 287 删除歌单二次确认) 尾窗: 286 承接链尾。
    func runPlaylistDeleteGateProbe() async {
        print("HARNESS playlistDeleteGateProbe: waiting for 286 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("286-history-gate-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 + 种子净化 (probeSortSet 同构): 先删同名残留再种,
        // createPlaylist 的 uniqueName 改名侧门才不触发, 名字精确落表。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        player.isLibraryPresented = false
        player.pendingPlaylistDelete = nil
        player.deletePlaylist("probeDeleteGate")
        let preCount = player.playlists.count
        let gateItems = [
            BiliSearchItem(bvid: "BV1FT30PGate0", title: "Gate Track Zero", author: "probe uploader",
                           durationSeconds: 305, pic: nil, play: 12000),
            BiliSearchItem(bvid: "BV1FT30PGate1", title: "Gate Track One", author: "probe uploader",
                           durationSeconds: 642, pic: nil, play: 8000),
        ]
        let gateEntries = gateItems.enumerated().map { BiliPlaylistEntry(item: $0.element, cid: UInt64(9301 + $0.offset)) }
        let gateTracks = player.playlistTracks(gateEntries)
        let seeded = player.createPlaylist(named: "probeDeleteGate", tracks: gateTracks)
        guard seeded == 2 else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            player.deletePlaylist("probeDeleteGate")
            player.note("playlist delete gate probe seed short rows=\(seeded)")
            print("HARNESS playlistDeleteGateProbe: seed short=\(seeded), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "287-playlist-delete-gate")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("287-playlist-delete-gate") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "287-playlist-delete-gate-restored")
            // 链尾 finishSmoke 已移交后续尾窗: parking 分支不再兜底
            // (摘调用不是写注释, fa90ceb 教训)。
            return
        }
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 菜单同款真路径 begin——闸挂起、歌单仍活。
        player.beginPlaylistDelete("probeDeleteGate")
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let gateUp = player.pendingPlaylistDelete == "probeDeleteGate"
            && player.playlists.contains { $0.name == "probeDeleteGate" }
        print("HARNESS playlistDeleteGateProbe probe: gate=\(gateUp) pending=\(String(describing: player.pendingPlaylistDelete)), writing marker"); fflush(stdout)
        player.note("playlist delete gate begin ok=" + String(gateUp))
        TestHarness.writeMarker(mode: "smoke", name: "287-playlist-delete-gate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("287-playlist-delete-gate") { cont.resume() }
        }
        // 拍2 cancel: 闸体退场, 歌单原样保留 (preCount+1)。
        player.cancelPlaylistDelete()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cancelOk = player.pendingPlaylistDelete == nil
            && player.playlists.contains { $0.name == "probeDeleteGate" }
            && player.playlists.count == preCount + 1
        print("HARNESS playlistDeleteGateProbe probe: cancel pending=\(String(describing: player.pendingPlaylistDelete)) rows=\(player.playlists.count) expected=\(preCount + 1) ok=\(cancelOk), writing marker"); fflush(stdout)
        player.note("playlist delete gate cancel ok=" + String(cancelOk))
        TestHarness.writeMarker(mode: "smoke", name: "287-playlist-delete-gate-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("287-playlist-delete-gate-2") { cont.resume() }
        }
        // 拍3 begin+confirm: 重挂闸再删 (292 绿样板)——cancel 拍已摘
        // 闸, 裸 confirm 被 guard 挡住删除永不执行 (50547534765 判例)。
        player.beginPlaylistDelete("probeDeleteGate")
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.confirmPlaylistDelete()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cleared = player.pendingPlaylistDelete == nil
            && !player.playlists.contains { $0.name == "probeDeleteGate" }
            && player.playlists.count == preCount
        print("HARNESS playlistDeleteGateProbe probe: confirm pending=\(String(describing: player.pendingPlaylistDelete)) rows=\(player.playlists.count) expected=\(preCount) ok=\(cleared), writing marker"); fflush(stdout)
        player.note("playlist delete gate confirm ok=" + String(cleared))
        TestHarness.writeMarker(mode: "smoke", name: "287-playlist-delete-gate-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("287-playlist-delete-gate-3") { cont.resume() }
        }
        // 还原净零: probe 歌单本就合成——confirm 已删净, 计数回 preCount
        // 即净零; 关页收窗 → -restored marker + 链尾 finishSmoke 单点。
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = player.pendingPlaylistDelete == nil
            && player.isLibraryPresented == false
            && !player.playlists.contains { $0.name == "probeDeleteGate" }
            && player.playlists.count == preCount
        print("HARNESS playlistDeleteGateProbe probe: restored rows=\(player.playlists.count) expected=\(preCount) ok=\(restored)"); fflush(stdout)
        player.note("playlist delete gate restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "287-playlist-delete-gate-restored")
        // 链尾 finishSmoke 已移交 288-group-delete-gate (摘调用, 不是写注释)。
    }

    /// 288-group-delete-gate (feat 288 删除分组二次确认) 尾窗: 287 承接链尾。
    /// 287 窗同构 284 pending 闸三拍, 换分组域: 种 probe 歌单+绑定分组
    /// (assignPlaylist), begin 证实闸挂起分组与绑定存活, cancel 证实闸摘
    /// 而绑定原样, confirm 证实绑定瓦解但歌单本体存活 (82 分组域判据:
    /// deletePlaylistGroup 只动绑定不动歌单)。组内歌单本体是合成物, 还原
    /// 净零 = 删 probe 歌单回 preCount。全链免挂流 (82 同判: 删分组不碰
    /// 播放)。
    func runGroupDeleteGateProbe() async {
        print("HARNESS groupDeleteGateProbe: waiting for 287 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("287-playlist-delete-gate-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 + 种子净化 (probeSortSet/287 同构): 分组绑定、probe 歌单
        // 的同名残留先清, createPlaylist 的 uniqueName 改名侧门才不触发。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        player.isLibraryPresented = false
        player.pendingGroupDelete = nil
        player.unassignPlaylist("probeGroupGatePlaylist")
        player.deletePlaylist("probeGroupGatePlaylist")
        player.deletePlaylistGroup("probeGroupGate")
        let preCount = player.playlists.count
        let gateItems = [
            BiliSearchItem(bvid: "BV1FT30GGate0", title: "Gate Track Zero", author: "probe uploader",
                           durationSeconds: 305, pic: nil, play: 12000),
        ]
        let gateEntries = gateItems.enumerated().map { BiliPlaylistEntry(item: $0.element, cid: UInt64(9401 + $0.offset)) }
        let gateTracks = player.playlistTracks(gateEntries)
        let seeded = player.createPlaylist(named: "probeGroupGatePlaylist", tracks: gateTracks)
        guard seeded == 1 else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            player.deletePlaylist("probeGroupGatePlaylist")
            player.deletePlaylistGroup("probeGroupGate")
            player.note("group delete gate probe seed short rows=\(seeded)")
            print("HARNESS groupDeleteGateProbe: seed short=\(seeded), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "288-group-delete-gate")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("288-group-delete-gate") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "288-group-delete-gate-restored")
            // 链尾 finishSmoke 已移交后续尾窗: parking 分支不再兜底
            // (摘调用不是写注释, fa90ceb 教训)。
            return
        }
        player.assignPlaylist("probeGroupGatePlaylist", to: "probeGroupGate")
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let boundUp = player.playlistGroups["probeGroupGatePlaylist"] == "probeGroupGate"
        // 拍1: 菜单同款真路径 begin——闸挂起, 分组绑定与歌单本体存活。
        player.beginGroupDelete("probeGroupGate")
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let gateUp = player.pendingGroupDelete == "probeGroupGate" && boundUp
            && player.playlists.contains { $0.name == "probeGroupGatePlaylist" }
        print("HARNESS groupDeleteGateProbe probe: gate=\(gateUp) pending=\(String(describing: player.pendingGroupDelete)), writing marker"); fflush(stdout)
        player.note("group delete gate begin ok=" + String(gateUp))
        TestHarness.writeMarker(mode: "smoke", name: "288-group-delete-gate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("288-group-delete-gate") { cont.resume() }
        }
        // 拍2 cancel: 闸体退场, 分组绑定原样保留。
        player.cancelGroupDelete()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cancelOk = player.pendingGroupDelete == nil
            && player.playlistGroups["probeGroupGatePlaylist"] == "probeGroupGate"
            && player.playlists.count == preCount + 1
        print("HARNESS groupDeleteGateProbe probe: cancel pending=\(String(describing: player.pendingGroupDelete)) bound=\(player.playlistGroups["probeGroupGatePlaylist"] ?? "nil") ok=\(cancelOk), writing marker"); fflush(stdout)
        player.note("group delete gate cancel ok=" + String(cancelOk))
        TestHarness.writeMarker(mode: "smoke", name: "288-group-delete-gate-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("288-group-delete-gate-2") { cont.resume() }
        }
        // 拍3 begin+confirm: 重挂闸再删 (292 绿样板)——cancel 拍已摘
        // 闸, 裸 confirm 被 guard 挡住删除永不执行 (50547534765 判例)。
        // 绑定瓦解、组退场, 但歌单本体存活 (分组域与 287 歌单域的分界判据)。
        player.beginGroupDelete("probeGroupGate")
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.confirmGroupDelete()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let confirmed = player.pendingGroupDelete == nil
            && player.playlistGroups["probeGroupGatePlaylist"] == nil
            && !LocalPlaylistGroupStore.names().contains("probeGroupGate")
            && player.playlists.contains { $0.name == "probeGroupGatePlaylist" }
            && player.playlists.count == preCount + 1
        print("HARNESS groupDeleteGateProbe probe: confirm pending=\(String(describing: player.pendingGroupDelete)) bound=\(player.playlistGroups["probeGroupGatePlaylist"] ?? "nil") rows=\(player.playlists.count) expected=\(preCount + 1) ok=\(confirmed), writing marker"); fflush(stdout)
        player.note("group delete gate confirm ok=" + String(confirmed))
        TestHarness.writeMarker(mode: "smoke", name: "288-group-delete-gate-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("288-group-delete-gate-3") { cont.resume() }
        }
        // 还原净零: probe 歌单是合成物, 删净回 preCount; 关页收窗
        // → -restored marker + 链尾 finishSmoke 单点 (287 移交至此)。
        player.deletePlaylist("probeGroupGatePlaylist")
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = player.pendingGroupDelete == nil
            && player.isLibraryPresented == false
            && !player.playlists.contains { $0.name == "probeGroupGatePlaylist" }
            && player.playlists.count == preCount
            && !LocalPlaylistGroupStore.names().contains("probeGroupGate")
        print("HARNESS groupDeleteGateProbe probe: restored rows=\(player.playlists.count) expected=\(preCount) ok=\(restored)"); fflush(stdout)
        player.note("group delete gate restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "288-group-delete-gate-restored")
        // 链尾 finishSmoke 已移交 289 窗 (摘调用不是写注释, fa90ceb 教训)。
    }

    /// 288 窗同构 284 pending 闸三拍, 换搜索历史域: 289 清除搜索记录二
    /// 次确认。域住在 LocalSearchHistory 静态 store (UserDefaults), 免 UI
    /// 腿——begin/cancel/confirm 全走 model 闸门, 判据读 store 行数。跨
    /// launch 残留防御: 开头 clearAll 再种 (smoke-seed-userdefaults 判
    /// 例), 种子词全合成。confirm 后 store 空 = 破坏面成立; 还原净零 =
    /// clearAll 幂等收尾。
    func runSearchHistoryClearGateProbe() async {
        print("HARNESS searchHistoryClearGateProbe: waiting for 288 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("288-group-delete-gate-restored", retries: 7200) { cont.resume() }
        }
        let oldHistory = searchHistory.terms
        searchHistory.confirmingTerms = false
        searchHistory.terms = ["probeGateAlpha", "probeGateBeta", "probeGateGamma"]
        let seededCount = LocalSearchHistory.all().count
        guard seededCount == 3 else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            searchHistory.terms = oldHistory
            player.note("search history clear gate probe seed short rows=\(seededCount)")
            print("HARNESS searchHistoryClearGateProbe: seed short=\(seededCount), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "289-search-history-clear-gate")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("289-search-history-clear-gate") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "289-search-history-clear-gate-restored")
            return
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 菜单同款真路径 begin——闸挂起, 历史三行存活。
        searchHistory.confirmingTerms = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let gateUp = searchHistory.confirmingTerms
            && LocalSearchHistory.all().count == 3
        print("HARNESS searchHistoryClearGateProbe probe: gate=\(gateUp) pending=\(searchHistory.confirmingTerms), writing marker"); fflush(stdout)
        player.note("search history clear gate begin ok=" + String(gateUp))
        TestHarness.writeMarker(mode: "smoke", name: "289-search-history-clear-gate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("289-search-history-clear-gate") { cont.resume() }
        }
        // 拍2 cancel: 闸体退场, 历史原样保留。
        searchHistory.confirmingTerms = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cancelOk = searchHistory.confirmingTerms == false
            && LocalSearchHistory.all().count == 3
        print("HARNESS searchHistoryClearGateProbe probe: cancel pending=\(searchHistory.confirmingTerms) rows=\(LocalSearchHistory.all().count) ok=\(cancelOk), writing marker"); fflush(stdout)
        player.note("search history clear gate cancel ok=" + String(cancelOk))
        TestHarness.writeMarker(mode: "smoke", name: "289-search-history-clear-gate-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("289-search-history-clear-gate-2") { cont.resume() }
        }
        // 拍3 begin+confirm: 重挂闸再清 (292 绿样板)——cancel 拍已摘
        // 闸, 裸 confirm 被 guard 挡住清空永不执行 (50547534765 判例)。
        searchHistory.confirmingTerms = true
        try? await Task.sleep(nanoseconds: 500_000_000)
        searchHistory.clearTerms()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let confirmed = searchHistory.confirmingTerms == false
            && LocalSearchHistory.all().isEmpty
        print("HARNESS searchHistoryClearGateProbe probe: confirm pending=\(searchHistory.confirmingTerms) rows=\(LocalSearchHistory.all().count) ok=\(confirmed), writing marker"); fflush(stdout)
        player.note("search history clear gate confirm ok=" + String(confirmed))
        TestHarness.writeMarker(mode: "smoke", name: "289-search-history-clear-gate-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("289-search-history-clear-gate-3") { cont.resume() }
        }
        searchHistory.termUndo.snapshot = nil
        searchHistory.terms = oldHistory
        let restored = !searchHistory.confirmingTerms && LocalSearchHistory.all() == oldHistory
        print("HARNESS searchHistoryClearGateProbe probe: restored rows=\(LocalSearchHistory.all().count) ok=\(restored)"); fflush(stdout)
        player.note("search history clear gate restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "289-search-history-clear-gate-restored")
        // 链尾 finishSmoke 已移交 290 窗 (摘调用不是写注释, fa90ceb 教训)。
    }

    /// 288 窗同构 284 pending 闸三拍, 换下载队列清空域: 290 清空下载队列
    /// 二次确认。域住在 model smartQueue (275 downloadQueue 直投影), 免 UI
    /// 腿免网络腿——种子 bvid "0"/cid 0 永不挂载 (275 判例), 排水循环不踢
    /// (smokeSeedDownloadQueue 只写不 kick)。begin/cancel/confirm 全走
    /// model 闸门, 判据读 pending 旗与队列计数。种子全合成 ASCII。
    /// confirm 后队列空 = 破坏面成立; 还原净零 = smokeSeed 空集幂等收尾。
    func runDownloadQueueClearGateProbe() async {
        print("HARNESS downloadQueueClearProbe: waiting for 289 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("289-search-history-clear-gate-restored", retries: 7200) { cont.resume() }
        }
        // 跨 launch 残留净化 + 闸旗复位 (probeSortSet/289 同构)。
        player.pendingDownloadQueueClear = false
        let base = DemoTrack.bilibiliSample
        let dlTitles = ["dlqone", "dlqtwo", "dlqthree"]
        let seedRows: [DemoTrack] = (1...3).map { i in
            let title = dlTitles[i - 1]
            return DemoTrack(title: title,
                      artist: base.artist,
                      artworkURL: base.artworkURL,
                      lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL,
                      bvid: "0", cid: UInt64(i),
                      duration: base.duration,
                      version: base.version,
                      lyricsTranslation: base.lyricsTranslation)
        }
        player.smokeSeedDownloadQueue(seedRows)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let seededCount = player.downloadQueue.count
        guard seededCount == 3 else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            player.smokeSeedDownloadQueue([])
            player.note("download queue clear gate probe seed short rows=\(seededCount)")
            print("HARNESS downloadQueueClearProbe: seed short=\(seededCount), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "290-download-queue-clear-gate")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("290-download-queue-clear-gate") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "290-download-queue-clear-gate-restored")
            // 链尾移交 292: parking 分支不再兜底 (fa90ceb 判例——摘调用)。
            return
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 菜单同款真路径 begin——闸挂起, 队列三行存活。
        player.beginDownloadQueueClear()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let gateUp = player.pendingDownloadQueueClear
            && player.downloadQueue.count == 3
        print("HARNESS downloadQueueClearProbe probe: gate=\(gateUp) pending=\(player.pendingDownloadQueueClear), writing marker"); fflush(stdout)
        player.note("download queue clear gate begin ok=" + String(gateUp))
        TestHarness.writeMarker(mode: "smoke", name: "290-download-queue-clear-gate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("290-download-queue-clear-gate") { cont.resume() }
        }
        // 拍2 cancel: 闸体退场, 队列原样保留。
        player.cancelDownloadQueueClear()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cancelOk = player.pendingDownloadQueueClear == false
            && player.downloadQueue.count == 3
        print("HARNESS downloadQueueClearProbe probe: cancel pending=\(player.pendingDownloadQueueClear) rows=\(player.downloadQueue.count) ok=\(cancelOk), writing marker"); fflush(stdout)
        player.note("download queue clear gate cancel ok=" + String(cancelOk))
        TestHarness.writeMarker(mode: "smoke", name: "290-download-queue-clear-gate-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("290-download-queue-clear-gate-2") { cont.resume() }
        }
        // 拍3 begin+confirm: 重挂闸再清 (292 绿样板)——cancel 拍已摘
        // 闸, 裸 confirm 被 guard 挡住清空永不执行 (50547534765 判例)。
        player.beginDownloadQueueClear()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.confirmDownloadQueueClear()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let confirmed = player.pendingDownloadQueueClear == false
            && player.downloadQueue.isEmpty
        print("HARNESS downloadQueueClearProbe probe: confirm pending=\(player.pendingDownloadQueueClear) rows=\(player.downloadQueue.count) ok=\(confirmed), writing marker"); fflush(stdout)
        player.note("download queue clear gate confirm ok=" + String(confirmed))
        TestHarness.writeMarker(mode: "smoke", name: "290-download-queue-clear-gate-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("290-download-queue-clear-gate-3") { cont.resume() }
        }
        // 还原净零: 队列已空, 空集 smokeSeed 幂等收尾 (paused 复位 false);
        // 本窗零 UI 腿无需关页。收窗 → -restored marker + 链尾 finishSmoke
        // 单点 (289 移交至此)。
        player.smokeSeedDownloadQueue([])
        let restored = player.pendingDownloadQueueClear == false
            && player.downloadQueue.isEmpty
        print("HARNESS downloadQueueClearProbe probe: restored rows=\(player.downloadQueue.count) ok=\(restored)"); fflush(stdout)
        player.note("download queue clear gate restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "290-download-queue-clear-gate-restored")
        // 链尾移交 291: finishSmoke 单点随 291 尾窗 (fa90ceb 判例——只写
        // 注释不摘调用会抢跑杀链)。
    }

    /// 290 窗同构换失败重试域: 291 下载失败清单与重试。域住在 model
    /// downloadFailures (291 会话级落账), 免 UI 腿免网络腿——种子 bvid
    /// "0" 合成行零挂载, 且重试前先 setDownloadQueuePaused(true) 门住
    /// 排水腿 (retryFailedDownloads 会踢 startSmartDownloadsIfAllowed,
    /// 暂停旗使 guard 零声息返回, 队列计数照样推进 = 建设性回队判据),
    /// 还原走 smokeSeedDownloadQueue([]) 复位暂停旗。三拍: 拍1 种 3 行
    /// 失败清单存活; 拍2 单条重试 1 行回队清单剩 2; 拍3 重试全部清单
    /// 清空队列 3 行。种子全合成 ASCII。
    func runDownloadFailureRetryProbe() async {
        print("HARNESS downloadFailureRetryProbe: waiting for 290 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("290-download-queue-clear-gate-restored", retries: 7200) { cont.resume() }
        }
        // 跨 launch 残留净化 (probeSortSet/290 同构): 清单/队列/闸旗全净零。
        player.smokeSeedDownloadFailures([])
        player.smokeSeedDownloadQueue([])
        player.pendingDownloadQueueClear = false
        // 门住排水腿: 重试回队会踢排水循环, 暂停旗使其零声息返回。
        player.setDownloadQueuePaused(true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let base = DemoTrack.bilibiliSample
        let failTitles = ["dfailone", "dfailtwo", "dfailthree"]
        let seedRows: [DemoTrack] = (1...3).map { i in
            let title = failTitles[i - 1]
            return DemoTrack(title: title,
                      artist: base.artist,
                      artworkURL: base.artworkURL,
                      lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL,
                      bvid: "0", cid: UInt64(i),
                      duration: base.duration,
                      version: base.version,
                      lyricsTranslation: base.lyricsTranslation)
        }
        player.smokeSeedDownloadFailures(seedRows)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let seededCount = player.downloadFailures.count
        guard seededCount == 3 else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            player.smokeSeedDownloadFailures([])
            player.smokeSeedDownloadQueue([])
            player.note("download failure retry probe seed short rows=\(seededCount)")
            print("HARNESS downloadFailureRetryProbe: seed short=\(seededCount), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "291-download-failure-retry")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("291-download-failure-retry") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "291-download-failure-retry-restored")
            // 链尾移交 292: parking 分支不再兜底 (fa90ceb 判例——摘调用)。
            return
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 失败清单 3 行存活, 队列空。
        let seeded = player.downloadFailures.count == 3 && player.downloadQueue.isEmpty
        print("HARNESS downloadFailureRetryProbe probe: seed fails=\(player.downloadFailures.count) queue=\(player.downloadQueue.count) ok=\(seeded), writing marker"); fflush(stdout)
        player.note("download failure retry seed ok=" + String(seeded))
        TestHarness.writeMarker(mode: "smoke", name: "291-download-failure-retry")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("291-download-failure-retry") { cont.resume() }
        }
        // 拍2: 单条重试——1 行回队 (暂停旗门住真下载), 清单剩 2。
        let first = player.downloadFailures[0]
        player.retryFailedDownload(first)
        try? await Task.sleep(nanoseconds: 800_000_000)
        let singleOk = player.downloadQueue.count == 1 && player.downloadFailures.count == 2
        print("HARNESS downloadFailureRetryProbe probe: single queue=\(player.downloadQueue.count) fails=\(player.downloadFailures.count) ok=\(singleOk), writing marker"); fflush(stdout)
        player.note("download failure retry single ok=" + String(singleOk))
        TestHarness.writeMarker(mode: "smoke", name: "291-download-failure-retry-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("291-download-failure-retry-2") { cont.resume() }
        }
        // 拍3: 重试全部——清单清空, 队列 3 行 (单条拍那行已有着落被摘)。
        player.retryFailedDownloads()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let allOk = player.downloadFailures.isEmpty && player.downloadQueue.count == 3
        print("HARNESS downloadFailureRetryProbe probe: all fails=\(player.downloadFailures.count) queue=\(player.downloadQueue.count) ok=\(allOk), writing marker"); fflush(stdout)
        player.note("download failure retry all ok=" + String(allOk))
        TestHarness.writeMarker(mode: "smoke", name: "291-download-failure-retry-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("291-download-failure-retry-3") { cont.resume() }
        }
        // 还原净零: 清单空集 + 空队列 smokeSeed 幂等收尾 (复位暂停旗);
        // 本窗零 UI 腿无需关页。收窗 → -restored marker + 链尾 finishSmoke
        // 单点 (290 移交至此)。
        player.smokeSeedDownloadFailures([])
        player.smokeSeedDownloadQueue([])
        let restored = player.downloadFailures.isEmpty && player.downloadQueue.isEmpty
        print("HARNESS downloadFailureRetryProbe probe: restored fails=\(player.downloadFailures.count) queue=\(player.downloadQueue.count) ok=\(restored)"); fflush(stdout)
        player.note("download failure retry restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "291-download-failure-retry-restored")
        // 链尾 finishSmoke 已移交 292-merge-delete-gate (摘调用, 不是写注释)。
    }

    /// 292-merge-delete-gate (feat 292 合并歌单删除确认) 尾窗: 291 承接链尾。
    /// 域住在 model pendingMergeDelete 闸 + 合并 sheet 确认键挂闸路径,
    /// 免 UI 腿免网络腿——种子两份 ASCII 合成歌单 (createPlaylist 直落
    /// store, 287 同构防残留先删同名), bvid 互异 (源 Src0/Src1, 目标
    /// Tgt0)。三拍: 拍1 begin 闸挂起 (gate 携带源/目标名, 两份本体存活);
    /// 拍2 cancel 闸退场两份原样; 拍3 begin+confirm 真合并——源退场、
    /// 目标 3 行、歌单总数 preCount+1 (preCount=播种前锚)。还原删目标歌单回到 preCount 净零。
    func runMergeDeleteGateProbe() async {
        print("HARNESS mergeDeleteGateProbe: waiting for 291 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("291-download-failure-retry-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 + 种子净化 (287 同构): 先删同名残留再种, 闸旗净零。
        player.pendingMergeDelete = nil
        player.deletePlaylist("probeMergeSrc")
        player.deletePlaylist("probeMergeTgt")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preCount = player.playlists.count
        let base = DemoTrack.bilibiliSample
        func gateRow(_ bvid: String, _ cid: UInt64, _ title: String) -> DemoTrack {
            DemoTrack(title: title,
                      artist: base.artist,
                      artworkURL: base.artworkURL,
                      lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL,
                      bvid: bvid, cid: cid,
                      duration: base.duration,
                      version: base.version,
                      lyricsTranslation: base.lyricsTranslation)
        }
        let srcRows = [
            gateRow("BV1FT30MSrc0", 9301, "Merge Gate Source Zero"),
            gateRow("BV1FT30MSrc1", 9302, "Merge Gate Source One"),
        ]
        let tgtRows = [gateRow("BV1FT30MTgt0", 9303, "Merge Gate Target Zero")]
        let seededSrc = player.createPlaylist(named: "probeMergeSrc", tracks: srcRows)
        let seededTgt = player.createPlaylist(named: "probeMergeTgt", tracks: tgtRows)
        guard seededSrc == 2 && seededTgt == 1 else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            player.deletePlaylist("probeMergeSrc")
            player.deletePlaylist("probeMergeTgt")
            player.note("merge delete gate probe seed short src=\(seededSrc) tgt=\(seededTgt)")
            print("HARNESS mergeDeleteGateProbe: seed short=\(seededSrc)/\(seededTgt), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "292-merge-delete-gate")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("292-merge-delete-gate") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "292-merge-delete-gate-restored")
            // 链尾移交 293: parking 分支不再兜底 (fa90ceb 判例——摘调用)。
            return
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 本窗零 UI 腿无需关页。
        // 拍1: 合并 sheet 确认键真路径 begin——闸挂起, 携带源/目标名。
        player.beginMergeDelete(from: "probeMergeSrc", into: "probeMergeTgt")
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let gate = player.pendingMergeDelete
        let gateUp = gate != nil
            && gate?.from == "probeMergeSrc"
            && gate?.into == "probeMergeTgt"
            && player.playlistTracks(name: "probeMergeSrc").count == 2
            && player.playlistTracks(name: "probeMergeTgt").count == 1
        print("HARNESS mergeDeleteGateProbe probe: gate=\(gateUp) pending=\(String(describing: gate)), writing marker"); fflush(stdout)
        player.note("merge delete gate begin ok=" + String(gateUp))
        TestHarness.writeMarker(mode: "smoke", name: "292-merge-delete-gate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("292-merge-delete-gate") { cont.resume() }
        }
        // 拍2 cancel: 闸退场, 两份歌单原样。
        player.cancelMergeDelete()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cancelOk = player.pendingMergeDelete == nil
            && player.playlistTracks(name: "probeMergeSrc").count == 2
            && player.playlistTracks(name: "probeMergeTgt").count == 1
        print("HARNESS mergeDeleteGateProbe probe: cancel pending=\(String(describing: player.pendingMergeDelete)) src=\(player.playlistTracks(name: "probeMergeSrc").count) tgt=\(player.playlistTracks(name: "probeMergeTgt").count) ok=\(cancelOk), writing marker"); fflush(stdout)
        player.note("merge delete gate cancel ok=" + String(cancelOk))
        TestHarness.writeMarker(mode: "smoke", name: "292-merge-delete-gate-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("292-merge-delete-gate-2") { cont.resume() }
        }
        // 拍3 begin+confirm: 闸先摘再真合并 (284 判例)——源退场、目标
        // 吞并 3 行、歌单总数 preCount+1 (preCount 是播种前锚: 种子 +2
        // 合并退源 -1, 11650/11751 同族样板)。
        player.beginMergeDelete(from: "probeMergeSrc", into: "probeMergeTgt")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let mergedRows = player.confirmMergeDelete()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let confirmed = player.pendingMergeDelete == nil
            && player.playlists.contains { $0.name == "probeMergeSrc" } == false
            && player.playlistTracks(name: "probeMergeTgt").count == 3
            && player.playlists.count == preCount + 1
        print("HARNESS mergeDeleteGateProbe probe: confirm rows=\(mergedRows) src=\(player.playlists.contains { $0.name == "probeMergeSrc" }) tgt=\(player.playlistTracks(name: "probeMergeTgt").count) count=\(player.playlists.count)/\(preCount + 1) ok=\(confirmed), writing marker"); fflush(stdout)
        player.note("merge delete gate confirm ok=" + String(confirmed))
        TestHarness.writeMarker(mode: "smoke", name: "292-merge-delete-gate-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("292-merge-delete-gate-3") { cont.resume() }
        }
        // 还原净零: 删目标歌单回到 preCount (源已随合并退场), 闸旗兜底
        // 净零; 本窗零 UI 腿无需关页。收窗 → -restored marker + 链尾
        // finishSmoke 单点 (291 移交至此)。
        player.deletePlaylist("probeMergeTgt")
        player.pendingMergeDelete = nil
        let restored = player.pendingMergeDelete == nil
            && player.playlists.count == preCount
        print("HARNESS mergeDeleteGateProbe probe: restored count=\(player.playlists.count)/\(preCount) ok=\(restored)"); fflush(stdout)
        player.note("merge delete gate restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "292-merge-delete-gate-restored")
        // 链尾移交 293: finishSmoke 已摘 (fa90ceb 判例, 293 承接单点)。
    }

    /// 293-failure-manual-clear (feat 293 下载失败清单手动清除) 尾窗:
    /// 292 承接链尾。纯 model 域免挂流窗——种子走 smokeSeedDownloadFailures
    /// (291 同构 3 行合成失败, bvid "0" cid 1-3 零挂载), 三拍: 拍1 种 3 行
    /// 存活; 拍2 removeDownloadFailure 单条摘出「不再重试」——恰剩两条、
    /// 目标行蒸发、旁行无损; 拍3 clearDownloadFailures 整段清空——清单净
    /// 零。还原种子 [] 幂等收尾 (失败清单不持久, 会话级账面)。门走 292
    /// restored marker, parking 契约兜底。
    func runFailureManualClearProbe() async {
        print("HARNESS failureManualClearProbe: waiting for 292 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("292-merge-delete-gate-restored", retries: 7200) { cont.resume() }
        }
        // 跨 launch 残留净化 (291 同构): 失败清单净零起步。
        player.smokeSeedDownloadFailures([])
        try? await Task.sleep(nanoseconds: 500_000_000)
        let base = DemoTrack.bilibiliSample
        let seedRows: [DemoTrack] = (1...3).map { i in
            DemoTrack(title: "dfail" + ["one", "two", "three"][i - 1],
                      artist: base.artist,
                      artworkURL: base.artworkURL,
                      lyrics: base.lyrics,
                      bilibiliURL: base.bilibiliURL,
                      bvid: "0", cid: UInt64(i),
                      duration: base.duration,
                      version: base.version,
                      lyricsTranslation: base.lyricsTranslation)
        }
        player.smokeSeedDownloadFailures(seedRows)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let seededCount = player.downloadFailures.count
        guard seededCount == 3 else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            player.smokeSeedDownloadFailures([])
            player.note("failure manual clear probe seed short rows=\(seededCount)")
            print("HARNESS failureManualClearProbe: seed short=\(seededCount), parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "293-failure-manual-clear")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("293-failure-manual-clear") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "293-failure-manual-clear-restored")
            // 链尾 finishSmoke 已移交 294 窗 (摘调用不是写注释, fa90ceb 判例)。
            return
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 失败清单 3 行存活。
        let seeded = player.downloadFailures.count == 3
        print("HARNESS failureManualClearProbe probe: seed fails=\(player.downloadFailures.count) ok=\(seeded), writing marker"); fflush(stdout)
        player.note("failure manual clear seed ok=" + String(seeded))
        TestHarness.writeMarker(mode: "smoke", name: "293-failure-manual-clear")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("293-failure-manual-clear") { cont.resume() }
        }
        // 拍2: 单条摘出「不再重试」——恰剩两条, 目标行蒸发, 旁行无损。
        player.removeDownloadFailure(seedRows[1])
        try? await Task.sleep(nanoseconds: 800_000_000)
        let remain = player.downloadFailures.map(\.title)
        let singleOk = player.downloadFailures.count == 2
            && !remain.contains("dfailtwo")
            && remain.contains("dfailone")
            && remain.contains("dfailthree")
        print("HARNESS failureManualClearProbe probe: remove remain=\(remain.joined(separator: ",")) ok=\(singleOk), writing marker"); fflush(stdout)
        player.note("failure manual clear remove ok=" + String(singleOk))
        TestHarness.writeMarker(mode: "smoke", name: "293-failure-manual-clear-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("293-failure-manual-clear-2") { cont.resume() }
        }
        // 拍3: 整段清空——清单净零。
        player.clearDownloadFailures()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cleared = player.downloadFailures.isEmpty
        print("HARNESS failureManualClearProbe probe: clear fails=\(player.downloadFailures.count) ok=\(cleared), writing marker"); fflush(stdout)
        player.note("failure manual clear wipe ok=" + String(cleared))
        TestHarness.writeMarker(mode: "smoke", name: "293-failure-manual-clear-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("293-failure-manual-clear-3") { cont.resume() }
        }
        // 还原净零: 种子 [] 幂等收尾 (失败清单不持久, 会话级账面)。
        // 收窗 → -restored marker + 链尾 finishSmoke 单点 (292 移交至此)。
        player.smokeSeedDownloadFailures([])
        let restored = player.downloadFailures.isEmpty
        print("HARNESS failureManualClearProbe probe: restored fails=\(player.downloadFailures.count) ok=\(restored)"); fflush(stdout)
        player.note("failure manual clear restored ok=" + String(restored))
        TestHarness.writeMarker(mode: "smoke", name: "293-failure-manual-clear-restored")
        // 链尾 finishSmoke 已移交 294 窗 (摘调用不是写注释, fa90ceb 判例)。
    }

    /// 294-liked-batch-unlike (feat 294 喜欢页搜索+批量移出) 尾窗: 293 承接
    /// 链尾。66 喜欢页同构种子 (清赞 → 队列快照 → harnessSeedLikedQueue 3 行
    /// 真 cid → toggleLike 0→1→2 最新在前), 呈现前布 harnessLikedSearchQuery
    /// "like" + harnessLikedBatchDrill, onAppear 一次吃下 (query 筛选 +
    /// isSelecting 多选 + matches.prefix(2) 预选 BVlike2/BVlike1)。拍1 冻结
    /// 筛选+多选面; 拍2 fire 批量移出真闸 (318: begin+confirm 同刻, 本体只
    /// 经 pendingLikedBatchUnlike 闸门执行) 批量摘 2 行, 模型面 assert
    /// 幸存 ["BVlike0"] (likedBvids 是 Set, count/contains 判据) + 磁盘镜像
    /// LocalLikeStore.ordered(); 拍3 sheet 旗 false→sleep→true 重呈现净页
    /// (query 旗先行 nil 化防 onAppear 二次吃, 幸存行无筛选无多选)。还原 66
    /// 同构: harnessClearLikes + harnessRestoreQueue 快照净零, restore 不走
    /// recordPlay (计数污染判例)。本体零网络腿 (页内 refreshLikedFromBilibili
    /// 在 CI 恒空转, 66 判例)。退化种子 parking 契约兜底; 链尾 finishSmoke
    /// 单点 (293 移交至此, fa90ceb 摘调用判例)。
    func runLikedBatchUnlikeProbe() async {
        print("HARNESS likedBatchUnlikeProbe probe: waiting for 293 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("293-failure-manual-clear-restored", retries: 7200) { cont.resume() }
        }
        player.harnessClearLikes()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // Toggle in 0→1→2 order: the store is newest-first, so matches.prefix(2)
        // preselects BVlike2/BVlike1 (the drill arms exactly those two).
        player.toggleLike(bvid: "BVlike0")
        player.toggleLike(bvid: "BVlike1")
        player.toggleLike(bvid: "BVlike2")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let likesOK = player.likedBvids.count == 3
            && LocalLikeStore.ordered() == ["BVlike2", "BVlike1", "BVlike0"]
        // 呈现前布旗: onAppear 一次吃下 query + drill (isSelecting + 前缀 2 预选)。
        player.harnessLikedSearchQuery = "like"
        player.harnessLikedBatchDrill = true
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.isLikedPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.note("liked batch unlike probe likes=\(likesOK) page=\(player.isLikedPresented)")
        print("HARNESS likedBatchUnlikeProbe probe: likes=\(likesOK), drilled, writing marker"); fflush(stdout)
        guard likesOK, player.isLikedPresented else {
            // Parking contract (72 同构): a degenerate seed still owes the
            // restored marker and, as chain tail, the finalizer.
            player.harnessClearLikes()
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "294-liked-batch-unlike")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("294-liked-batch-unlike") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "294-liked-batch-unlike-restored")
            // 链尾移交 295-cache-batch-delete (摘调用不是写注释, fa90ceb 判例)。
            return
        }
        TestHarness.writeMarker(mode: "smoke", name: "294-liked-batch-unlike")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("294-liked-batch-unlike") { cont.resume() }
        }
        // 拍2: fire → onChange 批量移出真闸 (begin+confirm 同刻) 批量摘出
        // 预选 2 行 (checked = matches ∩ selection = BVlike2/BVlike1),
        // 只留 BVlike0。
        player.harnessLikedUnlikeFire = true
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let unlikeOK = player.likedBvids.count == 1
            && player.likedBvids.contains("BVlike0")
            && LocalLikeStore.ordered() == ["BVlike0"]
        player.note("liked batch unlike fired ok=\(unlikeOK) remain=\(LocalLikeStore.ordered().joined(separator: ","))")
        print("HARNESS likedBatchUnlikeProbe probe: unlike=\(unlikeOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "294-liked-batch-unlike-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("294-liked-batch-unlike-2") { cont.resume() }
        }
        // 拍3: sheet 旗 false→sleep→true 重呈现净页 (sheet 独立呈现上下文
        // 判例); query 旗先行 nil 化防 onAppear 二次吃, 幸存行无筛选无多选。
        player.harnessLikedSearchQuery = nil
        player.isLikedPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.isLikedPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let survivorOK = player.likedBvids.count == 1
            && player.likedBvids.contains("BVlike0")
            && player.harnessLikedBatchDrill == false
            && player.harnessLikedUnlikeFire == false
        player.note("liked batch unlike survivor ok=\(survivorOK)")
        print("HARNESS likedBatchUnlikeProbe probe: survivor=\(survivorOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "294-liked-batch-unlike-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("294-liked-batch-unlike-3") { cont.resume() }
        }
        // 还原净零: 清赞 + 队列快照复原 (66 同构, restore 不走 recordPlay)。
        player.harnessClearLikes()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        let restored = player.likedBvids.isEmpty
        player.note("liked batch unlike restored ok=\(restored)")
        print("HARNESS likedBatchUnlikeProbe probe: restored likes=\(player.likedBvids.count) ok=\(restored)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "294-liked-batch-unlike-restored")
        // 链尾移交 295-cache-batch-delete (摘调用不是写注释, fa90ceb 判例)。
    }

    /// 295-cache-batch-delete (feat 295 缓存页多选+批量删除) 尾窗: 294
    /// 承接链尾, finishSmoke 单点兜底随本窗。284-cache-wipe 同构本地窗
    /// (文件域零网络腿): 三份 1MB 合成缓存经 StreamCache 落盘后
    /// refreshCacheStats 进 summaries, 呈现前布 harnessCacheSelectDrill
    /// (CacheView onAppear 一次吃下: 多选+前两行预选), 四 marker 三拍
    /// 双门——拍1 冻结多选面 (checked 口径=2); 拍2 begin 只挂闸字节不动
    /// (284 判据) → cancel 回 nil 字节不动 → begin→confirm 真删 (bytes
    /// 只剩第三份 1MB); 拍3 sheet 旗 false→sleep→true 重呈现净页
    /// (sheet 独立呈现上下文判例), pending 恒空+drill 旗不复活。还原
    /// 净零: clearStreamCache 清盘+限额回 mb200 (种子进门前先清盘,
    /// 284 同构 residual 防御)。
    private func runCacheBatchDeleteProbe() async {
        // Serializes with 294's probe (two-gate handoff): the +3s dispatch
        // fires while 294 still holds its ack, so this probe gates on 294's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS cacheBatchDeleteProbe probe: waiting for 294 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("294-liked-batch-unlike-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 + 种子门前清盘 (284 同构): 配额回 mb200 保证自动淘汰
        // 腿不吃种子, 清盘只动文件域零网络腿。
        player.isCacheManagerPresented = false
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 种子三份 1MB 合成缓存 (StreamCache.parsed 契约: 文件名末段
        // dash 分 bvid/cid)。先 createDirectory (281 判例: 目录全仓唯一
        // 创建点是 AudioCache.download)。
        var seeded = 0
        do {
            try FileManager.default.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
            for i in 1...3 {
                let name = "BV1sel29" + String(i) + "-2950" + String(i) + ".audio"
                try Data(count: 1_048_576).write(to: StreamCache.directory.appendingPathComponent(name))
                seeded += 1
            }
        } catch {
            player.note("cachebatchdelete seed failure seeded=" + String(seeded) + " error=" + String(describing: error))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seededOK = player.cachedTracks.count == 3 && player.cacheBytesUsed == 3 * 1_048_576
        // 呈现前布 drill 旗 (60/294 同构): CacheView onAppear 一次吃下
        // 多选+前两行预选, 吃完自清旗。
        player.harnessCacheSelectDrill = true
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let checkedOK = player.isCacheManagerPresented && player.harnessCacheSelectDrill == false
        player.note("cache batch delete seeded count=\(player.cachedTracks.count) bytes=\(player.cacheBytesUsed) seededOK=\(seededOK) checkedOK=\(checkedOK)")
        print("HARNESS cacheBatchDeleteProbe probe: seeded=\(seededOK) drilled=\(checkedOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "295-cache-batch-delete")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("295-cache-batch-delete") { cont.resume() }
        }
        // 拍2a: begin(前两行) 只挂闸——计划=在盘的选中键, 本体字节不动。
        let preBytes = player.cacheBytesUsed
        let cachedIDs = Set(player.cachedTracks.map(\.id))
        let frontTwo = Array(player.cachedTracks.prefix(2).map(\.id))
        player.beginCacheSelectionDelete(frontTwo)
        let gateOK = player.pendingCacheSelectionDelete?.count == 2
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let gateBytesOK = player.cacheBytesUsed == preBytes
        player.note("cache batch delete begin gate=\(gateOK) bytesHold=\(gateBytesOK)")
        // 拍2b: cancel 回 nil 字节不动 (倒挂修复判据)。
        player.cancelCacheSelectionDelete()
        let cancelOK = player.pendingCacheSelectionDelete == nil
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let cancelBytesOK = player.cacheBytesUsed == preBytes
        player.note("cache batch delete cancel gate=\(cancelOK) bytesHold=\(cancelBytesOK)")
        print("HARNESS cacheBatchDeleteProbe probe: gate=\(gateOK) cancel=\(cancelOK && cancelBytesOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "295-cache-batch-delete-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("295-cache-batch-delete-2") { cont.resume() }
        }
        // 拍3: begin→confirm 摘闸后真删——前两份文件蒸发, 字节只剩
        // 第三份 1MB, 第三行无伤 (checked 口径=frontTwo)。
        player.beginCacheSelectionDelete(frontTwo)
        player.confirmCacheSelectionDelete()
        let confirmOK = player.pendingCacheSelectionDelete == nil
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let afterBytes = player.cacheBytesUsed
        let afterRows = player.cachedTracks.count
        let survivorOK = afterBytes == 1_048_576 && afterRows == 1
            && cachedIDs.count == 3
        player.note("cache batch delete confirm rows=\(afterRows) bytes=\(afterBytes) survivorOK=\(survivorOK)")
        print("HARNESS cacheBatchDeleteProbe probe: confirm rows=\(afterRows) bytes=\(afterBytes), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "295-cache-batch-delete-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("295-cache-batch-delete-3") { cont.resume() }
        }
        // 还原净零: 收 sheet (sheet 独立呈现上下文判例, false→sleep→true
        // 重呈现净页) → 清盘 + 限额回 mb200 → 复位 idle 旗。
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let restored = player.cacheBytesUsed == 0 && player.cachedTracks.isEmpty
            && player.pendingCacheSelectionDelete == nil && player.presentedSheet == nil
        player.note("cache batch delete restored ok=\(restored)")
        print("HARNESS cacheBatchDeleteProbe probe: restored bytes=\(player.cacheBytesUsed) ok=\(restored)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "295-cache-batch-delete-restored")
        // 链尾移交 296-cache-search-sort (摘调用不是写注释, fa90ceb 判例)。
    }

    /// 263-queue-top (feat 263) 尾窗: 262 承接链尾。队列批量移到顶部

    /// 296-cache-search-sort (feat 296 缓存页搜索+排序) 尾窗: 295
    /// 承接链尾, finishSmoke 单点兜底随本窗。295 同构本地窗 (文件域
    /// 零网络腿): 三份合成缓存 (1/2/3MB, bvid 兜底标题 BV1sel960i,
    /// 查询词与标题序互不平凡) 落盘后 refreshCacheStats, 标题真源与
    /// CacheView 行投影逐字同构 (曲库未收录走 bvid 兜底)。四 marker
    /// 三拍双门——拍1 冻结面: identity (空查询不重排, size 档=现行
    /// 字节降序) + 空白查询剥净后不过滤; 拍2 查询面: "9602" 恰收 1 行、
    /// 未命中词空输出 (纯函数 filter 面), 模型字段即投影输入 (视图
    /// TextField 绑定同一真源); 拍3 排序面: title 档升序与字节降序
    /// 互为逆序 (两组期望互不平凡), 档位复位回 size。还原净零: 清盘
    /// +限额回 mb200+查询/排序双字段复位 (种子进门前先清盘, 295
    /// 同构 residual 防御)。
    private func runCacheSearchSortProbe() async {
        // Serializes with 295's probe (two-gate handoff): the +3s dispatch
        // fires while 295 still holds its ack, so this probe gates on 295's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS cacheSearchSortProbe probe: waiting for 295 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("295-cache-batch-delete-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 + 种子门前清盘 (295 同构): 配额回 mb200 保证自动淘汰
        // 腿不吃种子, 查询/排序双字段复位保证投影从已知态出发。
        player.isCacheManagerPresented = false
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        player.cacheSearchQuery = ""
        player.cacheSortMode = .size
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 种子三份合成缓存 (StreamCache.parsed 契约: 文件名末段 dash
        // 分 bvid/cid), 字节 1/2/3MB 升序使 size 档序与 title 档序互逆。
        // 先 createDirectory (281 判例: 目录全仓唯一创建点是
        // AudioCache.download)。
        var seeded = 0
        do {
            try FileManager.default.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
            for i in 1...3 {
                let name = "BV1sel960" + String(i) + "-2960" + String(i) + ".audio"
                try Data(count: i * 1_048_576).write(to: StreamCache.directory.appendingPathComponent(name))
                seeded += 1
            }
        } catch {
            player.note("cachesearchsort seed failure seeded=" + String(seeded) + " error=" + String(describing: error))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seededOK = player.cachedTracks.count == 3 && player.cacheBytesUsed == 6 * 1_048_576
        // 行标题真源与 CacheView 逐字同构 (曲库未收录 → bvid 兜底)。
        let rows = player.cachedTracks.map { summary in
            PlaybackState.CacheListRow(
                id: summary.id,
                title: player.libraryTrack(bvid: summary.id.bvid, cid: summary.id.cid)?.title ?? summary.id.bvid,
                bytes: summary.bytes
            )
        }
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 冻结面——identity 空查询不重排 (size 档=字节降序) +
        // 空白查询剥净后不过滤 (trim 判据)。
        let identity = PlaybackState.cacheListPlan(rows, query: "", sort: .size)
        let blank = PlaybackState.cacheListPlan(rows, query: "   ", sort: .size)
        let frozenOK = identity == rows && blank.count == 3
            && identity.map(\.bytes) == [3, 2, 1].map { $0 * 1_048_576 }
        player.note("cache search sort seeded count=\(player.cachedTracks.count) bytes=\(player.cacheBytesUsed) seededOK=\(seededOK) frozenOK=\(frozenOK)")
        print("HARNESS cacheSearchSortProbe probe: seeded=\(seededOK) frozen=\(frozenOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "296-cache-search-sort")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("296-cache-search-sort") { cont.resume() }
        }
        // 拍2: 查询面——命中词恰收 1 行 (模型字段即投影输入, 视图
        // TextField 绑定同一真源), 未命中词空输出。
        player.cacheSearchQuery = "9602"
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let hit = PlaybackState.cacheListPlan(rows, query: player.cacheSearchQuery, sort: .size)
        let hitOK = hit.count == 1 && hit.first?.title == "BV1sel9602"
        player.cacheSearchQuery = "zzz不存在"
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let noHit = PlaybackState.cacheListPlan(rows, query: player.cacheSearchQuery, sort: .title)
        let noHitOK = noHit.isEmpty
        player.note("cache search sort query hit=\(hit.count) hitOK=\(hitOK) noHitOK=\(noHitOK)")
        player.cacheSearchQuery = ""
        print("HARNESS cacheSearchSortProbe probe: hit=\(hitOK) noHit=\(noHitOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "296-cache-search-sort-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("296-cache-search-sort-2") { cont.resume() }
        }
        // 拍3: 排序面——title 档升序与字节降序互为逆序 (两组期望互
        // 不平凡), 档位复位回 size 恢复现行默认序。
        player.cacheSortMode = .title
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let byTitle = PlaybackState.cacheListPlan(rows, query: player.cacheSearchQuery, sort: player.cacheSortMode)
        let titleOK = byTitle.map(\.title) == ["BV1sel9601", "BV1sel9602", "BV1sel9603"]
            && byTitle.map(\.bytes) == [1, 2, 3].map { $0 * 1_048_576 }
        player.cacheSortMode = .size
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let bySize = PlaybackState.cacheListPlan(rows, query: player.cacheSearchQuery, sort: player.cacheSortMode)
        let sizeOK = bySize.map(\.title) == ["BV1sel9603", "BV1sel9602", "BV1sel9601"]
        player.note("cache search sort titleOK=\(titleOK) sizeOK=\(sizeOK)")
        print("HARNESS cacheSearchSortProbe probe: title=\(titleOK) size=\(sizeOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "296-cache-search-sort-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("296-cache-search-sort-3") { cont.resume() }
        }
        // 还原净零: 收 sheet (sheet 独立呈现上下文判例, false→sleep→true
        // 重呈现净页) → 清盘 + 限额回 mb200 + 双字段复位。
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        player.cacheSearchQuery = ""
        player.cacheSortMode = .size
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let restored = player.cacheBytesUsed == 0 && player.cachedTracks.isEmpty
            && player.cacheSearchQuery.isEmpty && player.cacheSortMode == .size
            && player.presentedSheet == nil
        player.note("cache search sort restored ok=\(restored)")
        print("HARNESS cacheSearchSortProbe probe: restored bytes=\(player.cacheBytesUsed) ok=\(restored)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "296-cache-search-sort-restored")
        // 链尾移交 297-cache-play-all (摘调用不是写注释, fa90ceb 判例)。
    }

    /// 297-cache-play-all (feat 297 缓存页播放全部+随机播放) 尾窗:
    /// 296 承接链尾, finishSmoke 单点兜底随本窗。免挂流播种窗 (cid 0 =
    /// 零网络挂载门): 211 家族曲库种子 (harnessSeedLibraryLetters, 32 行
    /// 全 cid 0) + 三份合成缓存——A0/A1 两份对准曲库行 (bvid+cid 双命中,
    /// 文件名契约 "bvid-cid.kind"), 孤儿 bvid/cid 均不命中走 only-playable
    /// 纪律摘除。字节 1/2/3MB 互异锁死 cachedTracks 字节降序 (296 绿钉
    /// 实证) 投影行序 [孤儿, A1, A0]。四 marker 三拍双门: 拍1 冻结成队
    /// 计划 (cachePlaybackPlan 只收 playable 两行); 拍2 播放全部真
    /// playTracks 路径 (270 判据收 [0,1]: failureAdvance 搬运假cid 游标,
    /// 队列接管面 count/序/origin/非随机才是判据); 拍3 随机播放 (origin
    /// 换随机档 + isShuffle 翻 true, 队列行序不重排——shuffle 是播放序
    /// 不是行序)。还原净零: 队列快照复原 (harnessRestoreQueue 顺带归还
    /// libraryBeforeFixture) + 清盘 + 限额 + isShuffle/origin 复位。
    private func runCachePlayAllProbe() async {
        // Serializes with 296's probe (two-gate handoff): the +3s dispatch
        // fires while 296 still holds its ack, so this probe gates on 296's
        // restored marker — ack would resume both windows at the same
        // instant (57→60 cross-probe race, CI 47941000118).
        print("HARNESS cachePlayAllProbe probe: waiting for 296 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("296-cache-search-sort-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: isShuffle 是持久化档 (播放路径落盘), 种子门前强制回
        // 非随机; sheet 归零 + 清盘 + 限额回 mb200 (295/296 同构)。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.isCacheManagerPresented = false
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 队列快照 (52 契约): 拍2/拍3 走真播放路径, 游标/track 不还原
        // 赌注, 快照全交 harnessRestoreQueue。
        let preState = player.harnessSnapshotQueue()
        // 曲库种子: 211 家族 32 行全 cid 0, A0/A1 就是队列目标行。
        player.harnessSeedLibraryLetters()
        // 种三份合成缓存: A0 1MB / A1 2MB / 孤儿 3MB, 字节互异锁死
        // cachedTracks 字节降序行序; 先 createDirectory (281 判例: 目录
        // 全仓唯一创建点是 AudioCache.download)。
        var seeded = 0
        do {
            try FileManager.default.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
            for (name, mb) in [("BV1FT30HLetterA0-0.audio", 1),
                               ("BV1FT30HLetterA1-0.audio", 2),
                               ("BV1sel2970x-999.audio", 3)] {
                try Data(count: mb * 1_048_576).write(to: StreamCache.directory.appendingPathComponent(name))
                seeded += 1
            }
        } catch {
            player.note("cacheplayall seed failure seeded=" + String(seeded) + " error=" + String(describing: error))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seededOK = player.cachedTracks.count == 3 && player.cacheBytesUsed == 6 * 1_048_576
        // 行标题真源与 CacheView 逐字同构 (296 同款镜像)。
        let rows = player.cachedTracks.map { summary in
            PlaybackState.CacheListRow(
                id: summary.id,
                title: player.libraryTrack(bvid: summary.id.bvid, cid: summary.id.cid)?.title ?? summary.id.bvid,
                bytes: summary.bytes
            )
        }
        let listPlan = PlaybackState.cacheListPlan(rows, query: player.cacheSearchQuery, sort: player.cacheSortMode)
        let playable = Set(rows.compactMap { row -> StreamCache.TrackID? in
            player.libraryTrack(bvid: row.id.bvid, cid: row.id.cid).map { _ in row.id }
        })
        let queueIDs = PlaybackState.cachePlaybackPlan(listPlan, playable: playable)
        let queueTracks = queueIDs.compactMap { id in player.libraryTrack(bvid: id.bvid, cid: id.cid) }
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 冻结面——成队计划只收曲库命中两行 (孤儿走 only-playable
        // 纪律摘除), 行序沿字节降序投影 [A1, A0] 确定性。
        let frozenOK = seededOK && queueIDs.count == 2 && queueTracks.count == 2
            && queueIDs.map(\.bvid) == ["BV1FT30HLetterA1", "BV1FT30HLetterA0"]
            && Set(queueIDs.map(\.bvid)).contains("BV1sel2970x") == false
        player.note("cache play all seeded=\(seededOK) queue=\(queueIDs.count) frozenOK=\(frozenOK)")
        print("HARNESS cachePlayAllProbe probe: seeded=\(seededOK) frozen=\(frozenOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "297-cache-play-all")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("297-cache-play-all") { cont.resume() }
        }
        // 拍2: 播放全部——真 playTracks 路径 (cid 0 = 零网络挂载门)。
        // 270 判据收 [0,1]: 非 shuffle 时 playTracks 原样接管队列 (序/
        // count/origin 与挂载命运无关), 游标被 failureAdvance 掷骰搬运。
        await player.playCachedAll(queueTracks, shuffle: false)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let took = player.queue.map(\.bvid)
        let playOK = player.queue.count == 2
            && took == ["BV1FT30HLetterA1", "BV1FT30HLetterA0"]
            && player.queueIndex <= 1
            && player.queueOrigin == "缓存播放"
            && player.isShuffle == false
        player.note("cache play all playOK=\(playOK) index=\(player.queueIndex) origin=\(player.queueOrigin ?? "nil")")
        print("HARNESS cachePlayAllProbe probe: play=\(playOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "297-cache-play-all-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("297-cache-play-all-2") { cont.resume() }
        }
        // 拍3: 随机播放——同一条成队计划走 shuffle 档: queueOrigin 换
        // "缓存随机播放" + isShuffle 翻 true; 队列行序不重排 (shuffle 是
        // 播放序不是行序, 62 家族同构), 游标落 order.first ∈ [0,1]。
        await player.playCachedAll(queueTracks, shuffle: true)
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let shuffleOK = player.queue.count == 2
            && Set(player.queue.map(\.bvid)) == Set(["BV1FT30HLetterA1", "BV1FT30HLetterA0"])
            && player.queueIndex <= 1
            && player.queueOrigin == "缓存随机播放"
            && player.isShuffle
        player.note("cache play all shuffleOK=\(shuffleOK) index=\(player.queueIndex) origin=\(player.queueOrigin ?? "nil")")
        print("HARNESS cachePlayAllProbe probe: shuffle=\(shuffleOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "297-cache-play-all-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("297-cache-play-all-3") { cont.resume() }
        }
        // 还原净零: 收 sheet → 清盘 + 限额 → isShuffle/queueOrigin 复位
        // → 队列快照回写 (52 契约; libraryBeforeFixture 顺带归还原库)。
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        // queueOrigin 是 private(set), 还原走 seed 方法当赋值通道 (262
        // 契约: 只写内存不碰 originKey 存储)。
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let restored = player.cacheBytesUsed == 0 && player.cachedTracks.isEmpty
            && player.queueOrigin == preOrigin
            && player.presentedSheet == nil
        player.note("cache play all restored ok=\(restored)")
        print("HARNESS cachePlayAllProbe probe: restored bytes=\(player.cacheBytesUsed) ok=\(restored)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "297-cache-play-all-restored")
        // finishSmoke 单点兜底已移交 298-cache-persist (链尾唯一持有者,
        // 284 判例); 297 侧只写 restored marker 交棒。
    }

    /// 298-cache-persist (feat 298 缓存页查询持久化+按时间档) 尾窗:
    /// 297 承接链尾, finishSmoke 单点兜底随本窗 (297 移交至此)。免挂流
    /// 持久化窗: 排序档/搜索词都经 LocalCacheListStore 冷启动记忆——
    /// 拍1 切 recent 档验 didSet 落盘冷读 + cacheListPlan 按时间档行序;
    /// 拍2 种查询词 "a" 验 store 冷读回灌 + recent 档下过滤面 (孤儿
    /// BV1sel2970x 不含 a 被滤)。确定性: 文件 mtime 显式 setAttributes
    /// (A0=2000/A1=2001/孤儿=1999)——recent 序 [A1, A0, 孤儿] 与 size
    /// 序 [孤儿, A1, A0] 首尾互逆, 两档判定不靠毫秒掷骰。还原净零:
    /// 查询/排序复位 (didSet 落盘即覆盖旧键) + 清盘 + 限额回 mb200 +
    /// 曲库还原。
    private func runCachePersistProbe() async {
        // Serializes with 297's probe (two-gate handoff): the +3s dispatch
        // fires while 297 still holds its ack, so this probe gates on 297's
        // restored marker — ack would resume both windows at the same
        // instant (57→60 cross-probe race, CI 47941000118).
        print("HARNESS cachePersistProbe probe: waiting for 297 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("297-cache-play-all-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 查询/排序先复位出厂 (跨 launch 残留会让默认断言假阴,
        // 297 isShuffle 同款), sheet 归零。
        player.isCacheManagerPresented = false
        player.cacheSearchQuery = ""
        player.cacheSortMode = .size
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preOK = player.cacheSortMode == .size && player.cacheSearchQuery.isEmpty
            && LocalCacheListStore.sort() == .size && LocalCacheListStore.query().isEmpty
        // 曲库种子 (211 家族) + 三份合成缓存, 文件名契约 "bvid-cid.kind";
        // mtime 显式改写锁死 recent 判定序。
        player.harnessSeedLibraryLetters()
        var seeded = 0
        do {
            try FileManager.default.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
            for (name, mb, modified) in [("BV1FT30HLetterA0-0.audio", 1, Date(timeIntervalSince1970: 946_684_800)),
                                          ("BV1FT30HLetterA1-0.audio", 2, Date(timeIntervalSince1970: 978_307_200)),
                                          ("BV1sel2970x-999.audio", 3, Date(timeIntervalSince1970: 915_148_800))] {
                let url = StreamCache.directory.appendingPathComponent(name)
                try Data(count: mb * 1_048_576).write(to: url)
                try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
                seeded += 1
            }
        } catch {
            player.note("cachepersist seed failure seeded=" + String(seeded) + " error=" + String(describing: error))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seededOK = seeded == 3 && player.cachedTracks.count == 3 && preOK
        // 行标题真源与 CacheView 逐字同构 (296/297 同款镜像), modified
        // 同源透传 (recent 档排序键的真源入口)。
        let rows = player.cachedTracks.map { summary in
            PlaybackState.CacheListRow(
                id: summary.id,
                title: player.libraryTrack(bvid: summary.id.bvid, cid: summary.id.cid)?.title ?? summary.id.bvid,
                bytes: summary.bytes,
                modified: summary.modified
            )
        }
        // 拍1: recent 档持久化——didSet 落盘 + store 冷读回收 (257 记忆
        // 同族); 行序沿 mtime 降序 [A1, A0, 孤儿], 与 size 档序首尾互逆。
        player.cacheSortMode = .recent
        try? await Task.sleep(nanoseconds: 500_000_000)
        let recentPlan = PlaybackState.cacheListPlan(rows, query: "", sort: player.cacheSortMode)
        let recentOK = LocalCacheListStore.sort() == .recent
            && recentPlan.map(\.id.bvid) == ["BV1FT30HLetterA1", "BV1FT30HLetterA0", "BV1sel2970x"]
        player.note("cache persist seeded=\(seededOK) recent=\(recentOK) order=" + recentPlan.map { $0.id.bvid }.joined(separator: ","))
        print("HARNESS cachePersistProbe probe: seeded=\(seededOK) recent=\(recentOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "298-cache-persist")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("298-cache-persist") { cont.resume() }
        }
        // 拍2: 查询词持久化 + recent 档过滤面。种 "a" (a0/a1 命中, 孤儿
        // bvid 不含 a)——store 冷读回灌 cacheListPlan, 与 CacheView 的
        // 查询真源同一管道 (296 数据流同构); recent 档序内 [A1, A0]。
        player.cacheSearchQuery = "a"
        try? await Task.sleep(nanoseconds: 500_000_000)
        let storedQuery = LocalCacheListStore.query()
        let filteredPlan = PlaybackState.cacheListPlan(rows, query: storedQuery, sort: player.cacheSortMode)
        let queryOK = storedQuery == "a"
            && filteredPlan.map(\.id.bvid) == ["BV1FT30HLetterA1", "BV1FT30HLetterA0"]
        player.note("cache persist query=\(queryOK) stored=\(storedQuery)")
        print("HARNESS cachePersistProbe probe: query=\(queryOK) stored=\(storedQuery), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "298-cache-persist-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("298-cache-persist-2") { cont.resume() }
        }
        // 还原净零: 查询/排序复位 (didSet 覆盖旧键=等效抹除), 清盘+
        // 限额, 曲库还原 (211 同族快照)。
        player.cacheSearchQuery = ""
        player.cacheSortMode = .size
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let restored = player.cachedTracks.isEmpty && player.cacheBytesUsed == 0
            && LocalCacheListStore.sort() == .size
            && LocalCacheListStore.query().isEmpty
            && player.presentedSheet == nil
        player.note("cache persist restored ok=\(restored)")
        print("HARNESS cachePersistProbe probe: restored bytes=\(player.cacheBytesUsed) ok=\(restored)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "298-cache-persist-restored")
        // finishSmoke 单点兜底移交 299 (284 判例链尾归属)。
    }

    /// 299-cache-row (feat 299 缓存页行级播放) 尾窗: 298 承接链尾,
    /// finishSmoke 单点兜底随本窗。非多选态点缓存行=selectListRow 接管
    /// 缓存清单 (78 曲库行同构, 零新纯函数的 UI 接线片): 拍1 点 [1] 行
    /// ——成队计划 [A1,A0] 与队列元素相等且 origin 对齐 297 的
    /// "缓存播放", sameQueue+origin 命中走 play(at:) 无缝切曲, 队列异
    /// 走 playTracks 重接管, 两分支产出同一可观测面 (270 判据收 [0,1]);
    /// 拍2 反查当前曲在队列里的行号再点同一行——sameQueue+current 命中
    /// 走 togglePlayback 纯翻面 (cid 0 免挂流, 暂停/续播零网络), 判据
    /// isPlaying 相对拍前翻转 (不赌拍1 终态方向)。还原净零: 队列快照
    /// 复原 + 清盘 + 限额 + isShuffle/origin 复位。本体无网络腿 (31/32
    /// 免挂流契约)。
    private func runCacheRowPlayProbe() async {
        // Two-gate handoff: +3s dispatch fires while 298 still holds its
        // ack, so gate on 298's restored marker (57→60 cross-probe race,
        // CI 47941000118).
        print("HARNESS cacheRowPlayProbe probe: waiting for 298 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("298-cache-persist-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 (297 同构): isShuffle 是持久化档 (播放路径落盘), 种子
        // 门前强制回非随机; sheet 归零 + 清盘 + 限额回 mb200。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.isCacheManagerPresented = false
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 队列快照 (52 契约): 拍1/拍2 走真播放路径, 游标/track 不还原赌
        // 注, 快照全交 harnessRestoreQueue。
        let preState = player.harnessSnapshotQueue()
        // 曲库种子: 211 家族 32 行全 cid 0, A0/A1 就是行点目标。
        player.harnessSeedLibraryLetters()
        // 种三份合成缓存: A0 1MB / A1 2MB / 孤儿 3MB, 字节互异锁死
        // cachedTracks 字节降序行序; 先 createDirectory (281 判例: 目录
        // 全仓唯一创建点是 AudioCache.download)。
        var seeded = 0
        do {
            try FileManager.default.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
            for (name, mb) in [("BV1FT30HLetterA0-0.audio", 1),
                               ("BV1FT30HLetterA1-0.audio", 2),
                               ("BV1sel2970x-999.audio", 3)] {
                try Data(count: mb * 1_048_576).write(to: StreamCache.directory.appendingPathComponent(name))
                seeded += 1
            }
        } catch {
            player.note("cacherowplay seed failure seeded=" + String(seeded) + " error=" + String(describing: error))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seededOK = player.cachedTracks.count == 3 && player.cacheBytesUsed == 6 * 1_048_576
        // 行标题真源与 CacheView 逐字同构 (296/297 同款镜像)。
        let rows = player.cachedTracks.map { summary in
            PlaybackState.CacheListRow(
                id: summary.id,
                title: player.libraryTrack(bvid: summary.id.bvid, cid: summary.id.cid)?.title ?? summary.id.bvid,
                bytes: summary.bytes
            )
        }
        let listPlan = PlaybackState.cacheListPlan(rows, query: player.cacheSearchQuery, sort: player.cacheSortMode)
        let playable = Set(rows.compactMap { row -> StreamCache.TrackID? in
            player.libraryTrack(bvid: row.id.bvid, cid: row.id.cid).map { _ in row.id }
        })
        let queueIDs = PlaybackState.cachePlaybackPlan(listPlan, playable: playable)
        let queueTracks = queueIDs.compactMap { id in player.libraryTrack(bvid: id.bvid, cid: id.cid) }
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 点 [1] 行 (A0)——接管缓存清单走真 selectListRow 路径。成队
        // 计划只收曲库命中两行 (孤儿 only-playable 摘除), 行序沿字节降序
        // 投影 [A1, A0]。270 判据收 [0,1]: 接管面 count/序/origin 与挂载
        // 命运无关, 游标可被搬运。
        await player.selectListRow(at: 1, in: queueTracks, origin: "缓存播放")
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let took = player.queue.map(\.bvid)
        let rowOK = seededOK && queueIDs.count == 2 && queueTracks.count == 2
            && queueIDs.map(\.bvid) == ["BV1FT30HLetterA1", "BV1FT30HLetterA0"]
            && player.queue.count == 2
            && took == ["BV1FT30HLetterA1", "BV1FT30HLetterA0"]
            && player.queueIndex <= 1
            && player.queueOrigin == "缓存播放"
            && player.isShuffle == false
        player.note("cache row play rowOK=\(rowOK) index=\(player.queueIndex) origin=\(player.queueOrigin ?? "nil") playing=\(player.isPlaying)")
        print("HARNESS cacheRowPlayProbe probe: row=\(rowOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "299-cache-row")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("299-cache-row") { cont.resume() }
        }
        // 拍2: 再点当前曲的行——current 分支 togglePlayback 纯翻面。游标
        // 被搬运后 queueIndex 不可信, 反查当前曲行号 (track ∈ queue,
        // firstIndex 必命中); 缺席降级只留 note 不让本拍哑火成红链。
        let prePlaying = player.isPlaying
        if let cur = player.queue.firstIndex(where: { $0.mediaID == player.track.mediaID }) {
            await player.selectListRow(at: cur, in: queueTracks, origin: "缓存播放")
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        } else {
            player.note("cache row play toggle skipped: no current track")
        }
        let toggleOK = prePlaying != player.isPlaying
            && player.queue.count == 2
            && player.queueOrigin == "缓存播放"
        player.note("cache row play toggleOK=\(toggleOK) pre=\(prePlaying) now=\(player.isPlaying)")
        print("HARNESS cacheRowPlayProbe probe: toggle=\(toggleOK), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "299-cache-row-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("299-cache-row-2") { cont.resume() }
        }
        // 还原净零: 收 sheet → 清盘 + 限额 → isShuffle/origin 复位 → 队
        // 列快照回写 (52 契约; libraryBeforeFixture 顺带归还原库)。
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        // queueOrigin 是 private(set), 还原走 seed 方法当赋值通道 (262 契约)。
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let restored = player.cacheBytesUsed == 0 && player.cachedTracks.isEmpty
            && player.queueOrigin == preOrigin
            && player.presentedSheet == nil
        player.note("cache row play restored ok=\(restored)")
        print("HARNESS cacheRowPlayProbe probe: restored bytes=\(player.cacheBytesUsed) ok=\(restored)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "299-cache-row-restored")
        // 链尾 finishSmoke 单点兜底移交 300 (284 判例链尾归属; 摘调用不是写注释)。
    }

    /// 300-hist-del (feat 300 历史批量删除二次确认) 尾窗: 299 承接链尾。
    /// 286 闸门家族双拍——拍1 begin→cancel 摘闸 (裸 confirm 被 guard 挡),
    /// 拍2 re-begin→confirm 真删。判据走 recentBvids 镜像计数, 零 UI 腿。
    func runHistoryDeleteGateProbe() async {
        print("HARNESS historyDeleteGateProbe: waiting for 299 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("299-cache-row-restored", retries: 7200) { cont.resume() }
        }
        let defaults = UserDefaults.standard
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldPics = defaults.object(forKey: LocalPlayHistory.picsKey)
        let oldRecent = player.recentBvids
        let now = Date()
        var entries: [String: Double] = [:]
        for i in 0..<3 {
            entries["BV1FT30Del\(i)"] = now.addingTimeInterval(-Double(i) * 3600).timeIntervalSince1970
        }
        player.harnessSeedHistoryPage(entries: entries)
        try? await Task.sleep(nanoseconds: 500_000_000)
        guard player.recentBvids.count == 3 else {
            player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
            player.note("history delete probe seed short rows=\(player.recentBvids.count)")
            print("HARNESS historyDeleteGateProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "300-hist-del")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("300-hist-del") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "300-hist-del-restored")
            return
        }
        // 拍1: begin 挂闸 → cancel 摘闸, 三行全活。
        player.beginHistoryBatchDelete(["BV1FT30Del0", "BV1FT30Del1"])
        let gateOn = player.pendingHistoryBatchDelete != nil
        player.cancelHistoryBatchDelete()
        let gateOff = player.pendingHistoryBatchDelete == nil
        let cancelOK = gateOn && gateOff && player.recentBvids.count == 3
        player.note("history delete gate on=\(gateOn) off=\(gateOff) rows=\(player.recentBvids.count) cancelOK=\(cancelOK) expected cancelOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "300-hist-del")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("300-hist-del") { cont.resume() }
        }
        // 拍2: re-begin→confirm 真删两行 (cancel 摘闸后裸 confirm 被 guard 挡)。
        player.beginHistoryBatchDelete(["BV1FT30Del0", "BV1FT30Del1"])
        player.confirmHistoryBatchDelete()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let confirmOK = player.pendingHistoryBatchDelete == nil
            && player.recentBvids == ["BV1FT30Del2"]
        player.note("history delete confirmed rows=\(player.recentBvids) confirmOK=\(confirmOK) expected confirmOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "300-hist-del-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("300-hist-del-2") { cont.resume() }
        }
        // 还原: defaults 三键回写 + 镜像重挂 (restored marker 双门族规)。
        player.harnessRestoreHistoryPage(storedHistory: oldHistory, storedPics: oldPics, mirrorRecent: oldRecent)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("history delete probe restored rows=\(player.recentBvids.count) seed=\(entries.count)")
        print("HARNESS historyDeleteGateProbe: restored rows=\(player.recentBvids.count)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "300-hist-del-restored")
    }

    /// 301-favunsub (feat 301 收藏夹退订二次确认) 尾窗: 300 承接链尾。
    /// 286 家族同构——拍1 begin→cancel 摘闸, 拍2 re-begin→confirm 真退订。
    /// 判据走 LocalFavSubStore 行数, 零 UI 腿。
    func runFavUnsubGateProbe() async {
        print("HARNESS favUnsubGateProbe: waiting for 300 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("300-hist-del-restored", retries: 7200) { cont.resume() }
        }
        // 跨 launch 残留净化 (218 同构): 订阅 store 与三 fire 键先归零。
        player.harnessClearFavSyncs()
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSeedFavSyncs("fidR3=UnsubTarget")
        try? await Task.sleep(nanoseconds: 500_000_000)
        guard LocalFavSubStore.all().count == 1 else {
            player.harnessClearFavSyncs()
            player.note("fav unsub probe seed short rows=\(LocalFavSubStore.all().count)")
            print("HARNESS favUnsubGateProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "301-favunsub")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("301-favunsub") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "301-favunsub-restored")
            return
        }
        // 拍1: begin 挂闸 → cancel 摘闸, 绑定仍活。
        player.beginFavUnsubscribe(fid: "fidR3", playlistName: "UnsubTarget")
        let gateOn = player.pendingFavUnsubscribe?.fid == "fidR3"
        player.cancelFavUnsubscribe()
        let gateOff = player.pendingFavUnsubscribe == nil
        let cancelOK = gateOn && gateOff && LocalFavSubStore.all().count == 1
        player.note("fav unsub gate on=\(gateOn) off=\(gateOff) rows=\(LocalFavSubStore.all().count) cancelOK=\(cancelOK) expected cancelOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "301-favunsub")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("301-favunsub") { cont.resume() }
        }
        // 拍2: re-begin→confirm 真退订 (removeFavSubscription 消费路径)。
        player.beginFavUnsubscribe(fid: "fidR3", playlistName: "UnsubTarget")
        player.confirmFavUnsubscribe()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let confirmOK = player.pendingFavUnsubscribe == nil && LocalFavSubStore.all().isEmpty
        player.note("fav unsub confirmed rows=\(LocalFavSubStore.all().count) confirmOK=\(confirmOK) expected confirmOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "301-favunsub-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("301-favunsub-2") { cont.resume() }
        }
        // 还原: store 与三键清零。
        player.harnessClearFavSyncs()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let allCleared = LocalFavSubStore.all().isEmpty
        player.note("fav unsub probe restored allCleared=\(allCleared) expected allCleared=true")
        print("HARNESS favUnsubGateProbe: restored cleared=\(allCleared)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "301-favunsub-restored")
    }

    /// 302-shazam-clear (feat 302 识曲历史清空二次确认) 尾窗: 301 承接链尾。
    /// 286 家族同构——拍1 begin→cancel 摘闸, 拍2 re-begin→confirm 真清空。
    /// 判据走 SongMatchHistoryStore 行数, 零 UI 腿。
    func runShazamClearGateProbe() async {
        print("HARNESS shazamClearGateProbe: waiting for 301 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("301-favunsub-restored", retries: 7200) { cont.resume() }
        }
        let defaults = UserDefaults.standard
        let oldRows = searchHistory.matches
        searchHistory.matches = []
        let now = Date().timeIntervalSince1970
        searchHistory.record(SongMatchHistoryEntry(title: "shzA", artist: nil, verdict: "ok", timestamp: now))
        searchHistory.record(SongMatchHistoryEntry(title: "shzB", artist: "artB", verdict: nil, timestamp: now - 10))
        searchHistory.record(SongMatchHistoryEntry(title: nil, artist: "artC", verdict: "ok", timestamp: now - 20))
        try? await Task.sleep(nanoseconds: 500_000_000)
        guard SongMatchHistoryStore.ordered(defaults: defaults).count == 3 else {
            searchHistory.matches = oldRows
            player.note("shazam clear probe seed short rows=\(SongMatchHistoryStore.ordered(defaults: defaults).count)")
            print("HARNESS shazamClearGateProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "302-shazam-clear")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("302-shazam-clear") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "302-shazam-clear-restored")
            return
        }
        // 拍1: begin 挂闸 → cancel 摘闸, 三行全活。
        searchHistory.confirmingMatches = true
        let gateOn = searchHistory.confirmingMatches
        searchHistory.confirmingMatches = false
        let gateOff = !searchHistory.confirmingMatches
        let cancelOK = gateOn && gateOff && SongMatchHistoryStore.ordered(defaults: defaults).count == 3
        player.note("shazam clear gate on=\(gateOn) off=\(gateOff) rows=\(SongMatchHistoryStore.ordered(defaults: defaults).count) cancelOK=\(cancelOK) expected cancelOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "302-shazam-clear")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("302-shazam-clear") { cont.resume() }
        }
        searchHistory.confirmingMatches = true
        searchHistory.clearMatches()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let confirmOK = !searchHistory.confirmingMatches && SongMatchHistoryStore.ordered(defaults: defaults).isEmpty
        player.note("shazam clear confirmed rows=\(SongMatchHistoryStore.ordered(defaults: defaults).count) confirmOK=\(confirmOK) expected confirmOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "302-shazam-clear-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("302-shazam-clear-2") { cont.resume() }
        }
        // 还原: 整表回写快照行。
        searchHistory.matchUndo.snapshot = nil
        searchHistory.matches = oldRows
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = SongMatchHistoryStore.ordered(defaults: defaults).count == oldRows.count
        player.note("shazam clear probe restored rows=\(SongMatchHistoryStore.ordered(defaults: defaults).count) restored=\(restored) expected restored=true")
        print("HARNESS shazamClearGateProbe: restored rows=\(SongMatchHistoryStore.ordered(defaults: defaults).count)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "302-shazam-clear-restored")
    }

    /// 303-dedupe-undo (feat 303 歌单去重撤销) 尾窗: 302 承接链尾。
    /// 拍1 deduplicatePlaylist 砍掉重复行, 拍2 undoPlaylistChange 整段复原。
    /// 快照是 private——判据走动作返回值 + LocalPlaylistStore 行数, 零 UI 腿。
    func runDedupeUndoProbe() async {
        print("HARNESS dedupeUndoProbe: waiting for 302 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("302-shazam-clear-restored", retries: 7200) { cont.resume() }
        }
        // 跨 launch 残留净化: 先删重名歌单再种三行 (Dq0 重复两行)。
        // append 自带 keep-first 去重会吃掉第三个 Dq0 (seed short 跳拍
        // 的真凶), 必须走 restoreRows 裸覆盖写入。
        LocalPlaylistStore.delete("RzDedupe")
        LocalPlaylistStore.create("RzDedupe")
        LocalPlaylistStore.seedRows(["BV1FT30Dq0", "BV1FT30Dq1", "BV1FT30Dq0"], name: "RzDedupe")
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let seededRows = LocalPlaylistStore.playlists().first { $0.name == "RzDedupe" }?.bvids.count ?? 0
        guard seededRows == 3 else {
            LocalPlaylistStore.delete("RzDedupe")
            player.harnessRefreshPlaylists()
            player.note("dedupe undo probe seed short rows=\(seededRows)")
            print("HARNESS dedupeUndoProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "303-dedupe-undo")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("303-dedupe-undo") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "303-dedupe-undo-restored")
            return
        }
        // 拍1: 去重砍 1 行 (合成键不在库内, identity 回退裸 bvid, 重复行同键)。
        let removed = player.deduplicatePlaylist("RzDedupe")
        let afterDedupe = LocalPlaylistStore.playlists().first { $0.name == "RzDedupe" }?.bvids.count ?? 0
        let dedupeOK = removed == 1 && afterDedupe == 2
        player.note("dedupe undo removed=\(removed) rows=\(afterDedupe) dedupeOK=\(dedupeOK) expected dedupeOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "303-dedupe-undo")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("303-dedupe-undo") { cont.resume() }
        }
        // 拍2: 撤销整段复原 (restoreRows 回写三行)。
        let undone = player.undoPlaylistChange(in: "RzDedupe")
        let afterUndo = LocalPlaylistStore.playlists().first { $0.name == "RzDedupe" }?.bvids.count ?? 0
        let undoOK = undone && afterUndo == 3
        player.note("dedupe undo undone=\(undone) rows=\(afterUndo) undoOK=\(undoOK) expected undoOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "303-dedupe-undo-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("303-dedupe-undo-2") { cont.resume() }
        }
        // 还原: 删测试歌单 + 刷新 (净零, 不赌 undo 侧状态)。
        LocalPlaylistStore.delete("RzDedupe")
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let gone = LocalPlaylistStore.playlists().first { $0.name == "RzDedupe" } == nil
        player.note("dedupe undo probe restored gone=\(gone) expected gone=true")
        print("HARNESS dedupeUndoProbe: restored gone=\(gone)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "303-dedupe-undo-restored")
    }

    /// 304-bili-open (feat 304 站外出站链接在B站打开) 尾窗: 303 承接链尾。
    /// 纯镜像窗零状态变更——链接构造与样板曲目出站 URL 一次镜像即还原。
    func runBiliOpenProbe() async {
        print("HARNESS biliOpenProbe: waiting for 303 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("303-dedupe-undo-restored", retries: 7200) { cont.resume() }
        }
        let linkOK = TrackLink.url(for: "BV1FT30Out0").absoluteString.contains("bilibili.com/video/BV1FT30Out0")
        let sampleOK = DemoTrack.bilibiliSample.bilibiliURL.absoluteString.contains("bilibili.com")
        player.note("bili open link=\(linkOK) sample=\(sampleOK) expected link=true sample=true")
        print("HARNESS biliOpenProbe: link=\(linkOK) sample=\(sampleOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "304-bili-open")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("304-bili-open") { cont.resume() }
        }
        player.note("bili open probe restored (pure mirror, no state)")
        print("HARNESS biliOpenProbe: restored"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "304-bili-restored")
    }

    /// 305-notify (feat 305 下载完成通知开关) 尾窗: 304 承接链尾。
    /// 286 家族收尾窗——开关三态拍 (原态→关→开→还原), 判据走
    /// isDownloadNotifyOn 镜像 + LocalDownloadNotifyStore 落盘双侧。
    func runDownloadNotifyProbe() async {
        print("HARNESS downloadNotifyProbe: waiting for 304 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("304-bili-restored", retries: 7200) { cont.resume() }
        }
        let oldNotify = LocalDownloadNotifyStore.isOn()
        // 拍1: 关——镜像与落盘双侧同时翻。
        player.setDownloadNotify(false)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let offOK = !player.isDownloadNotifyOn && !LocalDownloadNotifyStore.isOn()
        player.note("download notify off mirror=\(!player.isDownloadNotifyOn) store=\(!LocalDownloadNotifyStore.isOn()) offOK=\(offOK) expected offOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "305-notify")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("305-notify") { cont.resume() }
        }
        // 拍2: 开。
        player.setDownloadNotify(true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let onOK = player.isDownloadNotifyOn && LocalDownloadNotifyStore.isOn()
        player.note("download notify on mirror=\(player.isDownloadNotifyOn) store=\(LocalDownloadNotifyStore.isOn()) onOK=\(onOK) expected onOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "305-notify-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("305-notify-2") { cont.resume() }
        }
        // 还原: 回原态 (快照前后不赌默认值)。
        player.setDownloadNotify(oldNotify)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = LocalDownloadNotifyStore.isOn() == oldNotify
        player.note("download notify probe restored mirror=\(player.isDownloadNotifyOn) restored=\(restored) expected restored=true")
        print("HARNESS downloadNotifyProbe: restored ok=\(restored)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "305-notify-restored")
        // 链尾 finishSmoke 已移交 306-subtitle-overlay (摘调用不是写注释)。
    }

    /// 306-subtitle-overlay (feat 332 字幕原文优先+翻译开关) 尾窗: 305
    /// 移交链尾后的视频全屏字幕 overlay 双拍净零探测 (免挂流契约)。等
    /// 305 restored marker (双门分离铁律, 不吃 305 的 ack); 快照队列→
    /// 换种 bvid=0/cid=0/lyrics:[] 的合成轨 (duration 12s, CC 种子按
    /// 2.5s 步进出 CC00..CC04), 切 video 模式进全屏。种字幕时间轴+
    /// 已吸附译文行 (秒键对齐 cue.from 0/2.5/5), 拍1 钉门双读: 暂停态
    /// livePlaybackSeconds=0 命中 CC00、译文表 0.0 键直读 t zero、双语
    /// 门开 (mode==.video+isSubtitlesOn) → overlay 面 CC00 上层 t zero;
    /// 拍2 关翻译偏好 (feat 210 存储腿同颗), overlay 面只剩主轨行。
    /// 还原=偏好复位+全屏退出+mode 回原+全量 reset 清时间轴+队列快照
    /// 回写。无网络腿。
    func runSubtitleOverlayProbe() async {
        print("HARNESS subtitleOverlayProbe: waiting for 305 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("305-notify-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        // 快照→换轨: 合成单行 (bvid=0/cid=0/lyrics 空), 曲名 ASCII。
        let (preRows, preIndex, preTrack) = player.harnessSnapshotQueue()
        let preMode = player.mode
        let base = DemoTrack.bilibiliSample
        let synthetic = DemoTrack(
            title: "ovl",
            artist: base.artist,
            artworkURL: base.artworkURL,
            lyrics: [LyricLine](),
            bilibiliURL: base.bilibiliURL,
            bvid: "0",
            cid: 0,
            duration: 12.0,
            version: base.version,
            lyricsTranslation: base.lyricsTranslation
        )
        player.harnessRestoreQueue(storedRows: [synthetic], storedIndex: 0, storedTrack: synthetic)
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 进视频全屏: mode 先切 (subtitleDualAvailable 的 video 腿),
        // isVideoFullscreen 是宿主 @State (4139 同款直接赋值先例)。
        player.mode = .video
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 种子: 时间轴先 (harnessSeedSubtitles 内含 reset), 译文行秒键
        // 对齐 cue.from (0/2.5/5 → 直读命中), 翻译偏好开。
        player.subtitles.harnessSeedSubtitles(duration: 12.0)
        // subtitleDualAvailable 门要求词行非空 (translations 非空只是
        // 第二条腿), 种单行主轨喂词面; overlay 渲染门 (VideoViews) 同查。
        player.subtitles.harnessSeedSubtitleLyrics([
            LyricLine(time: "00:00.00", text: "CC00"),
            LyricLine(time: "00:02.50", text: "CC01"),
            LyricLine(time: "00:05.00", text: "CC02"),
        ])
        player.subtitles.harnessSeedSubtitleTranslationLines([
            LyricLine(time: "00:00.00", text: "t zero"),
            LyricLine(time: "00:02.50", text: "t two five"),
            LyricLine(time: "00:05.00", text: "t five"),
        ])
        LyricsTranslationPreference.set(true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        // 拍1: 钉门双读——暂停态命中 CC00 (livePlaybackSeconds=0 免挂流),
        // 译文表 0.0 键直读, 双语门开。
        let cue1 = player.subtitles.timeline.cue(at: 0.0)
        let hit = player.subtitles.translations[0.0] ?? "nil"
        let dual = player.subtitleDualAvailable
        player.note("overlay baseline cue=\(cue1?.text ?? "nil") trans0=\(hit) dual=\(dual) expected cue=CC00 trans0=t zero dual=true")
        TestHarness.writeMarker(mode: "smoke", name: "306-subtitle-overlay")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("306-subtitle-overlay") { cont.resume() }
        }
        // 拍2: 关翻译偏好——overlay 面只剩主轨行, 开关存储腿翻转。
        LyricsTranslationPreference.set(false)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let prefOff = LyricsTranslationPreference.isOn()
        player.note("overlay translation off pref=\(prefOff) expected pref=false")
        TestHarness.writeMarker(mode: "smoke", name: "306-subtitle-overlay-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("306-subtitle-overlay-2") { cont.resume() }
        }
        // 还原净零: 偏好复位 (feat 210 默认真) → 全屏退出+mode 回原 →
        // 全量 reset 清时间轴 (残留会挡真实曲目下次 load 的 isEmpty 门)
        // + 译文/语言行清空 → 队列快照回写 (播表+在播曲原样)。
        LyricsTranslationPreference.set(true)
        isVideoFullscreen = false
        player.mode = preMode
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.subtitles.harnessSeedSubtitles(duration: 0)
        player.subtitles.harnessSeedSubtitleLyrics([])
        player.subtitles.harnessSeedSubtitleTranslationLines([])
        player.subtitles.harnessSeedSubtitleLans([])
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let modeOK = player.mode == preMode
        player.note("overlay probe done restored mode=\(modeOK) expected mode=true")
        TestHarness.writeMarker(mode: "smoke", name: "306-subtitle-overlay-restored")
        // done.txt 单点终局承接 (307 承接 306), finishSmoke 移交新链尾。
    }

    /// 307-comment-delete:删除自己的评论净零单拍——306 移交链尾后开
    /// 评论 sheet 常规页签 (免挂流种子 smoke-rpid-1 mid=3), 种
    /// harnessCommentsLoginMid 让首条种子行过 isOwn 门, 经
    /// TestHarness.commentDeleteTrigger 直取首条 own 行走真提交路径。
    /// CI 无 SESSDATA → deleteReply .notLoggedIn → biliLoginHint 回执,
    /// 行不摘除 (种子行留存即判据面), 单次回报接 continuation 落 note。
    /// 还原=收 sheet+种子门/mid/触发器清零。无网络腿 (未登录本地短路)。
    /// done.txt 单点终局随本窗, 链尾最后一只 finishSmoke。
    func runCommentDeleteProbe() async {
        // 链门: 306 的 restored marker (双门分离契约)。
        print("HARNESS commentDeleteProbe: waiting for 306 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("306-subtitle-overlay-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 呈现态先归零再开拍 (sheet 栈跨窗残留教训)。
        if player.presentedSheet != nil {
            player.presentedSheet = nil
            try? await Task.sleep(nanoseconds: 800_000_000)
        }
        TestHarness.harnessCommentsSeeded = true
        player.harnessCommentsLoginMid = 3
        // 拍1: 开评论 sheet 常规页签, 首条 own 种子行过 isOwn 门。
        player.presentedSheet = .comments(player.track.bvid)
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        var receipt = "no-report"
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.commentDeleteReport = { notice in
                receipt = notice
                TestHarness.commentDeleteReport = nil
                cont.resume()
            }
            TestHarness.commentDeleteTrigger?()
        }
        player.note("comment delete receipt=\(receipt) expected=\(PlaybackState.biliLoginHint)")
        TestHarness.writeMarker(mode: "smoke", name: "307-comment-delete")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("307-comment-delete") { cont.resume() }
        }
        // 还原净零: 收 sheet + 种子门/mid/触发器清零 (每窗自清不靠后窗)。
        player.presentedSheet = nil
        TestHarness.harnessCommentsSeeded = false
        player.harnessCommentsLoginMid = nil
        TestHarness.commentDeleteTrigger = nil
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("comment delete probe done restored live=\(player.presentedSheet == nil) expected=true")
        TestHarness.writeMarker(mode: "smoke", name: "307-comment-delete-restored")
        // 链尾 finishSmoke 单点兜底移交 334 (摘调用不是写注释)。
    }

    /// 334-stats-reset (feat 334 重置收听统计) 尾窗: 307 移交链尾。
    /// 284 pending 闸真提交双拍: 拍1 begin+confirm 冻结清零面+撤销 pill
    /// 武装面, 5s 快照窗内先 undo 再等 ack (50205936107 前例, ack 往返
    /// 可能吃满窗口); 拍2 合并复原面 (快照逐键取大补回)。判据走本地
    /// 计数镜像+offer 回执, 零网络腿。链尾 finishSmoke 单点兜底随本窗。
    func runStatsResetProbe() async {
        print("HARNESS statsResetProbe: waiting for 307 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("307-comment-delete-restored", retries: 7200) { cont.resume() }
        }
        let defaults = UserDefaults.standard
        let oldTally = defaults.object(forKey: LocalPlayCounter.storageKey)
        let oldHistory = defaults.object(forKey: LocalPlayHistory.storageKey)
        let oldCounts = player.playCounts
        let oldRecent = player.recentBvids
        // 跨 launch 残留净化: 覆盖式种 23-recap 同款计数种子 (合成 bvid 三键)。
        player.harnessSeedRecap(tally: ["BV334SeedA": 12, "BV334SeedB": 5, "BV334SeedC": 4], history: [:])
        try? await Task.sleep(nanoseconds: 800_000_000)
        if player.listenStatsTotal != 21 || player.playCounts.count != 3 {
            print("HARNESS statsResetProbe: seed short, parking chain"); fflush(stdout)
            player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                       mirrorCounts: oldCounts, mirrorRecent: oldRecent)
            player.note("stats reset probe seed short total=" + String(player.listenStatsTotal) + " keys=" + String(player.playCounts.count))
            TestHarness.writeMarker(mode: "smoke", name: "334-stats-reset")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("334-stats-reset") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "334-stats-reset-restored")
            return
        }
        player.presentedSheet = .stats
        try? await Task.sleep(nanoseconds: 800_000_000)
        // 拍1: 284 闸真提交——begin 挂闸, confirm 摘闸+清零+武装撤销 pill。
        player.beginStatsReset()
        let gateOn = player.pendingStatsReset
        player.confirmStatsReset()
        try? await Task.sleep(nanoseconds: 800_000_000)
        let cleared = player.listenStatsTotal == 0 && player.playCounts.isEmpty
        let offer = player.statsResetUndoOffer()
        player.note("stats reset cleared total=" + String(player.listenStatsTotal)
            + " keys=" + String(player.playCounts.count)
            + " gateOn=" + String(gateOn)
            + " cleared=" + String(cleared)
            + " offer=" + (offer?.message ?? "nil")
            + " expected total=0 keys=0 cleared=true offer armed")
        TestHarness.writeMarker(mode: "smoke", name: "334-stats-reset")
        // 5s 快照窗内先 undo 再等 ack (50205936107: ack 往返可能吃满窗口)。
        let undone = player.undoStatsReset()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let afterUndoTotal = player.listenStatsTotal
        let afterUndoKeys = player.playCounts.count
        let offerGone = player.statsResetUndoOffer() == nil
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("334-stats-reset") { cont.resume() }
        }
        // 拍2: 合并复原面——快照逐键取大补回, 镜像走 store 真源。
        let mergedOK = undone && afterUndoTotal == 21 && afterUndoKeys == 3 && offerGone
        player.note("stats reset undone ok=" + String(undone)
            + " total=" + String(afterUndoTotal) + " keys=" + String(afterUndoKeys)
            + " offerGone=" + String(offerGone)
            + " expected total=21 keys=3 offerGone=true mergedOK=" + String(mergedOK))
        TestHarness.writeMarker(mode: "smoke", name: "334-stats-reset-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("334-stats-reset-2") { cont.resume() }
        }
        // 还原: 关 sheet + 快照双向回写 (store 对象原样+镜像快照)。
        player.presentedSheet = nil
        player.harnessRestoreRecap(storedTally: oldTally, storedHistory: oldHistory,
                                   mirrorCounts: oldCounts, mirrorRecent: oldRecent)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("stats reset probe restored total=" + String(player.listenStatsTotal)
            + " keys=" + String(player.playCounts.count)
            + " live=" + String(player.presentedSheet == nil) + " expected live=true")
        print("HARNESS statsResetProbe: restored total=" + String(player.listenStatsTotal)); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "334-stats-reset-restored")
    }
    /// 335-shazam-play (feat 335 识曲历史行「播放」) 尾窗: 334 移交后
    /// 过继 336-liked-row-menu, finishSmoke 单点兜底随 336 窗。识别词直放镜像窗 (零网络腿, 302 同构
    /// 快照识曲历史): 拍1 空白词 guard 面——playShazamHistoryText 空白
    /// 词 trim 后空必无声 no-op, 轨道/队列/呈现面/搜索页种子四观察面全
    /// 冻结; 拍2 行存活面——种子两行经 sheet 渲染源 ordered() 投影可见
    /// 且 no-op 调用不碰 store。真实搜索+选行+挂载腿 CI 免挂流测不到
    /// (113 降级面判例), playPick 选行纯函数 core 钉测三针。判据走 note 链。
    func runShazamPlayProbe() async {
        print("HARNESS shazamPlayProbe: waiting for 334 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("334-stats-reset-restored", retries: 7200) { cont.resume() }
        }
        let defaults = UserDefaults.standard
        let oldRows = searchHistory.matches
        let trackBvid = player.track.bvid
        let queueCount = player.queue.count
        searchHistory.matches = []
        let now = Date().timeIntervalSince1970
        searchHistory.record(SongMatchHistoryEntry(title: "335songA", artist: nil, verdict: "ok", timestamp: now))
        searchHistory.record(SongMatchHistoryEntry(title: "335songB", artist: "artB", verdict: nil, timestamp: now - 10))
        guard SongMatchHistoryStore.ordered(defaults: defaults).count == 2 else {
            searchHistory.matches = oldRows
            player.note("shazam play probe seed short rows=" + String(SongMatchHistoryStore.ordered(defaults: defaults).count))
            print("HARNESS shazamPlayProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "335-shazam-play")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("335-shazam-play") { cont.resume() }
            }
            TestHarness.writeMarker(mode: "smoke", name: "335-shazam-play-restored")
            return
        }
        // 拍1: 空白词 guard 面——trim 后空串必 no-op, 四观察面全冻结。
        await player.playShazamHistoryText("   ")
        try? await Task.sleep(nanoseconds: 500_000_000)
        let sameTrack = player.track.bvid == trackBvid
        let sameQueue = player.queue.count == queueCount
        let noSheet = player.presentedSheet == nil
        let noSeed = player.pendingSearchSeed == nil
        let noopOK = sameTrack && sameQueue && noSheet && noSeed
        let nowBvid = player.track.bvid
        player.note("shazam play noop noopOK=" + String(noopOK)
            + " track=" + nowBvid
            + " queue=" + String(player.queue.count)
            + " expected noopOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "335-shazam-play")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("335-shazam-play") { cont.resume() }
        }
        let rowsOK = searchHistory.matches.count == 2 && SongMatchHistoryStore.ordered(defaults: defaults).count == 2
        player.note("shazam play rows rowsOK=" + String(rowsOK) + " expected rowsOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "335-shazam-play-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("335-shazam-play-2") { cont.resume() }
        }
        // 还原: 整表回写快照行, 净零。
        searchHistory.matches = oldRows
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.note("shazam play probe restored rows=" + String(SongMatchHistoryStore.ordered(defaults: defaults).count)
            + " expected rows=" + String(oldRows.count))
        print("HARNESS shazamPlayProbe: restored rows=" + String(SongMatchHistoryStore.ordered(defaults: defaults).count)); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "335-shazam-play-restored")
    }

    /// 336-liked-row-menu (feat 336 喜欢页行菜单补全) 尾窗: 335 过继链尾,
    /// finishSmoke 单点兜底随本窗。294/66 种子样板镜像窗 (零网络写腿):
    /// 双门等 335 restored marker, harnessClearLikes 清残留后快照队列,
    /// harnessSeedLikedQueue 种 3 行真 cid (BVlike0/1/2) 逐条 toggleLike
    /// 留痕, 开曲库 sheet 叠喜欢 sheet——selection==nil 分支的行尾 Menu
    /// 七项补全就住这张页。Menu 无程序化展开 API (CI 盲), 拍1 直呼菜单
    /// label 同款动作证明接线形状: presentPlaylistPicker(.toggle(item:))
    /// 开统一 picker 面 (336 新挂 SaveToPlaylistSheet 宿主进
    /// SavedTracksPage, model 旗+模式双非空判据), dismissPlaylistPicker
    /// 双 nil 净零, appendToQueue([item]) 队列 3→4; 拍2 冻结面; 还原
    /// harnessClearLikes + harnessRestoreQueue 净零。真实菜单展开与
    /// 七项逐个点击 CI 免挂流测不到。
    func runLikedRowMenuProbe() async {
        print("HARNESS likedRowMenuProbe: waiting for 335 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("335-shazam-play-restored", retries: 7200) { cont.resume() }
        }
        player.harnessClearLikes()
        let preRows = player.queue
        let preIndex = player.queueIndex
        let preTrack = player.track
        player.harnessSeedLikedQueue()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.toggleLike(bvid: "BVlike0")
        player.toggleLike(bvid: "BVlike1")
        player.toggleLike(bvid: "BVlike2")
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isLibraryPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        player.isLikedPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        guard let item = player.queue.first(where: { $0.bvid == "BVlike2" }) else {
            player.note("liked row menu probe seed short rows=" + String(player.queue.count))
            print("HARNESS likedRowMenuProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "336-liked-row-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("336-liked-row-menu") { cont.resume() }
            }
            // parking 契约与主路径同构欠 -2 拍 (run 50824353190 审计:
            // 欠拍分支只还 base+restored 时 -2 png 永缺恒红)。
            TestHarness.writeMarker(mode: "smoke", name: "336-liked-row-menu-2")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("336-liked-row-menu-2") { cont.resume() }
            }
            probePicker.request = nil
            player.harnessClearLikes()
            player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
            TestHarness.writeMarker(mode: "smoke", name: "336-liked-row-menu-restored")
            return
        }
        // 拍1: 菜单 label 同款动作接线面——Menu 无程序化展开, 直呼两项
        // 纯本地动作 (picker 开关/加队列) 证明 item→动作链与 336 新挂
        // picker 宿主 (SavedTracksPage) 的旗面。
        probePicker.present(.toggle(item: item))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let pickerOK = probePicker.request != nil
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 300_000_000)
        let pickerResetOK = probePicker.request == nil
        let queueBeforeAppend = player.queue.count
        player.appendToQueue([item])
        try? await Task.sleep(nanoseconds: 500_000_000)
        let appendOK = player.queue.count == queueBeforeAppend + 1
        let likesOK = player.likedBvids.count == 3
            && LocalLikeStore.ordered() == ["BVlike2", "BVlike1", "BVlike0"]
        player.note("liked row menu probe picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likes=\(likesOK)")
        print("HARNESS likedRowMenuProbe: picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "336-liked-row-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("336-liked-row-menu") { cont.resume() }
        }
        // 拍2: 冻结面——picker 关死, 队列长度 (3 种子行+1 append 行),
        // 镜像 3 行不变 (菜单动作直呼未碰点赞态)。
        let frozenOK = probePicker.request == nil
            && player.queue.count == 4
            && player.likedBvids.count == 3
        player.note("liked row menu probe frozen frozenOK=\(frozenOK) expected frozenOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "336-liked-row-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("336-liked-row-menu-2") { cont.resume() }
        }
        // 还原: 关页+清点赞+队列快照净零 (66 契约)。
        player.isLikedPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isLibraryPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        probePicker.request = nil
        player.harnessClearLikes()
        player.harnessRestoreQueue(storedRows: preRows, storedIndex: preIndex, storedTrack: preTrack)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS likedRowMenuProbe: restored rows=\(player.queue.count) expected=\(preRows.count)"); fflush(stdout)
        player.note("liked row menu probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "336-liked-row-menu-restored")
    }

    /// 337-cache-row-menu (feat 337 缓存页行菜单) 尾窗: 336 过继链尾,
    /// finishSmoke 单点兜底随本窗。299/336 混合样板镜像窗 (零网络写腿):
    /// 双门等 336 restored marker, 299 残留防御 (shuffle/关页/清盘/限额)
    /// + 队列快照, harnessSeedLibraryLetters + 3 份合成缓存 (A0 1MB/A1
    /// 2MB/孤儿 3MB 字节降序锁行序, 先 createDirectory) 种 A0 锚行, 开
    /// 缓存页。Menu 无程序化展开 (CI 盲), 拍1 直呼菜单 label 同款动作
    /// 证接线形状——track 锚四项取三: presentPlaylistPicker 开关旗面
    /// (CacheView 新挂 SaveToPlaylistSheet 宿主=死接线门族第五成员)、
    /// appendToQueue 计数、toggleLike(bvid:item:) on/off 镜像;
    /// favToBilibili 是网络写腿不直呼。拍2 冻结面; 还原 299 契约净零
    /// (含 harnessRestoreLibraryLetters)。真实菜单展开与逐项点击 CI
    /// 免挂流测不到。
    private func runCacheRowMenuProbe() async {
        print("HARNESS cacheRowMenuProbe: waiting for 336 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("336-liked-row-menu-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御 (299 同构): isShuffle 是持久化档, 种子门前强制回非随
        // 机; 关页 + 清盘 + 限额回 mb200。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.isCacheManagerPresented = false
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        // 队列快照 (52 契约): 本体不碰播放, 快照全交 harnessRestoreQueue。
        let preState = player.harnessSnapshotQueue()
        // 点赞残留防御 (336 契约): 菜单点赞腿镜像断言隐含空集前提。
        player.harnessClearLikes()
        // 曲库种子 + 三份合成缓存, A0 为锚行; 先 createDirectory (281 判
        // 例: 目录全仓唯一创建点是 AudioCache.download)。
        player.harnessSeedLibraryLetters()
        var seeded = 0
        do {
            try FileManager.default.createDirectory(at: StreamCache.directory, withIntermediateDirectories: true)
            for (name, mb) in [("BV1FT30HLetterA0-0.audio", 1),
                               ("BV1FT30HLetterA1-0.audio", 2),
                               ("BV1sel2970x-999.audio", 3)] {
                try Data(count: mb * 1_048_576).write(to: StreamCache.directory.appendingPathComponent(name))
                seeded += 1
            }
        } catch {
            player.note("cache row menu probe seed failure seeded=" + String(seeded) + " error=" + String(describing: error))
        }
        player.refreshCacheStats()
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let seededOK = player.cachedTracks.count == 3 && player.cacheBytesUsed == 6 * 1_048_576
        guard seededOK, let anchorTrack = player.libraryTrack(bvid: "BV1FT30HLetterA0", cid: 0) else {
            player.note("cache row menu probe seed short rows=" + String(player.cachedTracks.count))
            print("HARNESS cacheRowMenuProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "337-cache-row-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("337-cache-row-menu") { cont.resume() }
            }
            player.isCacheManagerPresented = false
            player.clearStreamCache()
            player.setCacheQuota(.mb200)
            player.harnessClearLikes()
            player.harnessSeedQueueOrigin(origin: preOrigin)
            player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
            player.harnessRestoreLibraryLetters()
            // 338 链尾移交: finishSmoke 随 338 窗单点兜底 (294 判例,
            // parking 分支同摘防双 finalizer 并发竞争)。
            TestHarness.writeMarker(mode: "smoke", name: "337-cache-row-menu-restored")
            return
        }
        player.isCacheManagerPresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 拍1: 菜单 label 同款动作接线面——Menu 无程序化展开, 直呼三项纯
        // 本地动作证明 track 锚行→动作链与 337 新挂 picker 宿主 (CacheView)
        // 的旗面。点赞 toggleLike(bvid:item:) 与菜单逐字同款。
        probePicker.present(.toggle(item: anchorTrack))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let pickerOK = probePicker.request != nil
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 300_000_000)
        let pickerResetOK = probePicker.request == nil
        let queueBeforeAppend = player.queue.count
        player.appendToQueue([anchorTrack])
        try? await Task.sleep(nanoseconds: 500_000_000)
        let appendOK = player.queue.count == queueBeforeAppend + 1
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOnOK = player.likedBvids.contains("BV1FT30HLetterA0")
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOffOK = !player.likedBvids.contains("BV1FT30HLetterA0")
        let actionsOK = seededOK && pickerOK && pickerResetOK && appendOK && likeOnOK && likeOffOK
        player.note("cache row menu probe picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)")
        print("HARNESS cacheRowMenuProbe: actions=\(actionsOK) picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "337-cache-row-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("337-cache-row-menu") { cont.resume() }
        }
        // 拍2: 冻结面——picker 关死, 队列长度 (快照行+1 append 行), 点赞
        // 镜像 off (菜单动作直呼净零), 缓存页仍开着。
        let frozenOK = probePicker.request == nil
            && player.isCacheManagerPresented
            && player.queue.count == ((preState.rows as? [DemoTrack])?.count ?? 0) + 1
            && !player.likedBvids.contains("BV1FT30HLetterA0")
        player.note("cache row menu probe frozen frozenOK=\(frozenOK) expected frozenOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "337-cache-row-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("337-cache-row-menu-2") { cont.resume() }
        }
        // 还原净零 (299 契约): 关页 → 清盘+限额 → shuffle/origin 复位 →
        // 队列快照回写 → 曲库种子还原。
        player.isCacheManagerPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        player.clearStreamCache()
        player.setCacheQuota(.mb200)
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        player.harnessClearLikes()
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = player.cacheBytesUsed == 0 && player.cachedTracks.isEmpty
        print("HARNESS cacheRowMenuProbe: restored bytes=\(player.cacheBytesUsed) ok=\(restored) expected=0/true"); fflush(stdout)
        player.note("cache row menu probe restored ok=\(restored)")
        TestHarness.writeMarker(mode: "smoke", name: "337-cache-row-menu-restored")
        // 338 链尾移交: finishSmoke 随 338 窗单点兜底。
    }


    /// 338-search-row-menu (feat 338 搜索行菜单) 尾窗: 337 承接链尾,
    /// finishSmoke 单点兜底移交 339 (336/337 混合样板镜像窗)。双门等 337
    /// restored marker; 种子走 156 harnessBestMatchRows/Query 侧门
    /// (onAppear 一次消费落 results, 免网络) + 337 同款曲库字母种子锚行
    /// (queueSearchResult 内 rememberTracks 落库即库行刷新, 还原走字母
    /// 快照覆盖)。拍1 直呼菜单 label 同款动作证接线形状: picker 旗面
    /// (338 新挂 MusicSearchView 宿主)、queueSearchResult (行 enqueue
    /// (.append) cid 已知零网络追加路径同款)、点赞 toggleLike 逐字同款
    /// on/off; Menu 无程序化展开 CI 盲 (113 降级面判例同族)。拍2 冻结
    /// 面; 还原净零 (关搜索 tab+点赞清+队列快照回写+曲库种子还原)。
    private func runSearchRowMenuProbe() async {
        print("HARNESS searchRowMenuProbe: waiting for 337 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("337-cache-row-menu-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 搜索 tab 关回 (isSearchPresented 计算属性 setter,
        // tab 语义非 sheet) + 四枚种子门清空 (156 契约同构) + 点赞镜像
        // 清空 (336 契约); isShuffle 持久化档强制回非随机 (299)。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.isSearchPresented = false
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessBestMatchRows = nil
        player.harnessBestMatchQuery = nil
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preState = player.harnessSnapshotQueue()
        let baseQueueCount = (preState.rows as? [DemoTrack])?.count ?? 0
        player.harnessClearLikes()
        // 曲库种子: 337 同款字母种子, 锚行 A0 命中零网络。
        player.harnessSeedLibraryLetters()
        guard let anchorTrack = player.libraryTrack(bvid: "BV1FT30HLetterA0", cid: 0) else {
            player.note("search row menu probe seed short")
            print("HARNESS searchRowMenuProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "338-search-row-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("338-search-row-menu") { cont.resume() }
            }
            player.harnessClearLikes()
            player.harnessSeedQueueOrigin(origin: preOrigin)
            player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
            player.harnessRestoreLibraryLetters()
            TestHarness.writeMarker(mode: "smoke", name: "338-search-row-menu-restored")
            return
        }
        // 种子行 + 呈现搜索 tab (156 同构: onAppear 一次消费, 免网络落行)。
        let anchorItem = BiliSearchItem(bvid: "BV1FT30HLetterA0",
                                        title: "search row menu probe anchor",
                                        author: "probe",
                                        durationSeconds: 120,
                                        pic: nil,
                                        play: 100)
        player.harnessBestMatchRows = [anchorItem]
        player.harnessBestMatchQuery = "probe"
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let consumedOK = player.harnessBestMatchRows == nil && player.harnessBestMatchQuery == nil
        // 拍1: 菜单 label 同款动作接线面——picker 旗面 (338 新挂宿主)、
        // queueSearchResult (行 enqueue(.append) cid 已知路径同款)、点赞
        // toggleLike(bvid:item:) 与菜单逐字同款。
        probePicker.present(.toggle(item: anchorTrack))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let pickerOK = probePicker.request != nil
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 300_000_000)
        let pickerResetOK = probePicker.request == nil
        let queueBeforeAppend = player.queue.count
        player.queueSearchResult(anchorItem, cid: 999901, page: nil, next: false)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let appendOK = player.queue.count == queueBeforeAppend + 1
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOnOK = player.likedBvids.contains("BV1FT30HLetterA0")
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOffOK = !player.likedBvids.contains("BV1FT30HLetterA0")
        let actionsOK = consumedOK && pickerOK && pickerResetOK && appendOK && likeOnOK && likeOffOK
        player.note("search row menu probe consumed=\(consumedOK) picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)")
        print("HARNESS searchRowMenuProbe: actions=\(actionsOK) consumed=\(consumedOK) picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "338-search-row-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("338-search-row-menu") { cont.resume() }
        }
        // 拍2: 冻结面——picker 关死, 搜索 tab 仍开着 (种子行冻结在面上),
        // 队列长度 (快照行+1), 点赞镜像 off (菜单动作直呼净零)。
        let frozenOK = probePicker.request == nil
            && player.isSearchPresented
            && player.queue.count == baseQueueCount + 1
            && !player.likedBvids.contains("BV1FT30HLetterA0")
        player.note("search row menu probe frozen frozenOK=\(frozenOK) expected frozenOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "338-search-row-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("338-search-row-menu-2") { cont.resume() }
        }
        // 还原净零 (52 契约): 关搜索 tab → 点赞清 → shuffle/origin 复位 →
        // 队列快照回写 → 曲库种子还原 (rememberTracks 落库被字母快照覆盖)。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        player.harnessClearLikes()
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = !player.likedBvids.contains("BV1FT30HLetterA0") && player.queue.count == baseQueueCount
        print("HARNESS searchRowMenuProbe: restored ok=\(restored) expected=true"); fflush(stdout)
        player.note("search row menu probe restored ok=\(restored)")
        TestHarness.writeMarker(mode: "smoke", name: "338-search-row-menu-restored")
        // 339 链尾移交: finishSmoke 随 339 窗单点兜底。
    }


    /// 339-library-row-menu (feat 339 曲库行菜单) 尾窗: 338 承接链尾,
    /// finishSmoke 单点兜底移交 340 (337/338 混合样板镜像窗)。双门等 338
    /// restored marker; 种子走 337/338 同款曲库字母种子锚行 BV1FT30HLetterA0
    /// (libraryTrack(bvid:cid:) 免网络命中, 点赞镜像/队列/字母快照三还原)。
    /// 拍1 直呼菜单 label 同款动作证接线形状 (曲目行 contextMenu
    /// 339 新增面): presentPlaylistPicker (.toggle 同款新挂宿主——337 已挂
    /// LibraryView 死接线门族第二成员, 本窗复用)、appendToQueue (行菜单
    /// 「加入队列」同款)、点赞 toggleLike 逐字同款 on/off; Menu 无程序化
    /// 展开 CI 盲 (113 降级面判例同族)。拍2 冻结面 (picker 无+队列快照行
    /// +1+未点赞); 还原净零 (点赞清+shuffle/origin 复位+队列快照回写+曲库
    /// 种子还原)。本体无网络腿。
    private func runLibraryRowMenuProbe() async {
        print("HARNESS libraryRowMenuProbe: waiting for 338 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("338-search-row-menu-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 搜索 tab 关回 (338 残留) + 四枚种子门清空 (156 契约
        // 同构) + 点赞镜像清空 (336 契约); isShuffle 持久化档强制回非随机。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.isSearchPresented = false
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessBestMatchRows = nil
        player.harnessBestMatchQuery = nil
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preState = player.harnessSnapshotQueue()
        let baseQueueCount = (preState.rows as? [DemoTrack])?.count ?? 0
        player.harnessClearLikes()
        // 曲库种子: 337/338 同款字母种子, 锚行 A0 命中零网络。
        player.harnessSeedLibraryLetters()
        guard let anchorTrack = player.libraryTrack(bvid: "BV1FT30HLetterA0", cid: 0) else {
            player.note("library row menu probe seed short")
            print("HARNESS libraryRowMenuProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "339-library-row-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("339-library-row-menu") { cont.resume() }
            }
            player.harnessClearLikes()
            player.harnessSeedQueueOrigin(origin: preOrigin)
            player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
            player.harnessRestoreLibraryLetters()
            TestHarness.writeMarker(mode: "smoke", name: "339-library-row-menu-restored")
            return
        }
        // 拍1: 菜单 label 同款动作接线面——picker 旗面 (337 宿主同款)、
        // appendToQueue (「加入队列」逐字同款)、点赞 toggleLike(bvid:item:)
        // 与菜单逐字同款。曲库行 isCurrent 门挂「下一首播放」不直呼
        // (快照种子行非播放行, 面上恒不显示)。
        probePicker.present(.toggle(item: anchorTrack))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let pickerOK = probePicker.request != nil
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 300_000_000)
        let pickerResetOK = probePicker.request == nil
        let queueBeforeAppend = player.queue.count
        player.appendToQueue([anchorTrack])
        try? await Task.sleep(nanoseconds: 500_000_000)
        let appendOK = player.queue.count == queueBeforeAppend + 1
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOnOK = player.likedBvids.contains("BV1FT30HLetterA0")
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOffOK = !player.likedBvids.contains("BV1FT30HLetterA0")
        let actionsOK = pickerOK && pickerResetOK && appendOK && likeOnOK && likeOffOK
        player.note("library row menu probe picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)")
        print("HARNESS libraryRowMenuProbe: actions=\(actionsOK) picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "339-library-row-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("339-library-row-menu") { cont.resume() }
        }
        // 拍2: 冻结面——picker 关死, 队列长度 (快照行+1), 点赞镜像 off
        // (菜单动作直呼净零)。
        let frozenOK = probePicker.request == nil
            && player.queue.count == baseQueueCount + 1
            && !player.likedBvids.contains("BV1FT30HLetterA0")
        player.note("library row menu probe frozen frozenOK=\(frozenOK) expected frozenOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "339-library-row-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("339-library-row-menu-2") { cont.resume() }
        }
        // 还原净零 (52 契约): 点赞清 → shuffle/origin 复位 → 队列快照回写
        // → 曲库种子还原 (rememberTracks 落库被字母快照覆盖)。
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        player.harnessClearLikes()
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = !player.likedBvids.contains("BV1FT30HLetterA0") && player.queue.count == baseQueueCount
        print("HARNESS libraryRowMenuProbe: restored ok=\(restored) expected=true"); fflush(stdout)
        player.note("library row menu probe restored ok=\(restored)")
        TestHarness.writeMarker(mode: "smoke", name: "339-library-row-menu-restored")
        // 340 链尾移交: finishSmoke 随 340 歌单详情行菜单窗单点兜底。
    }

    /// 340-playlist-row-menu (feat 340 歌单详情行菜单) 尾窗: 339 承接链尾,
    /// finishSmoke 单点兜底随本窗 (338/339 混合样板镜像窗)。双门等 339
    /// restored marker; 种子走 31 同款队列本尊演练歌单 (saveQueueAsPlaylist
    /// 只存队列快照, 碰不到存储里既有歌单) + harnessPlaylistDetailName 详情
    /// 门, 锚行取 playlistTracks 存储序首行 (免挂流样本行, 零网络);
    /// insertQueueRows 盲插不去重, 已在队列的锚行 appendToQueue 同样 +1。
    /// 拍1 直呼菜单 label 同款动作证接线形状 (PlaylistDetailView trackRow
    /// contextMenu 340 新增面): presentPlaylistPicker (.toggle 同款新挂
    /// 宿主——340 补挂 PlaylistDetailView 死接线门族第七处)、appendToQueue
    /// (「加入队列」逐字同款)、点赞 toggleLike 逐字同款 on/off; Menu 无
    /// 程序化展开 CI 盲 (113 降级面判例同族)。拍2 冻结面 (picker 无+队列
    /// 快照行+1+未点赞); 还原净零 (详情门关+演练歌单删+点赞清+shuffle/
    /// origin 复位+队列快照回写)。本体无网络腿。
    // Late captures can start over 30 minutes into the simulator run.
    private func runPlaylistRowMenuProbe() async {
        print("HARNESS playlistRowMenuProbe: waiting for 339 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("339-library-row-menu-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: 搜索 tab 关回 (338 残留) + 四枚种子门清空 (156 契约
        // 同构) + 点赞镜像清空 (336 契约); isShuffle 持久化档强制回非随机。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.isSearchPresented = false
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessBestMatchRows = nil
        player.harnessBestMatchQuery = nil
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preState = player.harnessSnapshotQueue()
        let baseQueueCount = (preState.rows as? [DemoTrack])?.count ?? 0
        player.harnessClearLikes()
        // 歌单种子: 31 同款队列本尊演练歌单, 详情门 harness 呈现, 锚行取
        // 存储序首行。队列空 (前置窗异常) 时走 parking, base png 照还
        // (parking 契约: base marker → ack → restored, 01c27aa)。
        let seedName = "行菜单演练"
        player.saveQueueAsPlaylist(named: seedName)
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        guard let anchorTrack = player.playlistTracks(name: seedName).first else {
            player.note("playlist row menu probe seed short")
            print("HARNESS playlistRowMenuProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "340-playlist-row-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("340-playlist-row-menu") { cont.resume() }
            }
            player.harnessClearLikes()
            player.harnessSeedQueueOrigin(origin: preOrigin)
            player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
            player.deletePlaylist(seedName)
            TestHarness.writeMarker(mode: "smoke", name: "340-playlist-row-menu-restored")
            return
        }
        player.harnessPlaylistDetailName = seedName
        player.isPlaylistDetailHarnessPresented = true
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        // 拍1: 菜单 label 同款动作接线面——picker 旗面 (340 新挂宿主同款)、
        // appendToQueue (「加入队列」逐字同款)、点赞 toggleLike(bvid:item:)
        // 与菜单逐字同款。歌单行 isCurrent 门挂「下一首播放」不直呼
        // (样本行非播放行, 面上恒不显示)。
        probePicker.present(.toggle(item: anchorTrack))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let pickerOK = probePicker.request != nil
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 300_000_000)
        let pickerResetOK = probePicker.request == nil
        let queueBeforeAppend = player.queue.count
        player.appendToQueue([anchorTrack])
        try? await Task.sleep(nanoseconds: 500_000_000)
        let appendOK = player.queue.count == queueBeforeAppend + 1
        player.toggleLike(bvid: anchorTrack.bvid, item: anchorTrack)
        let likeOnOK = player.likedBvids.contains(anchorTrack.bvid)
        player.toggleLike(bvid: anchorTrack.bvid, item: anchorTrack)
        let likeOffOK = !player.likedBvids.contains(anchorTrack.bvid)
        let actionsOK = pickerOK && pickerResetOK && appendOK && likeOnOK && likeOffOK
        player.note("playlist row menu probe picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)")
        print("HARNESS playlistRowMenuProbe: actions=\(actionsOK) picker=\(pickerOK) reset=\(pickerResetOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "340-playlist-row-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("340-playlist-row-menu") { cont.resume() }
        }
        // 拍2: 冻结面——picker 关死, 队列长度 (快照行+1), 点赞镜像 off
        // (菜单动作直呼净零)。
        let frozenOK = probePicker.request == nil
            && player.queue.count == baseQueueCount + 1
            && !player.likedBvids.contains(anchorTrack.bvid)
        player.note("playlist row menu probe frozen frozenOK=\(frozenOK) expected frozenOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "340-playlist-row-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("340-playlist-row-menu-2") { cont.resume() }
        }
        // 还原净零 (52 契约): 详情门关 → 演练歌单删 → 点赞清 →
        // shuffle/origin 复位 → 队列快照回写。
        player.isPlaylistDetailHarnessPresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.deletePlaylist(seedName)
        try? await Task.sleep(nanoseconds: 500_000_000)
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        player.harnessClearLikes()
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = !player.likedBvids.contains(anchorTrack.bvid)
            && player.queue.count == baseQueueCount
            && player.playlistTracks(name: seedName).isEmpty
        print("HARNESS playlistRowMenuProbe: restored ok=\(restored) expected=true"); fflush(stdout)
        player.note("playlist row menu probe restored ok=\(restored)")
        TestHarness.writeMarker(mode: "smoke", name: "340-playlist-row-menu-restored")
        // 链尾移交 342: finishSmoke 单点兜底由 342-homefeed-card-menu 承接
        // (摘调用不是写注释)。
    }

    /// 341-related-row-menu (feat 341 相关歌曲行菜单八项) 尾窗: 340 承接
    /// 链尾, finishSmoke 单点兜底随本窗 (267/338 混合样板镜像窗)。双门等
    /// 340 restored marker; 种子走 267 同款 harnessSetPlayerRelated 直注
    /// (target 钉在队尾 bvid, 队列预览短路 loadPlayerRelated 不撕
    /// 注入) + sheet 呈现, 锚行取注入序首行 (免挂流样本行, 零网络)。
    /// 拍1 直呼菜单 label 同款动作证接线形状 (RelatedSongsView contextMenu
    /// 341 新增面): presentPlaylistPicker (.toggle 同款新挂宿主——341 补挂
    /// RelatedSongsView 死接线门族第八处)、queueSearchResult (「下一首播
    /// 放/加入队列」cid 已知路径逐字同款, next 双向都钉)、点赞 toggleLike
    /// 逐字同款 on/off; favToBilibili 写腿不直呼 (170 安全门)。
    /// Menu 无程序化展开 CI 盲 (113 降级面判例同族)。拍2 冻结面 (picker 无
    /// +队列 +2+未点赞); 还原净零 (sheet 关+注入归默认+点赞清+shuffle/
    /// origin 复位+队列快照回写)。本体无网络腿。
    private func runRelatedRowMenuProbe() async {
        print("HARNESS relatedRowMenuProbe: waiting for 340 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("340-playlist-row-menu-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: sheet 栈跨窗残留先归零 (267 契约) + 四枚种子门清空
        // (156 契约同构) + 点赞镜像清空 (336 契约); isShuffle 持久化档
        // 强制回非随机 (299)。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.presentedSheet = nil
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessBestMatchRows = nil
        player.harnessBestMatchQuery = nil
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preState = player.harnessSnapshotQueue()
        let baseQueueCount = (preState.rows as? [DemoTrack])?.count ?? 0
        player.harnessClearLikes()
        // 相关种子: 267 同款 harnessSetPlayerRelated 直注, target 钉在队尾
        // bvid——队列预览短路 loadPlayerRelated 才不撕注入 (网络腿
        // 禁令)。cid 取 999921..999923 独数族 (338 判例)。队列空 (前置窗
        // 异常) 时走 parking, base png 照还 (parking 契约: base marker →
        // ack → restored, 01c27aa)。
        guard let seededRows = preState.rows as? [DemoTrack], !seededRows.isEmpty else {
            player.note("related row menu probe seed short")
            print("HARNESS relatedRowMenuProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "341-related-row-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("341-related-row-menu") { cont.resume() }
            }
            player.harnessClearLikes()
            player.harnessSeedQueueOrigin(origin: preOrigin)
            player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
            TestHarness.writeMarker(mode: "smoke", name: "341-related-row-menu-restored")
            return
        }
        let originalRepeat = player.repeatMode
        player.repeatMode = .off
        let seedBvid = player.relatedSeed?.bvid ?? player.track.bvid
        let anchorItem = BiliSearchItem(bvid: "BVrel0", title: "related row menu probe anchor",
                                        author: "probe", durationSeconds: 120, pic: nil, play: 100)
        let injected: [BiliRelatedRow] = [
            BiliRelatedRow(item: anchorItem, cid: 999921),
            BiliRelatedRow(item: BiliSearchItem(bvid: "BVrel1", title: "rel1", author: "probe",
                                                durationSeconds: 60, pic: nil, play: 0), cid: 999922),
            BiliRelatedRow(item: BiliSearchItem(bvid: "BVrel2", title: "rel2", author: "probe",
                                                durationSeconds: 60, pic: nil, play: 0), cid: 999923),
        ]
        player.harnessSetPlayerRelated(injected, for: seedBvid)
        player.presentedSheet = .queue
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        let sheetOK = player.playerRelatedRows?.first?.item.bvid == "BVrel0"
        // 拍1: 菜单 label 同款动作接线面——picker 旗面 (341 新挂宿主同款)、
        // queueSearchResult next 双向 (「下一首播放/加入队列」cid 已知路径
        // 逐字同款)、点赞 toggleLike(bvid:item:) 与菜单逐字同款。相关行
        // isCurrent 门挂「下一首播放」: 锚行 BVrel0 ≠ 在播 bvid, 面上恒
        // 显示, next 直呼合法。
        probePicker.present(.toggle(item: player.searchTrack(anchorItem, cid: 999921, page: nil)))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let pickerOK = probePicker.request != nil
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 300_000_000)
        let pickerResetOK = probePicker.request == nil
        let queueBeforeNext = player.queue.count
        player.queueSearchResult(anchorItem, cid: 999921, page: nil, next: true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let nextOK = player.queue.count == queueBeforeNext + 1
            && player.queue.contains { $0.bvid == "BVrel0" }
        let queueBeforeAppend = player.queue.count
        player.queueSearchResult(anchorItem, cid: 999921, page: nil, next: false)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let appendOK = player.queue.count == queueBeforeAppend + 1
        player.toggleLike(bvid: "BVrel0", item: player.searchTrack(anchorItem, cid: 999921, page: nil))
        let likeOnOK = player.likedBvids.contains("BVrel0")
        player.toggleLike(bvid: "BVrel0", item: player.searchTrack(anchorItem, cid: 999921, page: nil))
        let likeOffOK = !player.likedBvids.contains("BVrel0")
        let actionsOK = sheetOK && pickerOK && pickerResetOK && nextOK && appendOK && likeOnOK && likeOffOK
        player.note("related row menu probe sheet=\(sheetOK) picker=\(pickerOK) reset=\(pickerResetOK) next=\(nextOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)")
        print("HARNESS relatedRowMenuProbe: actions=\(actionsOK) sheet=\(sheetOK) picker=\(pickerOK) reset=\(pickerResetOK) next=\(nextOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "341-related-row-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("341-related-row-menu") { cont.resume() }
        }
        // 拍2: 冻结面——picker 关死, 队列长度 (快照行+2), 点赞镜像 off
        // (菜单动作直呼净零)。
        let frozenOK = probePicker.request == nil
            && player.queue.count == baseQueueCount + 2
            && !player.likedBvids.contains("BVrel0")
        player.note("related row menu probe frozen frozenOK=\(frozenOK) expected frozenOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "341-related-row-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("341-related-row-menu-2") { cont.resume() }
        }
        // 还原净零 (52 契约): sheet 关 → 注入归默认 (rows=[] target="",
        // 267 契约) → 点赞清 → shuffle/origin 复位 → 队列快照回写。
        player.presentedSheet = nil
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessSetPlayerRelated([], for: "")
        player.repeatMode = originalRepeat
        try? await Task.sleep(nanoseconds: 500_000_000)
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        player.harnessClearLikes()
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = player.playerRelatedRows == nil
            && !player.likedBvids.contains("BVrel0")
            && player.queue.count == baseQueueCount
        print("HARNESS relatedRowMenuProbe: restored ok=\(restored) expected=true"); fflush(stdout)
        player.note("related row menu probe restored ok=\(restored)")
        TestHarness.writeMarker(mode: "smoke", name: "341-related-row-menu-restored")
        // 342 链尾移交: finishSmoke 随 342 首页 shelf 卡片菜单窗单点兜底。
    }

    /// 342-homefeed-card-menu (feat 342 首页 shelf 卡片菜单八项) 尾窗: 341
    /// 承接链尾, finishSmoke 单点兜底随本窗 (339/341 混合样板镜像窗)。双门
    /// 等 341 restored marker; 种子走 339 同款曲库字母锚行 BV1FT30HLetterA0
    /// (libraryTrack 免网络命中) + toggleLike 种 liked + 26 契约
    /// harnessSeedHistoryPage 旧时间戳种久未听门槛 (now-90d >= 30d 必进,
    /// ForgottenFavoritesPlan 纯函数复核种子形状), 久未听/最近播放两 shelf
    /// 由同一锚行双面命中 (recentBvids 镜像随 seed 刷新)。拍1 直呼菜单
    /// label 同款动作证接线形状 (HomeFeedView trackCardMenu 342 新增面):
    /// presentPlaylistPicker (.toggle(item:) DemoTrack 直锚——卡片本体即
    /// track 免 searchTrack 合成, 342 补挂 HomeFeed 死接线门族第九处)、
    /// appendToQueue next 双向 (「下一首播放/加入队列」原生队列 API 逐字
    /// 同款)、点赞 toggleLike 逐字同款 on/off; favToBilibili 写腿不直呼
    /// (170 安全门); downloadTracks 不直呼 (免网络契约)。
    /// Menu 无程序化展开 CI 盲 (113 降级面判例同族)。拍2 冻结面 (picker 无
    /// +队列 +2+未点赞); 还原净零 (history 存储快照回写+点赞清+shuffle/
    /// origin 复位+队列快照回写+曲库种子还原)。本体无网络腿。
    private func runHomeFeedCardMenuProbe() async {
        print("HARNESS homeFeedCardMenuProbe: waiting for 341 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("341-related-row-menu-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: 四枚种子门清空 (156 契约同构) + 点赞镜像清空 (336 契约);
        // isShuffle 持久化档强制回非随机 (299)。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.presentedSheet = nil
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessBestMatchRows = nil
        player.harnessBestMatchQuery = nil
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preState = player.harnessSnapshotQueue()
        let baseQueueCount = (preState.rows as? [DemoTrack])?.count ?? 0
        let preHistory = UserDefaults.standard.object(forKey: LocalPlayHistory.storageKey)
        let preRecent = player.recentBvids
        player.harnessClearLikes()
        // 曲库种子: 339 同款字母种子, 锚行 A0 命中零网络。
        player.harnessSeedLibraryLetters()
        guard let anchorTrack = player.libraryTrack(bvid: "BV1FT30HLetterA0", cid: 0) else {
            player.note("homefeed card menu probe seed short")
            print("HARNESS homeFeedCardMenuProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "342-homefeed-card-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("342-homefeed-card-menu") { cont.resume() }
            }
            player.harnessClearLikes()
            player.harnessSeedQueueOrigin(origin: preOrigin)
            player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
            player.harnessRestoreLibraryLetters()
            TestHarness.writeMarker(mode: "smoke", name: "342-homefeed-card-menu-restored")
            return
        }
        // 久未听门槛种子: toggleLike 种 liked (菜单点赞动作同款直呼) + 26
        // 契约 harnessSeedHistoryPage 旧时间戳; recentParts 走空表 =
        // historyTrack 落 libraryFirstIndex 兜底命中 (2783 判例)。形状
        // 复核走 ForgottenFavoritesPlan 纯函数 (298 面同源)。
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        player.harnessSeedHistoryPage(
            entries: ["BV1FT30HLetterA0": Date().timeIntervalSince1970 - 90 * 86_400],
            parts: [:])
        let planOK = ForgottenFavoritesPlan.forgottenBvids(
            liked: player.likedBvids, lastPlayed: player.lastPlayedTable,
            now: Date().timeIntervalSince1970).contains("BV1FT30HLetterA0")
            && player.historyTrack(bvid: "BV1FT30HLetterA0") != nil
        guard planOK else {
            player.note("homefeed card menu probe plan short")
            print("HARNESS homeFeedCardMenuProbe: plan short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "342-homefeed-card-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("342-homefeed-card-menu") { cont.resume() }
            }
            player.harnessClearLikes()
            player.harnessRestoreHistoryPage(storedHistory: preHistory, mirrorRecent: preRecent)
            player.harnessSeedQueueOrigin(origin: preOrigin)
            player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
            player.harnessRestoreLibraryLetters()
            TestHarness.writeMarker(mode: "smoke", name: "342-homefeed-card-menu-restored")
            return
        }
        // 拍1: 菜单 label 同款动作接线面——picker 旗面 (DemoTrack 直锚
        // 同款)、appendToQueue next 双向 (「下一首播放/加入队列」逐字同款)、
        // 点赞 toggleLike(bvid:item:) 与菜单逐字同款。卡片 isCurrent 门挂
        // 「下一首播放」: 锚行 A0 非在播 bvid, 面上恒显示, next 直呼合法。
        probePicker.present(.toggle(item: anchorTrack))
        try? await Task.sleep(nanoseconds: 500_000_000)
        let pickerOK = probePicker.request != nil
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 300_000_000)
        let pickerResetOK = probePicker.request == nil
        let queueBeforeNext = player.queue.count
        player.appendToQueue([anchorTrack], next: true)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let nextOK = player.queue.count == queueBeforeNext + 1
            && player.queue.contains { $0.bvid == "BV1FT30HLetterA0" }
        let queueBeforeAppend = player.queue.count
        player.appendToQueue([anchorTrack])
        try? await Task.sleep(nanoseconds: 500_000_000)
        let appendOK = player.queue.count == queueBeforeAppend + 1
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOffOK = !player.likedBvids.contains("BV1FT30HLetterA0")
        let actionsOK = pickerOK && pickerResetOK && nextOK && appendOK && likeOffOK
        player.note("homefeed card menu probe picker=\(pickerOK) reset=\(pickerResetOK) next=\(nextOK) append=\(appendOK) likeOff=\(likeOffOK)")
        print("HARNESS homeFeedCardMenuProbe: actions=\(actionsOK) picker=\(pickerOK) reset=\(pickerResetOK) next=\(nextOK) append=\(appendOK) likeOff=\(likeOffOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "342-homefeed-card-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("342-homefeed-card-menu") { cont.resume() }
        }
        // 拍2: 冻结面——picker 关死, 队列长度 (快照行+2), 点赞镜像 off
        // (种子 like 已在拍1 收尾 toggleLike 归零, 菜单动作直呼净零)。
        let frozenOK = probePicker.request == nil
            && player.queue.count == baseQueueCount + 2
            && !player.likedBvids.contains("BV1FT30HLetterA0")
        player.note("homefeed card menu probe frozen frozenOK=\(frozenOK) expected frozenOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "342-homefeed-card-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("342-homefeed-card-menu-2") { cont.resume() }
        }
        // 还原净零 (52 契约): history 存储快照回写 (26 契约, absent 清空)
        // → 点赞清 → shuffle/origin 复位 → 队列快照回写 → 曲库种子还原。
        player.harnessRestoreHistoryPage(storedHistory: preHistory, mirrorRecent: preRecent)
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        player.harnessClearLikes()
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = !player.likedBvids.contains("BV1FT30HLetterA0")
            && player.queue.count == baseQueueCount
            && player.recentBvids == preRecent
        print("HARNESS homeFeedCardMenuProbe: restored ok=\(restored) expected=true"); fflush(stdout)
        player.note("homefeed card menu probe restored ok=\(restored)")
        TestHarness.writeMarker(mode: "smoke", name: "342-homefeed-card-menu-restored")
        // 链尾移交 344: finishSmoke 单点兜底由 344-player-menu 承接
    }

    /// 344-player-menu (feat 344 播放页「更多」菜单当前曲目域) 尾窗: 342 承
    /// 接链尾。免挂流零网络窗——菜单本体是 UIKit Menu 拍不到打开态, 证据面
    /// 走同款模型合同直驱: presentPlaylistPicker(.toggle(item: player.track))
    /// 即菜单「加入歌单」按钮的一比一通路, 拍1 冻结 picker 挂载面 (旗+mode
    /// 载荷 bvid 对齐当前曲目); 拍2 走 picker 行按钮同款 togglePlaylist 合同
    /// 翻转 membership (279 模板), 判据走数据面; 还原净零 (关 picker → 删
    /// 种子歌单 → 空值前提重建)。
    func runPlayerMenuAddProbe() async {
        // 双门分离 (57→60 跨窗竞速判例): +3s dispatch 时 342 仍握着自己的
        // ack, 本窗须等 342 restored marker 而非共享同一文件同瞬双放行。
        print("HARNESS playerMenuAddProbe: waiting for 342 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("342-homefeed-card-menu-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: picker 旗/查询词先归零 (present 合同本会清, 跨 launch
        // 残留判例要求空值前提重建)。
        probePicker.request = nil
        // 种子幂等: 先删同名残留再种 (烟窗种子覆盖赋值禁 += 判例)。
        let menuNames = ["烟344甲", "烟344乙"]
        for name in menuNames { player.deletePlaylist(name) }
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preCount = player.playlists.count
        for name in menuNames { LocalPlaylistStore.create(name) }
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let listsSeeded = player.playlists.count == preCount + 2
        // 拍1: 菜单「加入歌单」同款通路直挂 picker, mode 载荷对齐当前曲目。
        probePicker.present(.toggle(item: player.track))
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        var modeOK = false
        if let mode = probePicker.request?.mode, case .toggle(let item) = mode {
            modeOK = item.bvid == player.track.bvid
        }
        let ok1 = probePicker.request != nil && modeOK && listsSeeded
        print("HARNESS playerMenuAddProbe probe: mounted=" + String(probePicker.request != nil) + " mode=" + String(modeOK) + " lists=" + String(player.playlists.count) + "/" + String(preCount + 2) + " ok=" + String(ok1) + ", writing marker"); fflush(stdout)
        player.note("player menu probe mounted mode=" + String(modeOK) + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "344-player-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("344-player-menu") { cont.resume() }
        }
        // 拍2: picker 行按钮同款合同 togglePlaylist——当前曲目入「烟344甲」,
        // membership 镜像翻转即数据面判据 (279 模板)。
        let before = player.isInPlaylist("烟344甲", bvid: player.track.bvid)
        player.togglePlaylist("烟344甲", item: player.track)
        let after = player.isInPlaylist("烟344甲", bvid: player.track.bvid)
        let ok2 = !before && after
        print("HARNESS playerMenuAddProbe probe: toggle " + String(before) + "->" + String(after) + " ok=" + String(ok2) + ", writing marker"); fflush(stdout)
        player.note("player menu probe toggle=" + String(after) + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "344-player-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("344-player-menu-2") { cont.resume() }
        }
        // 还原净零: 关 picker → 删 2 歌单 → 空值前提重建。
        probePicker.request = nil
        try? await Task.sleep(nanoseconds: 600_000_000)
        for name in menuNames { player.deletePlaylist(name) }
        player.harnessRefreshPlaylists()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredOK = player.playlists.count == preCount && probePicker.request == nil
        print("HARNESS playerMenuAddProbe probe: restored lists=" + String(player.playlists.count) + "/" + String(preCount) + " ok=" + String(restoredOK)); fflush(stdout)
        player.note("player menu probe restored ok=" + String(restoredOK))
        TestHarness.writeMarker(mode: "smoke", name: "344-player-menu-restored")
        // 链尾移交 348-track-video: finishSmoke 单点兜底由
        // 348-track-video-restored 承接 (摘调用不是写注释——fa90ceb 判例)。
    }

    /// 348-track-video (feat 348 每曲音视频偏好记忆) 尾窗: 344 承接链尾,
    /// finishSmoke 单点兜底移交本窗。全窗免解析——AAC M4A 真字节 fixture
    /// 预播到 StreamCache, prepareTrack 缓存命中挂载, needsStream 恒
    /// false, apply 钩翻形后 requestStreams 在咽喉前归零 (零网络窗)。
    /// 四拍: 拍1 记录钩 (forceVideo 摆初态→真切换落 [[key,"Song"]]),
    /// 拍2 apply 去重 (同键双写 apply 归一为恰一行), 拍3 同形 no-op 负例
    /// (guard target != mode 挡住), 拍4 无记忆负例 (空 store 挂缓存不写)。
    /// 还原净零: 清 store + 清缓存 fixture + harnessRestoreQueue。
    /// 遥控腿缺一拍 (suppression 门): isExpensive CI 非确定性, 门本体已
    /// 由 core 钉测覆盖 (tests/CorePlaybackTests.swift)。
    func runTrackVideoMemoryProbe() async {
        print("HARNESS trackVideoMemoryProbe probe: waiting for 344 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("344-player-menu-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: 呈现栈/sheet/随机态先归零 (263 同款)。
        player.isPlayerPresented = false
        player.isQueuePresented = false
        if player.isShuffle { player.toggleShuffle() }
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessTrackVideoClear()
        player.clearStreamCache()
        try? await Task.sleep(nanoseconds: 300_000_000)
        let preState = player.harnessSnapshotQueue()
        let track = DemoTrack.bilibiliSample
        let key = PlaybackState.trackVideoKey(cid: track.cid, bvid: track.bvid)
        let seeded = player.harnessSeedTrackAudioFixture(bvid: track.bvid, cid: track.cid)
        player.note("trackVideoMemory seeded ok=" + String(seeded))
        // 拍1 记录钩: forceVideo 摆 .video 初态 (该门不写 store), 再真
        // setPlaybackMode(.audio) 走记录钩落 [[key,"Song"]]。
        player.harnessForceVideoMode()
        player.isPlayerPresented = true
        try? await Task.sleep(nanoseconds: 500_000_000)
        await player.playTracks([track])
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.togglePlayback()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let pairs1 = LocalTrackVideoStore.pairs()
        let ok1 = player.mode == .audio && pairs1 == [[key, "Song"]]
        player.note("trackVideoMemory beat1 record ok=" + String(ok1) + " pairs=" + String(pairs1.count))
        TestHarness.writeMarker(mode: "smoke", name: "348-track-video")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("348-track-video") { cont.resume() }
        }
        // 拍2 apply 去重: forceVideo 再摆 .video (该门仍不写), 真
        // setPlaybackMode(.audio) 记录钩再写同键——apply 滤旧后追加归一,
        // 期望恰一行 "Song"。audio 条目仍挂载, requestStreams 零网络。
        player.harnessForceVideoMode()
        try? await Task.sleep(nanoseconds: 400_000_000)
        player.setPlaybackMode(.audio)
        try? await Task.sleep(nanoseconds: 600_000_000)
        let pairs2 = LocalTrackVideoStore.pairs()
        let remembered = PlaybackState.rememberedTrackVideoMode(pairs: pairs2, key: key)
        let ok2 = pairs2.count == 1 && remembered == "Song" && player.mode == .audio
        player.note("trackVideoMemory beat2 dedupe ok=" + String(ok2) + " pairs=" + String(pairs2.count))
        TestHarness.writeMarker(mode: "smoke", name: "348-track-video-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("348-track-video-2") { cont.resume() }
        }
        // 拍3 同形 no-op 负例: 清空后已在 .audio 再请求 .audio, 记录钩
        // guard target != mode 直接挡, store 恒空。
        player.harnessTrackVideoClear()
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.setPlaybackMode(.audio)
        try? await Task.sleep(nanoseconds: 400_000_000)
        let pairs3 = LocalTrackVideoStore.pairs()
        let ok3 = pairs3.isEmpty && player.mode == .audio
        player.note("trackVideoMemory beat3 noop ok=" + String(ok3) + " pairs=" + String(pairs3.count))
        TestHarness.writeMarker(mode: "smoke", name: "348-track-video-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("348-track-video-3") { cont.resume() }
        }
        // 拍4 无记忆负例: 空 store 重挂同曲, 缓存命中不写 store, 形态
        // 保持 .audio 不翻。
        player.clearStreamCache()
        _ = player.harnessSeedTrackAudioFixture(bvid: track.bvid, cid: track.cid)
        try? await Task.sleep(nanoseconds: 300_000_000)
        await player.playTracks([track])
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.togglePlayback()
        try? await Task.sleep(nanoseconds: 400_000_000)
        let pairs4 = LocalTrackVideoStore.pairs()
        let ok4 = pairs4.isEmpty && player.mode == .audio
        player.note("trackVideoMemory beat4 nomemory ok=" + String(ok4) + " pairs=" + String(pairs4.count))
        TestHarness.writeMarker(mode: "smoke", name: "348-track-video-4")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("348-track-video-4") { cont.resume() }
        }
        // 还原净零: 关面 → 排水 → 清 store → 清 fixture → 快照回灌。
        player.isPlayerPresented = false
        try? await Task.sleep(nanoseconds: 400_000_000)
        player.harnessTrackVideoClear()
        player.clearStreamCache()
        try? await Task.sleep(nanoseconds: 300_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restoredClean = LocalTrackVideoStore.pairs().isEmpty
        player.note("trackVideoMemory restored clean=" + String(restoredClean))
        TestHarness.writeMarker(mode: "smoke", name: "348-track-video-restored")
        // 链尾移交 349-queue-row-menu: finishSmoke 单点兜底由
        // 349-queue-row-menu-restored 承接 (摘调用不是写注释——fa90ceb 判例)。
    }

    /// 349-queue-row-menu (feat 349 播放页菜单家族收官) 尾窗: 348 承接链尾,
    /// finishSmoke 单点兜底随本窗 (339 混合样板镜像窗, 种子行直呼菜单域)。
    /// 双门等 348 restored marker; 种子走 337-339 同款曲库字母种子锚行
    /// BV1FT30HLetterA0 (libraryTrack(bvid:cid:) 免网络命中, 点赞镜像/队列/
    /// 字母快照三还原)。拍1 直呼菜单 label 同款动作证接线形状 (A1 当前曲目
    /// 域 TrackFeedbackActions/TrackLinkActions 直挂 + A5 「加入队列」
    /// isQueued 门): appendToQueue 门关面 (队列 +1) → isQueued mediaID 镜像
    /// 翻真 (禁用态同款谓词) → toggleLike 逐字同款 on/off → copyTrackLink
    /// 剪贴板 (113 车道同款证据) → favToBilibili 直呼 (pushVideoFav 带
    /// -autoSmoke 豁免零网络 no-op, 镜像恒 off 证 CI 面净零); Menu 禁用态
    /// 无程序化展开 CI 盲 (113 降级面判例同族)。拍2 冻结面 (队列快照行 +1
    /// +门镜像真+未点赞+剪贴板原样); 还原净零 (点赞清+shuffle/origin 复位
    /// +队列快照回写+曲库种子还原)。本体无网络腿。
    private func runQueueRowMenuProbe() async {
        print("HARNESS queueRowMenuProbe: waiting for 348 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("348-track-video-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: 搜索 tab 关回 + 四枚种子门清空 (156 契约同构) + 点赞
        // 镜像清空 (336 契约); isShuffle 持久化档强制回非随机。
        let preShuffle = player.isShuffle
        if preShuffle { player.toggleShuffle() }
        let preOrigin = player.queueOrigin
        player.isSearchPresented = false
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        player.harnessBestMatchRows = nil
        player.harnessBestMatchQuery = nil
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        let preState = player.harnessSnapshotQueue()
        let baseQueueCount = (preState.rows as? [DemoTrack])?.count ?? 0
        player.harnessClearLikes()
        // 曲库种子: 337-339 同款字母种子, 锚行 A0 命中零网络。
        player.harnessSeedLibraryLetters()
        guard let anchorTrack = player.libraryTrack(bvid: "BV1FT30HLetterA0", cid: 0) else {
            player.note("queue row menu probe seed short")
            print("HARNESS queueRowMenuProbe: seed short, parking chain"); fflush(stdout)
            TestHarness.writeMarker(mode: "smoke", name: "349-queue-row-menu")
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                TestHarness.waitForAck("349-queue-row-menu") { cont.resume() }
            }
            player.harnessClearLikes()
            player.harnessSeedQueueOrigin(origin: preOrigin)
            player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
            player.harnessRestoreLibraryLetters()
            TestHarness.writeMarker(mode: "smoke", name: "349-queue-row-menu-restored")
            // 链尾兜底: parking 分支也欠 finishSmoke (种子短路径若不收链,
            // runner 永无 done.txt 烧满 ack 预算)。
            TestHarness.finishSmoke()
            return
        }
        // 拍1: 菜单 label 同款动作接线面——A5 isQueued 门镜像先关后开
        // (appendToQueue 落队后谓词翻真=禁用态同款谓词), A1 点赞/复制链接/
        // 收藏逐字同款。favToBilibili 是网络写腿但 -autoSmoke 豁免短路
        // (MusicPlayerModel pushVideoFav DEBUG 门), 直呼零网络证入口接线。
        let gateBefore = player.queue.contains(where: { $0.mediaID == anchorTrack.mediaID })
        let queueBeforeAppend = player.queue.count
        player.appendToQueue([anchorTrack])
        try? await Task.sleep(nanoseconds: 500_000_000)
        let appendOK = player.queue.count == queueBeforeAppend + 1
        let gateAfter = player.queue.contains(where: { $0.mediaID == anchorTrack.mediaID })
        let gateOK = !gateBefore && gateAfter
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOnOK = player.likedBvids.contains("BV1FT30HLetterA0")
        player.toggleLike(bvid: "BV1FT30HLetterA0", item: anchorTrack)
        let likeOffOK = !player.likedBvids.contains("BV1FT30HLetterA0")
        let linkURL = anchorTrack.bilibiliURL
        player.copyTrackLink(linkURL)
        let copyOK = UIPasteboard.general.string == linkURL.absoluteString
        let favMirrorBefore = player.bilibiliFavBvids.contains("BV1FT30HLetterA0")
        player.favToBilibili(bvid: "BV1FT30HLetterA0")
        try? await Task.sleep(nanoseconds: 300_000_000)
        let favMirrorAfter = player.bilibiliFavBvids.contains("BV1FT30HLetterA0")
        let favOK = !favMirrorBefore && !favMirrorAfter
        let actionsOK = gateOK && appendOK && likeOnOK && likeOffOK && copyOK && favOK
        player.note("queue row menu probe gate=\(gateOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK) copy=\(copyOK) fav=\(favOK)")
        print("HARNESS queueRowMenuProbe: actions=\(actionsOK) gate=\(gateOK) append=\(appendOK) likeOn=\(likeOnOK) likeOff=\(likeOffOK) copy=\(copyOK) fav=\(favOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "349-queue-row-menu")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("349-queue-row-menu") { cont.resume() }
        }
        // 拍2: 冻结面——门镜像仍真, 队列长度 (快照行+1), 点赞镜像 off,
        // 剪贴板原样 (菜单动作直呼净零)。
        let frozenOK = gateAfter
            && player.queue.count == baseQueueCount + 1
            && !player.likedBvids.contains("BV1FT30HLetterA0")
            && UIPasteboard.general.string == linkURL.absoluteString
        player.note("queue row menu probe frozen frozenOK=\(frozenOK) expected frozenOK=true")
        TestHarness.writeMarker(mode: "smoke", name: "349-queue-row-menu-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("349-queue-row-menu-2") { cont.resume() }
        }
        // 还原净零 (52 契约): 点赞清 → shuffle/origin 复位 → 队列快照回写
        // → 曲库种子还原 (rememberTracks 落库被字母快照覆盖)。
        if player.isShuffle != preShuffle { player.toggleShuffle() }
        player.harnessClearLikes()
        player.harnessSeedQueueOrigin(origin: preOrigin)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        player.harnessRestoreLibraryLetters()
        try? await Task.sleep(nanoseconds: 500_000_000)
        let restored = !player.likedBvids.contains("BV1FT30HLetterA0") && player.queue.count == baseQueueCount
        print("HARNESS queueRowMenuProbe: restored ok=\(restored) expected=true"); fflush(stdout)
        player.note("queue row menu probe restored ok=\(restored)")
        TestHarness.writeMarker(mode: "smoke", name: "349-queue-row-menu-restored")
        // finishSmoke 单点兜底移交 350-search-face (284 判例链尾归属)。
    }

    /// 350-search-face (feat 350 搜索查询面持久化) 尾窗: 349 承接链尾,
    /// finishSmoke 单点兜底移交本窗。免挂流持久化窗: 查询词/时长档/类型
    /// 三维经 LocalSearchFaceStore 冷启动记忆——拍1 直接种 store 后零种子
    /// 呈现, 验 onAppear restore 回灌 (门镜像 harnessSearchFaceRestored
    /// 即执行判据, note 通道); 拍2 经既有 harnessSearchQuery 种子契约走
    /// 真实 runSearch, 验执行侧 save 落盘 (plain keyword else 分支是唯一
    /// 写点); 拍3 清空 store 再呈现, 验空存储让路 (restore 守卫
    /// !term.isEmpty, 门保持 nil)。onAppear 顺序无关: restore 先于种子
    /// 消费, 拍2 门值残留 "晴天" 属预期, store 断言只认 "稻香"。
    private func runSearchFacePersistProbe() async {
        print("HARNESS searchFacePersistProbe: waiting for 349 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("349-queue-row-menu-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: store 三键清空 + 搜索种子/侧门归零 (跨 launch 残留铁律)。
        player.presentedSheet = nil
        player.harnessSearchQuery = nil
        player.harnessSearchDuration = nil
        player.harnessSearchResults = nil
        player.harnessSearchFaceRestored = nil
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.termStorageKey)
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.durationStorageKey)
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.kindStorageKey)
        let preOK = LocalSearchFaceStore.term().isEmpty && player.harnessSearchFaceRestored == nil

        // 拍1: restore——种面 (晴天/10-30分/视频) 后零种子呈现, 门镜像
        // 即回灌执行证据; 时长/类型档还原面由截图目检 + core 钉测盖。
        LocalSearchFaceStore.save(term: "晴天")
        LocalSearchFaceStore.save(duration: .mid10to30)
        LocalSearchFaceStore.save(kind: .videos)
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        let restoreOK = player.harnessSearchFaceRestored == "晴天" && preOK
        player.note("search face restore ok=\(restoreOK) door=\(player.harnessSearchFaceRestored ?? "nil")")
        print("HARNESS searchFacePersistProbe: restore ok=\(restoreOK) door=\(player.harnessSearchFaceRestored ?? "nil")"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "350-search-face-1")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("350-search-face-1") { cont.resume() }
        }

        // 拍2: save——重呈现先关后开 (sheet-and-cover 铁律), 种子契约
        // 消费 runSearch("稻香"), else 分支 save 三键; 换词对照拍1 的
        // "晴天" 锁死 save 真源是执行侧而非呈现侧。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessSearchQuery = "稻香"
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        let savedOK = LocalSearchFaceStore.term() == "稻香"
            && LocalSearchFaceStore.duration() == .all && LocalSearchFaceStore.kind() == .videos
        player.note("search face save ok=\(savedOK) term=\(LocalSearchFaceStore.term())")
        print("HARNESS searchFacePersistProbe: save ok=\(savedOK) term=\(LocalSearchFaceStore.term())"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "350-search-face-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("350-search-face-2") { cont.resume() }
        }

        // 拍3: 空存储让路——三键 removeObject 后再呈现, restore 守卫
        // !term.isEmpty 直接 return, 门保持 nil (absence 证明)。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessSearchFaceRestored = nil
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.termStorageKey)
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.durationStorageKey)
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.kindStorageKey)
        player.isSearchPresented = true
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        let emptyOK = player.harnessSearchFaceRestored == nil && LocalSearchFaceStore.term().isEmpty
        player.note("search face empty ok=\(emptyOK) door=\(player.harnessSearchFaceRestored ?? "nil")")
        print("HARNESS searchFacePersistProbe: empty ok=\(emptyOK)"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "350-search-face-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("350-search-face-3") { cont.resume() }
        }

        // 还原净零: 关 sheet + 种子/结果/store 三键清零。队列/播放全程
        // 未碰 (门镜像自身即断言面)。
        player.isSearchPresented = false
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.harnessSearchQuery = nil
        player.harnessSearchResults = nil
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.termStorageKey)
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.durationStorageKey)
        UserDefaults.standard.removeObject(forKey: LocalSearchFaceStore.kindStorageKey)
        player.note("search face probe done restored")
        print("HARNESS searchFacePersistProbe: restored, finishing smoke"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "350-search-face-restored")
        // finishSmoke 单点兜底移交 351-download-auto-retry (284 判例链尾归属)。
    }

    /// 351-download-auto-retry (feat 351 智能下载失败自动重试) 尾窗: 350 承
    /// 接链尾, finishSmoke 单点兜底移交本窗。免挂流账面窗: 探针直呼
    /// smokeRecordDownloadFailure 走真实落账路径 (计数+排程), 种 bvid "0"/
    /// cid 0 行永不挂载、不造真网络腿。拍1 自动回队——暂停旗门住真排水,
    /// 失败 1s 后自动进队列 (attempts=1→queue=1 同名同值双证); 拍2 去重+
    /// 计数——同行再失败 attempts=2、排程醒后队列已有行不重复回队
    /// (queue 仍 1); 拍3 门关挂起——账面清零转离线, 失败排程醒后
    /// smartDownloadsAllowed=false 挂起 (attempts=1 但 queue=0, 与拍1 的
    /// attempts=1→queue=1 成对照); 还原净零。
    private func runDownloadAutoRetryProbe() async {
        print("HARNESS downloadAutoRetryProbe: waiting for 350 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("350-search-face-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: 失败清单/队列/重试账面归零, 暂停旗门住真排水腿。
        player.smokeSeedDownloadFailures([])
        player.smokeSeedDownloadQueue([])
        player.smokeResetDownloadRetryState()
        player.setDownloadQueuePaused(true)
        // 探针提速: 基准延迟 5s→1s, 用完还原; 喜欢集快照+种 "0" 过 plan 门。
        let likedBefore = player.likedBvids
        player.smokeSeedLikedBvids(["0"])
        StreamCache.downloadAutoRetryBaseDelay = 1
        let base = DemoTrack.bilibiliSample
        let row = DemoTrack(
            title: "autoretry0",
            artist: "AutoRetry",
            artworkURL: base.artworkURL,
            lyrics: base.lyrics,
            bilibiliURL: base.bilibiliURL,
            bvid: "0", cid: 0,
            duration: base.duration,
            version: base.version,
            lyricsTranslation: base.lyricsTranslation)
        try? await Task.sleep(nanoseconds: 500_000_000)

        // 拍1: 自动回队——失败落账 attempts=1, 1s 排程醒后自动进队列
        // (暂停旗让排水不启动, 只验账面与队列增长)。
        player.smokeRecordDownloadFailure(row)
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        let enqOK = player.downloadQueue.count == 1
            && player.downloadRetryAttempts[row.mediaID] == 1
            && player.downloadFailures.count == 1
        print("HARNESS downloadAutoRetryProbe probe: enq queue=\(player.downloadQueue.count) attempts=\(String(describing: player.downloadRetryAttempts[row.mediaID])) ok=\(enqOK), writing marker"); fflush(stdout)
        player.note("download auto retry enq ok=" + String(enqOK))
        TestHarness.writeMarker(mode: "smoke", name: "351-download-auto-retry")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("351-download-auto-retry") { cont.resume() }
        }

        // 拍2: 同行再失败——attempts=2 排程 2s, 醒后队列已有行不重复回队
        // (去重守卫), queue 仍 1。
        player.smokeRecordDownloadFailure(row)
        try? await Task.sleep(nanoseconds: 3_500_000_000)
        let dedupOK = player.downloadQueue.count == 1
            && player.downloadRetryAttempts[row.mediaID] == 2
        print("HARNESS downloadAutoRetryProbe probe: dedup queue=\(player.downloadQueue.count) attempts=\(String(describing: player.downloadRetryAttempts[row.mediaID])) ok=\(dedupOK), writing marker"); fflush(stdout)
        player.note("download auto retry dedup ok=" + String(dedupOK))
        TestHarness.writeMarker(mode: "smoke", name: "351-download-auto-retry-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("351-download-auto-retry-2") { cont.resume() }
        }

        // 拍3: 门关挂起——队列清空+账面清零+转离线, 失败排程醒后
        // smartDownloadsAllowed=false 挂起: attempts=1 但 queue=0。
        player.smokeSeedDownloadQueue([])
        player.setDownloadQueuePaused(true)
        player.smokeResetDownloadRetryState()
        player.smokeSetPathState(expensive: false, constrained: false, available: false)
        player.smokeRecordDownloadFailure(row)
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        let heldOK = player.downloadQueue.count == 0
            && player.downloadRetryAttempts[row.mediaID] == 1
            && player.downloadFailures.count == 1
        print("HARNESS downloadAutoRetryProbe probe: held queue=\(player.downloadQueue.count) attempts=\(String(describing: player.downloadRetryAttempts[row.mediaID])) ok=\(heldOK), writing marker"); fflush(stdout)
        player.note("download auto retry held ok=" + String(heldOK))
        TestHarness.writeMarker(mode: "smoke", name: "351-download-auto-retry-3")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("351-download-auto-retry-3") { cont.resume() }
        }

        // 还原净零: 网络姿态回默认, 账面/清单/队列空集收尾, 喜欢集归还,
        // 基准延迟回 5s。本窗零 UI 腿无需关页。收窗 → -restored marker +
        // 链尾 finishSmoke 单点 (350 移交至此)。
        player.smokeSetPathState(expensive: false, constrained: false, available: true)
        player.smokeSeedDownloadFailures([])
        player.smokeSeedDownloadQueue([])
        player.smokeResetDownloadRetryState()
        player.smokeSeedLikedBvids(Array(likedBefore))
        StreamCache.downloadAutoRetryBaseDelay = 5
        let restored = player.downloadFailures.isEmpty && player.downloadQueue.isEmpty
            && player.downloadRetryAttempts.isEmpty
        print("HARNESS downloadAutoRetryProbe: restored ok=\(restored) expected=true"); fflush(stdout)
        player.note("download auto retry probe restored ok=\(restored)")
        TestHarness.writeMarker(mode: "smoke", name: "351-download-auto-retry-restored")
        // 链尾移交 352: finishSmoke 单点兜底由 352-queue-open-locate 承接
        // (摘调用不是写注释)。
    }

    /// 352-queue-open-locate (feat 352 打开队列自动定位当前曲目) 尾窗:
    /// 351 承接链尾。UI 腿单拍——快照 (harnessSnapshotQueue) 后
    /// harnessSeedLongQueue(count:12, playingIndex:8) 种 12 行免挂流长队
    /// (游标停在 row8), 开队列 sheet: 无定位时 sheet 从顶渲染 row0 先见,
    /// on-open locate (QueueView .task 等 150ms 落位) 应把当前行带到视口
    /// (row8 高亮在首屏顶)。png 证据 = sheet 首屏顶行是 row8; note 链记
    /// count/cursor (滚动位置 model 无法读数, 表面即判据)。还原净零: 收
    /// sheet + harnessRestoreQueue (52 契约) → -restored marker →
    /// finishSmoke 单点 (351 移交至此)。本体无网络腿 (免挂流契约)。
    private func runQueueOpenLocateProbe() async {
        // Two-gate handoff (263 同款): the +3s dispatch fires while 351
        // still holds its ack, so gate on 351's restored marker — ack would
        // resume both windows at the same instant.
        print("HARNESS queueOpenLocateProbe: waiting for 351 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("351-download-auto-retry-restored", retries: 14400) { cont.resume() }
        }
        // 残留防御: 队列 sheet 先归零再开拍 (sheet 栈跨窗残留教训); 随机
        // 态残留防御 (264 同款)——isShuffle 跨窗持久, 拨关让播放序在种子
        // 原序空间, png 行序可读。
        player.isQueuePresented = false
        if player.isShuffle { player.toggleShuffle() }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preState = player.harnessSnapshotQueue()
        player.harnessSeedLongQueue(count: 12, playingIndex: 8)
        try? await Task.sleep(nanoseconds: 500_000_000)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS queueOpenLocateProbe probe: open queue=\(player.queue.count) expected=12 cursor=\(player.queueIndex) expected=8, writing marker"); fflush(stdout)
        player.note("queue open locate rows=\(player.queue.count) cursor=\(player.queueIndex)")
        TestHarness.writeMarker(mode: "smoke", name: "352-queue-open-locate")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("352-queue-open-locate") { cont.resume() }
        }

        // 还原净零: 关 sheet → harnessRestoreQueue 写回预态 (52 契约)。
        // 收窗 → -restored marker + 链尾 finishSmoke 单点 (351 移交至此)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queueOpenLocateProbe: restored rows=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1)"); fflush(stdout)
        player.note("queue open locate probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "352-queue-open-locate-restored")
        // 终点: 352 承接链尾, finishSmoke 单点兜底随本窗 (351 移交至此)。
        TestHarness.finishSmoke()
    }

    /// 263-queue-top (feat 263) 尾窗: 262 承接链尾。队列批量移到顶部
    /// 净零双拍——250 移到底部同构走播放序空间: 快照 (harnessSnapshotQueue)
    /// 后 harnessSeedIpadPane 种 5 行免挂流队列 (playing=0), 开队列 sheet,
    /// moveQueueIndicesToTop{1,3} 相对序整段升到队首 (count 仍 5, 行不删,
    /// 撤销 pill 就地武装; applyQueueOrder 重映射在播游标——老 0 行落新
    /// index 2, 与 250 的游标不动不同), 拍1 冻结换序面; 5s 快照窗内先
    /// undoQueueChange 整段复原再等 ack (过期窗击穿判例), 拍2 冻结复原面;
    /// 还原走 harnessRestoreQueue 净零 (52 契约, 不赌 undo 结果)。
    /// 本体无网络腿 (31/32 免挂流契约)。
    func runQueueTopProbe() async {
        // Serializes with 262's probe (two-gate handoff): the +3s dispatch
        // fires while 262 still holds its ack, so this probe gates on 262's
        // restored marker — ack would resume both windows at the same
        // instant (57→60's cross-probe race, CI 47941000118).
        print("HARNESS queueTopProbe probe: waiting for 262 restored marker"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForMarker("262-queue-origin-restored", retries: 7200) { cont.resume() }
        }
        // 残留防御: 队列 sheet 先归零再开拍 (sheet 栈跨窗残留教训)。
        player.isQueuePresented = false
        // 随机态残留防御 (264 同款): isShuffle 跨窗/跨 launch 持久, 前面
        // shuffle 种子窗的 harnessRestoreQueue 不清它——先条件拨关 (清残留
        // 而非造残留), 再快照, plan 才在原序空间合同。
        if player.isShuffle { player.toggleShuffle() }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let preState = player.harnessSnapshotQueue()
        print("HARNESS queueTopProbe probe: snapshot rows=\(player.queue.count) index=\(player.queueIndex), seeding 5-row pane queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        // 种序投影锚: 各行 cid 互异 (harnessSeedIpadPane cid=base+i), 把活
        // 队列投影回种子下标空间——queuePlaybackOrder 在非随机态恒返
        // identity (死读面, 数组重排读不出), 必须走 cid 投影。
        let seededCids = player.queue.map(\.cid)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        // 批量移到顶部 {1,3}: 相对序整段升顶, 行数不变; 在播游标被
        // applyQueueOrder 重映射 (老 0 行落新 index 2)。
        player.moveQueueRows([player.queueRowIDs[1], player.queueRowIDs[3]], to: .top)
        try? await Task.sleep(nanoseconds: 600_000_000)
        let order1 = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok1 = order1 == [1, 3, 0, 2, 4] && player.queue.count == 5 && player.queueIndex == 2 && player.queueUndoOffer != nil
        print("HARNESS queueTopProbe probe: moveTop order=\(order1) expected=[1, 3, 0, 2, 4] count=\(player.queue.count) expected=5 index=\(player.queueIndex) expected=2 armed=\(player.queueUndoOffer != nil) ok=\(ok1), writing marker"); fflush(stdout)
        player.note("queue top probe order=" + order1.map(String.init).joined(separator: ",") + " ok=" + String(ok1))
        TestHarness.writeMarker(mode: "smoke", name: "263-queue-top")
        // 拍2 撤销必须落在 5s 快照窗内 (undoDismissal 过期 Task,
        // 50205936107 实测 ack 往返击穿 undo=false)——先撤销再等 ack。
        let undone = player.undoQueueChange()
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("263-queue-top") { cont.resume() }
        }
        try? await Task.sleep(nanoseconds: 800_000_000)
        let order2 = player.queue.map { row in seededCids.firstIndex(of: row.cid) ?? -1 }
        let ok2 = undone && order2 == [0, 1, 2, 3, 4] && player.queue.count == 5 && player.queueIndex == 0 && player.queueUndoOffer == nil
        print("HARNESS queueTopProbe probe: undo=\(undone) order=\(order2) expected=[0, 1, 2, 3, 4] count=\(player.queue.count) index=\(player.queueIndex) ok=\(ok2), writing marker"); fflush(stdout)
        player.note("queue top probe undo order=" + order2.map(String.init).joined(separator: ",") + " ok=" + String(ok2))
        TestHarness.writeMarker(mode: "smoke", name: "263-queue-top-2")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("263-queue-top-2") { cont.resume() }
        }
        // 还原净零: 关 sheet → harnessRestoreQueue 写回预态 (52 契约)。
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.harnessRestoreQueue(storedRows: preState.rows, storedIndex: preState.index, storedTrack: preState.track)
        try? await Task.sleep(nanoseconds: 500_000_000)
        print("HARNESS queueTopProbe probe: restored rows=\(player.queue.count) expected=\((preState.rows as? [DemoTrack])?.count ?? -1) index=\(player.queueIndex) expected=\(preState.index)"); fflush(stdout)
        player.note("queue top probe restored")
        TestHarness.writeMarker(mode: "smoke", name: "263-queue-top-restored")
        // 链尾移交 264: finishSmoke 单点兜底由 264-queue-shuffle 承接
        // (摘调用不是写注释)。
    }

    // 32-queue-undo: 队列移出撤销的净零探测——harnessSeedIpadPane 种 5 行
    // 免挂流队列 (1 在播+4 接续), 开队列 sheet 稳定后 removeQueue(at: 2)
    // (撤销 pill 就地武装), 移出与 marker 同一 tick 落笔, 让 pill 的 5s
    // 自动退役窗口整段留给截图 (31 截图无导航栏的教训: 判据别赌时序);
    // ack 后 undoQueueChange 把行插回原位 (playing 游标不动), 队列
    // 回到 5 行, note 链报 count/index/armed 三元判据; 本体无网络腿。
    func runQueueUndoProbe() async {
        // Serializes with 31's probe: the +3s dispatch fires while 31 still
        // holds its ack, and seeding a fresh queue under 31's live drill
        // sheet left 31's restore leg fighting a rewritten queue (CI
        // 47671551568: 31 captured, then silence to the 440s ceiling — 32's
        // marker never surfaced). Waiting for 31's ack before touching any
        // model state makes the tail probes strictly sequential.
        print("HARNESS queueUndoProbe probe: waiting for 31 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("31-playlist-select") { cont.resume() }
        }
        print("HARNESS queueUndoProbe probe: seeding 5-row queue"); fflush(stdout)
        player.harnessSeedIpadPane()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS queueUndoProbe probe: queue count=\(player.queue.count) index=\(player.queueIndex), presenting sheet"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        player.removeQueue(at: 2)
        print("HARNESS queueUndoProbe probe: removed index=2 count=\(player.queue.count) armed=\(player.queueUndoOffer != nil), writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "32-queue-undo")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("32-queue-undo") { cont.resume() }
        }
        let restored = player.undoQueueChange()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS queueUndoProbe probe: undo=\(restored) count=\(player.queue.count) expected=5 index=\(player.queueIndex) expected=0 armed=\(player.queueUndoOffer != nil)"); fflush(stdout)
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 600_000_000)
        player.note("undo probe restored")
    }

    func runVideoGravityProbe() async {
        // Serialization contract: waits for 32's ack before touching the
        // model's gravity or fullscreen state.
        print("HARNESS videoGravityProbe probe: waiting for 32 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("32-queue-undo") { cont.resume() }
        }
        print("HARNESS videoGravityProbe probe: arming gravity=fill, opening fullscreen"); fflush(stdout)
        player.setVideoGravity("fill")
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS videoGravityProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "49-video-gravity")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("49-video-gravity") { cont.resume() }
        }
        isVideoFullscreen = false
        player.setVideoGravity("fit")
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS videoGravityProbe probe: restored gravity=\(UserDefaults.standard.string(forKey: "video_gravity") ?? "") expected=fit"); fflush(stdout)
        player.note("video gravity probe restored")
    }

    func runBackdropProbe() async {
        print("HARNESS backdropProbe probe: waiting for 49 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("49-video-gravity") { cont.resume() }
        }
        print("HARNESS backdropProbe probe: arming backdrop=#ff6633"); fflush(stdout)
        let previous = player.artworkColor
        let probe = ArtworkColor(red: 255, green: 102, blue: 51)
        player.artworkColor = probe
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS backdropProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "50-backdrop")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("50-backdrop") { cont.resume() }
        }
        if player.artworkColor == probe { player.artworkColor = previous }
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.note("dominant backdrop probe restored")
    }

    func runABLoopProbe() async {
        // Same serialization contract as 50: the +3s dispatch fires while
        // 50 still holds its ack, so the probe waits before touching the
        // model's loop window. The arming walks the chip's real two-step
        // path (A first, then B) through the same setter the chip drives,
        // then the fullscreen cover freezes the armed chip — filled white
        // reading A-B 25-75% next to the 画面 chip — while the tick gate
        // underneath is core-pinned. The restore clears the window and
        // closes the cover: session state only, nothing persisted.
        print("HARNESS abLoopProbe probe: waiting for 50 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("50-backdrop") { cont.resume() }
        }
        print("HARNESS abLoopProbe probe: arming A=0.25"); fflush(stdout)
        player.setABLoop(start: 0.25, end: nil)
        print("HARNESS abLoopProbe probe: arming B=0.75"); fflush(stdout)
        player.setABLoop(start: 0.25, end: 0.75)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS abLoopProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "51-abloop")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("51-abloop") { cont.resume() }
        }
        isVideoFullscreen = false
        player.clearABLoop()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS abLoopProbe probe: restored a=\(String(describing: player.abLoopStart)) b=\(String(describing: player.abLoopEnd)) expected=nil nil"); fflush(stdout)
        player.note("a-b loop probe restored")
    }

    func runClearPlayedProbe() async {
        // Same serialization contract as 51: the +3s dispatch fires while 51
        // still holds its ack, so the probe waits before touching the queue.
        // The trim walks the feature's own path: snapshot the pre-state
        // queue, seed five rows with the cursor parked on row 2, run the
        // model's clearPlayed() (removing the two played rows), and the
        // queue sheet freezes the POST-trim list — three rows with the
        // cursor on the former row 2, its toolbar reading the new 清除已播
        // button (disabled at index 0) beside its tail-clear sibling. The
        // restore writes the captured Any? pre-state back untouched; the
        // trim math itself is core-pinned.
        print("HARNESS clearPlayedProbe probe: waiting for 51 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("51-abloop") { cont.resume() }
        }
        let snap = player.harnessSnapshotQueue()
        print("HARNESS clearPlayedProbe probe: pre-state index=\(snap.index) rowsCaptured=\(snap.rows != nil)"); fflush(stdout)
        player.harnessSeedQueue()
        print("HARNESS clearPlayedProbe probe: seeded, trimming played prefix"); fflush(stdout)
        let toast = player.clearPlayed()
        print("HARNESS clearPlayedProbe probe: toast=\(toast ?? "nil") count=\(player.queue.count) index=\(player.queueIndex) expected=3/0"); fflush(stdout)
        player.isQueuePresented = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS clearPlayedProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "52-clear-played")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("52-clear-played") { cont.resume() }
        }
        player.isQueuePresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessRestoreQueue(storedRows: snap.rows, storedIndex: snap.index, storedTrack: snap.track)
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS clearPlayedProbe probe: restored index=\(player.queueIndex) count=\(player.queue.count) expected=\(snap.index)/\(snap.rows.map { (($0 as? [DemoTrack])?.count ?? -1) } ?? -1)"); fflush(stdout)
        player.note("clear played probe restored")
    }

    func runBufferedBarProbe() async {
        print("HARNESS bufferedBarProbe probe: waiting for 52 ack"); fflush(stdout)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("52-clear-played") { cont.resume() }
        }
        print("HARNESS bufferedBarProbe probe: pre-state index=\(player.queueIndex) count=\(player.queue.count)"); fflush(stdout)
        player.harnessBufferedOverride = 0.62
        print("HARNESS bufferedBarProbe probe: buffered=\(Int(player.bufferedProgress(at: player.elapsedSeconds) * 100))% pinned, presenting cover"); fflush(stdout)
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 2_000_000_000)
        print("HARNESS bufferedBarProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "53-buffered-bar")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("53-buffered-bar") { cont.resume() }
        }
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.harnessBufferedOverride = nil
        print("HARNESS bufferedBarProbe probe: restored override=nil buffered=\(Int(player.bufferedProgress(at: player.elapsedSeconds) * 100))%"); fflush(stdout)
        player.note("buffered bar probe restored")
        // done.txt rides the chain-tail probe's own completion, never a
        // concurrent timer (47722516304).
    }

    /// 56-nerdstats smoke lane: waits for 53's ack (serial ack chain),
    /// lifts the stats-for-nerds sheet (the menu item's own sheet — no
    /// network leg), freezes the diagnostic rows at the marker and closes
    /// the sheet after the ack. Zero-state: presentation toggle only.
    func runNerdStatsProbe() async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("53-buffered-bar") { cont.resume() }
        }
        // The 55-driving lane is gone and this probe now resumes on 53's ack
        // directly; the cover dismissal rides that same ack, so the sheet
        // request must still wait out the restore window (run 47801218688:
        // presenting into a live dismissal swallowed the sheet and the capture
        // froze the bare player) before it can attach.
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        player.isNerdStatsPresented = true
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        print("HARNESS nerdStatsProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "56-nerdstats")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("56-nerdstats") { cont.resume() }
        }
        player.isNerdStatsPresented = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS nerdStatsProbe probe: restored"); fflush(stdout)
        player.note("stats for nerds probe restored")
    }

    /// 57-captions smoke lane: waits for 56's ack (serial ack chain),
    /// staggers out the stats sheet's restore window, arms the persisted
    /// subtitle switch through the model setter and seeds ASCII cues every
    /// 2.5s (the sample archive's real CC list is empty — no network leg),
    /// presents the fullscreen cover (the overlay mounts there only —
    /// 11360: the inline artwork square is too cramped — and the restored
    /// surface here is the standard player, so run 47828336936's capture
    /// showed artwork with no caption despite a live seed), freezes the
    /// bottom scrim caption at the marker and clears the seed after the
    /// ack. Zero-state: switch flip + in-memory seed only; the cover is
    /// closed before the seed clears so the final window ends drained.
    func runSubtitleProbe() async {
        // Deep-drain budget (see runLibrarySelectProbe): this wait also
        // anchors at 56's +3 dispatch and spans the whole 37→56 chain
        // (~60s — razor-thin against the default 60s timeout in
        // CI 47933830335, one added middle window from expiring too).
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("56-nerdstats", retries: 7200) { cont.resume() }
        }
        // runNerdStatsProbe closes its sheet ~0.8s after this same ack
        // (47801218688: presenting into a live dismissal window swallows
        // the next presentation), so stagger before arming.
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        if !player.isSubtitlesOn { player.setSubtitlesOn(true) }
        player.subtitles.harnessSeedSubtitles(duration: player.duration)
        // Same affordance presentFullscreen uses: the caption overlay only
        // mounts inside the fullscreen cover, so present it or the capture
        // lands on the artwork surface with nothing to show.
        isVideoFullscreen = true
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS subtitleProbe probe: writing marker"); fflush(stdout)
        TestHarness.writeMarker(mode: "smoke", name: "57-captions")
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            TestHarness.waitForAck("57-captions") { cont.resume() }
        }
        // Drain the cover before the seed clears (smoke-final-window
        // contract: the last window must end with an empty stack).
        isVideoFullscreen = false
        try? await Task.sleep(nanoseconds: 800_000_000)
        player.subtitles.reset()
        try? await Task.sleep(nanoseconds: 800_000_000)
        print("HARNESS subtitleProbe probe: restored"); fflush(stdout)
        player.note("captions probe restored")
        // Gate 1 of the two-gate handoff (see TestHarness.waitForMarker):
        // 60 gates on this restored marker instead of ack-57-captions,
        // which would resume 60 at the same instant this restore leg runs.
        TestHarness.writeMarker(mode: "smoke", name: "57-captions-restored")
    }
}
#endif
