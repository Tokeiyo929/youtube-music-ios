# 播放器实现说明

[功能清单](FEATURE_LEDGER.md) 记录已删除的操作、删除原因和保留范围。

## 状态与播放源

| 对象 | 使用的标识 | 影响范围 |
| --- | --- | --- |
| 歌曲（整个视频） | `bvid` | 曲库、歌单成员、喜欢、收藏、累计次数和最近播放记录 |
| 具体分 P | `(bvid, cid)` | 续播位置、指定分 P 播放、缓存、字幕和音频分析 |
| 队列行 | 独立的 UUID | 同一分 P 重复入队时，移动、移除和多选分别生效 |
| 本次播放 | `trackSelection` | 换曲后旧请求不能替换新播放源。切换音视频和暂停续播沿用同一次播放 |
| 播放指令 | `playbackCommand` | 同一首歌上暂停或手动定位也会取消之前的待播请求 |

- App 入口在 [YouTubeMusicApp.swift](../ios/App/App/YouTubeMusicApp.swift)，负责注入播放器、启动曲库加载、接收快捷动作和系统搜索。
- [MusicPlayerModel.swift](../ios/App/App/MusicPlayerModel.swift) 负责播放队列、音频和视频切换、系统媒体控制。当前 AVPlayerItem 的结束通知交给同一个队列入口处理，排队顺序、循环和播完本曲都在这里裁决。[PlaybackState.swift](../ios/App/App/PlaybackState.swift) 提供纯 Swift 的进度、歌词索引及队列规则。
- [MusicService.swift](../ios/App/App/MusicService.swift) 按当前模式准备播放源，负责解析地址、组装音视频轨和提供备用地址。[BiliDirect.swift](../ios/App/App/BiliDirect.swift) 处理 B 站直连接口。相关推荐和自动接续共用响应解码，缺少 cid 时才查询视频详情。
- [PlaybackClock.swift](../ios/App/App/PlaybackClock.swift) 通过 AVPlayer 的周期和边界回调更新进度、歌词行及 A-B 循环。停播或更换媒体时释放观察者。[PlaybackActivityPublisher.swift](../ios/App/App/PlaybackActivityPublisher.swift) 负责实时活动更新。
- 取播放地址时沿用 B 站登录会话，跳过过期的接口缓存。每次取址的空闲超时为 5 秒，DASH 和 MP4 均未成功且出现暂时性网络或服务故障时，最多补试一次。离线或收到限流回应时停止本轮取址。媒体请求由本机代理转发，不附带登录凭据。
- 在前台展开播放器并稳定播放在线音频后，允许自动视频且使用非计费、未受限的 Wi-Fi 时，每次选曲最多预加载一次对应视频。低电量模式和省流模式下跳过。预加载播放器保持暂停，按当前进度预缓冲，前台退出或收起播放器时取消未使用的预加载。点击视频可接管正在准备的请求，画面层能显示首帧后再淡入。播放诊断记录从点击到播放器进入播放状态的毫秒数，暂停切换则量到画面轨道就绪。
- 音频切视频时保留当前音频，后台准备视频并按实时进度定位。首次尝试最多 5 秒，备用格式最多 7 秒。先复用就绪的画面和同一首歌的播放地址，视频轨道就绪后再切换播放器。点音频、换歌或切换账号会取消准备。视频切回音频时，音质一致且音轨已就绪就复用媒体资源，两个播放器各自持有独立播放项。音频模式关闭画面轨。独立音轨通过带有 m4a 扩展名的本地地址挂载，代理只向允许的域名转发，保留原始签名和查询参数。若上游忽略单段 Range 且返回完整长度，代理按请求范围转成 206，超出文件末尾则返回 416。
- 「播放诊断」按音频和视频分别统计本次运行的在线起播。以播放器进入播放状态为成功，最终放弃本次起播为失败，自动换线不增加分母。缓存命中、用户中途暂停和换曲取消不计入。样本随播放器会话重置，未上传诊断数据。线上失败率需要真机网络样本验证。
- 在线媒体加载出错或连续缓冲 8 秒时，尝试备用线路。首次加载有备用地址且无需定位时，等待 4 秒就换线。所有线路失败且仍在线播放时，刷新一次地址并优先尝试另一种格式。换线沿用原队列、播放进度和计数。暂停、换曲和退出账号会取消缓冲计时。
- 切换音质时保留原播放源，等新媒体就绪后再释放。加载失败和播放途中失败都按当前媒体对象处理，先尝试备用地址，切换失败时可退回原播放源。已经暂停或离线时，在线源失败不会触发自动切歌。 播放状态只记录本次自动暂停的原因。耳机回连、网络恢复和音频中断结束各自只能恢复一次。手动暂停、睡眠定时器到期、重新播放和切歌都会清除该状态。
- 视频在进入 Video 模式时挂载。视频播放使用渐进式 MP4，DASH 源将视频轨和音频轨装入同一个 AVPlayerItem。手动切换模式时继承进度和播放状态。省流或关闭自动播放视频时，点顶部「视频」可临时切换本曲，不改动全局设置和该曲的播放偏好。换曲、切回音频或进入蜂窝网络时重新应用设置。新模式加载失败时，若原播放器仍就绪且当前网络策略允许，就切回原模式。进度条和全屏横滑在拖动期间只预览，松手才跳转。换曲或切换播放模式会取消旧手势。点击歌词、链接定位或切换音视频时，保留目标秒数，等当前媒体就绪后先定位再按原状态播放。连续定位只接受最后一次回调。[InnerTune Player.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/Player.kt)
- 缓冲范围由当前媒体的 `loadedTimeRanges` 变化驱动，暂停时仍会更新。进度条只显示从预览位置或播放头开始的连续区间，诊断页按实际播放位置计算剩余缓冲秒数。
- [MusicLibrary.swift](../ios/App/App/MusicLibrary.swift) 按视频提供曲库列表，同时保存已知分 P 的元数据。曲库、喜欢、历史和歌单优先播放上次实际听过的分 P，找不到时使用第一个已知可播放的分 P。「已下载」筛选优先使用已缓存的最近分 P。队列单独落盘，切换歌单、清除已播或移出队列都不会使曲库丢歌。音频缓存命中时可离线播放。
- AVPlayer 开始播放时记一次本机播放次数。暂停后续播和切换音视频模式沿用同一次播放。同一视频的各分 P 共用计数。
- [MusicCloud.swift](../ios/App/App/MusicCloud.swift) 在扫码后经 HTTPS 将 SESSDATA 交给 Worker 验证，取得短期会话。Worker 依据 B 站确认的 UID 访问 Neon。旧版用户需重新扫码，曾关闭同步的用户需在“播放设置 → 账号”打开开关。首个验证成功的账号合并本机原有数据。退出时将账号快照保存在本机并切到访客，换号后加载对应的本地快照。
- [MusicCloudState.swift](../ios/App/App/MusicCloudState.swift) 定义同步字段，涵盖曲库、歌单和封面、点赞、收藏标记、播放次数、历史、队列、歌词、音频分析和偏好。登录凭据、设备标识及下载的音视频不进入快照。启动、回到前台、数据变更或点“立即同步”时，客户端读取云端并对照上次同步结果合并，按版本写回。发生版本冲突时重新读取一次。请求超过 8 MiB 时停止上传并在账号页提示。旧共享计数缺少 UID，不自动分配给任何账号。
- [PlayerComponents.swift](../ios/App/App/PlayerComponents.swift) 提供迷你播放器和共享进度条。[ArtworkGestures.swift](../ios/App/App/ArtworkGestures.swift) 处理封面横滑切歌。音频模式下单击放大、双击点赞。视频模式下双指缩放，纵向滑动按起点调节亮度或音量。[InnerTune Thumbnail.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/Thumbnail.kt) · [MusicHomeView+Smoke.swift](../ios/App/App/MusicHomeView+Smoke.swift) 承载 Debug 巡检入口。
- [Artwork.swift](../ios/App/App/Artwork.swift) 按 URL 合并列表、播放器和锁屏的封面请求，后台解码，按图片内存占用缓存。[ArtworkColor.swift](../ios/App/App/ArtworkColor.swift) 从当前图片取色，播放页、歌词和相关推荐使用同一份结果。新图加载失败时使用默认背景。[Metrolist PlaybackViewModel.kt](https://github.com/MetrolistGroup/Metrolist/blob/85c3967f44d40eae74a73147fe2b7547ed8a2b7e/androidApp/src/main/kotlin/com/metrolist/android/viewmodels/PlaybackViewModel.kt#L76-L117)

[核心回归](../tests/CorePlaybackTests.swift) 覆盖队列刷新、循环边界及进度规则。[iOS 工作流](../.github/workflows/build-ios.yml) 负责编译、运行本地音频夹具、模拟器截图和证据归档。

## 播放器与队列

[MusicHomeView.swift](../ios/App/App/MusicHomeView.swift) 将播放器放在根导航之上，默认进入曲库。iPhone 底栏和 iPad 侧栏共用曲库、搜索两个入口，收起播放器后回到原标签页。根视图统一呈现歌词、队列、缓存和曲库子页，避免多个窗口争用同一个入口。竖屏时进度、播放控件、队列和歌词入口固定在底部。手机横屏空间足够时，左侧显示封面或视频以及队列和歌词入口，右侧独立滚动详情，进度与播放控件固定。宽屏平板可在右侧常驻队列。迷你播放器、主播放器和全屏视频共用播放按钮，失败时可直接重新连接。放大封面和全屏视频共用一个呈现入口。全屏视频显示期间，内嵌画面释放播放器，关闭全屏后恢复。视频不再显示字幕。播放菜单保留当前会话的操作，播放设置保留播放、网络与账号。下载偏好在曲库的缓存页调整，历史和统计由曲库独立管理。

所有队列入口共用播放器里的 [QueueView](../ios/App/App/QueueView.swift)。手机上的「播放队列 / 歌词」栏随手指从底部移到顶部，下拉或再点一次可收起。iPad 宽屏直接将同一列表摆在右侧。键盘和快捷操作也只改变同一队列的状态。

手机队列顶部固定显示当前曲目、进度及播放控制。待播和自动续播共用一份列表及行菜单，无穷符号标记自动续播候选。点选候选时使用已有的 CID 在当前曲目后插入并立即播放，保留原有待播顺序。切歌后列表滚回顶部。移除后的撤销窗口持续五秒，关闭再打开队列不会重置计时。[PlaybackQueue.swift](../ios/App/App/PlaybackQueue.swift) 管理曲目、队列行 ID 和播放顺序。随机播放下拖动只改变播放顺序，去重时优先保留当前行，其余曲目保留播放顺序中第一次出现的分 P。手动切歌、自然播完、播放失败跳过、已播标记、下一首提示和队列编辑共用这份顺序。关闭随机时恢复原顺序。本机保存曲目、当前行和随机顺序，切歌只更新当前行，重开 App 后按保存的顺序从当前曲目开头播放。曲库和队列只读取当前数据结构。长按非当前行进入多选，批量操作按队列行 ID 取出实际播放顺序中的曲目。从搜索进入多选时保留搜索词、筛选条件和结果，退出多选时保持键盘收起。[InnerTune HistoryScreen.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/HistoryScreen.kt)

队列自然播完后，播放键按当前顺序从第一首重播。点当前曲目行只控制这一首。失败跳过与自然结束分开处理，只有正常到达队尾才等待自动接续。[InnerTune Player.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/Player.kt) · [MiniPlayer.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/MiniPlayer.kt)

关闭循环时，播放队列在手动安排的曲目之后展示相关歌曲，按实际播放顺序的最后一首获取推荐。队尾自然播完或手动切到下一首时，只把即将播放的一首加入队列。新安装默认使用此模式，已保存的单曲循环和列表循环保持原样。

播放页和队列行共用睡眠定时菜单。分钟定时只在最后 30 秒逐秒淡出。选择“播完本曲停止”会优先于单曲循环停止。选择“播完队列停止”会取消正在请求的自动加歌，保留已有队列和续播偏好。循环期间队列不会自然结束，关闭循环后到达队尾才停止。[InnerTune SleepTimer.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/playback/SleepTimer.kt)

[LibraryView.swift](../ios/App/App/LibraryView.swift) 只显示收藏、点赞、历史、统计、缓存五个入口。[LibraryCollections.swift](../ios/App/App/LibraryCollections.swift) 复用当前账号的收藏夹列表，浏览时按页读取视频，选择收藏目标时沿用写入操作。收藏以视频为单位，播放时按需解析分 P。旧歌单保留，旧快照中的绑定和订阅设置不再使用。

播放器、队列、搜索和合集不再提供保存歌单的操作。点按播放器星标收藏整个视频，长按可指定 B 站收藏夹。系统搜索和快捷指令仍可访问旧歌单，账号同步保留原有数据。歌单选择器、导入界面和推荐补全仅用于调试版的旧数据回归测试。

整条视频作为一行加入播放队列。正常顺序播放时，当前分 P 自然结束后在同一行继续下一 P，直到视频结束再切歌。手动指定的分 P 列表和缓存队列沿用自己的顺序。歌单按 BVID 去重，旧版 `bvid#cid=…` 引用中的 cid 可在本机没有曲库数据时用于播放。旧歌单读取时合并显示，移除视频会移除该视频的全部旧引用，撤销可恢复原顺序。[InnerTune OnlinePlaylistScreen.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/playlist/OnlinePlaylistScreen.kt) · [InnerTune LocalPlaylistScreen.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/playlist/LocalPlaylistScreen.kt)

合集和分 P 使用同一套列表。点当前行切换播放或暂停，点其他行保留页面。批量播放、入队和缓存使用当前排序。每集保留自己的视频 ID、cid 和已知页序。分节只记录在整张列表中的位置，同一 BV 下的不同集不会互相覆盖。历史按视频保留最后播放的 cid，旧记录没有 cid 时沿用曲库中首个匹配项。[InnerTune HistoryScreen.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/HistoryScreen.kt)

当前曲目按缓冲、播放、暂停和失败显示不同状态。歌单和队列支持按曲目标题搜索和排序。[InnerTune PlayingIndicator.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/component/PlayingIndicator.kt)

## 搜索与点播

[MusicSearchView.swift](../ios/App/App/MusicSearchView.swift) 保存输入草稿和焦点。[MusicSearchSession.swift](../ios/App/App/MusicSearchSession.swift) 保存已提交的关键词、筛选条件、分页结果和已解析的分 P。编辑时保留原列表及其滚动位置，点“取消”恢复原词。点清空按钮会同时清除结果。用相同条件再次提交普通搜索会复用当前列表，失败后可重试。

编辑时先显示最多三条匹配的最近搜索。输入停顿 250 毫秒后请求联想，排除已显示的历史词。点文字提交，点箭头只填词。BV 号和短链接直接解析。[InnerTune MainActivity.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/MainActivity.kt) · [OnlineSearchScreen.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/search/OnlineSearchScreen.kt)

[SearchHistory.swift](../ios/App/App/SearchHistory.swift) 由 App 注入。主搜索和队列搜索共用最近搜索，识曲历史按记录更新。单条删除和清空操作分别按原位置和最新记录合并撤销，保留撤销期间新增的记录。[Metrolist RecognitionHistoryScreen.kt](https://github.com/MetrolistGroup/Metrolist/blob/85c3967f44d40eae74a73147fe2b7547ed8a2b7e/androidApp/src/main/kotlin/com/metrolist/android/ui/screens/RecognitionHistoryScreen.kt)

[SearchCapture.swift](../ios/App/App/SearchCapture.swift) 管理语音搜索与听歌识曲，同一时间只能启动一种。离开搜索页、打开播放器或进入后台时停止采集。语音搜索结束后恢复录音前的音频类别、模式和选项，保持播放器使用的音频会话活动。[Metrolist IosRecognitionManager.swift](https://github.com/MetrolistGroup/Metrolist/blob/85c3967f44d40eae74a73147fe2b7547ed8a2b7e/iosApp/Recognition/IosRecognitionManager.swift)

搜索只查询视频，可按综合、播放量或发布时间排序。重新进入时只恢复关键词。搜索结果、最佳匹配和粘贴链接共用分 P 列表。当前单曲在缓冲时也可点按暂停。点多 P 视频先打开分 P 列表，链接指定了有效的 P 序时从该 P 起播。下一首播放、加入队列和缓存都按 P 序处理整个列表。分 P 页内的单行操作只作用于选中的 cid。队列搜索和相关歌曲复用同一套分 P 处理。换搜索词后取消上次查询，相关歌曲请求失败时可重试。[InnerTune OnlineSearchResult.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/search/OnlineSearchResult.kt) · [YouTubePlaylistMenu.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/menu/YouTubePlaylistMenu.kt)

各页面通过 [VideoLookup](../ios/App/App/VideoActions.swift) 管理点播时的分 P 查询。离开页面时取消查询，已经发起的入队、插播和下载继续执行。识曲历史和快捷指令直接播放多 P 结果时从第一 P 开始播放整张列表。指定 cid 时只点播该曲。

播放器按指令顺序处理点播。暂停、手动定位、切歌、定时停止、音频中断和拔出耳机都会让先前的点播失效。迟到的链接解析仍可显示结果，不能自动开播。A-B 循环、单曲循环和跳过静音的自动定位沿用当前指令。[Metrolist PlayerConnection.kt](https://github.com/MetrolistGroup/Metrolist/blob/85c3967f44d40eae74a73147fe2b7547ed8a2b7e/androidApp/src/main/kotlin/com/metrolist/android/playback/PlayerConnection.kt)

歌单、队列和缓存采用 [TrackMenuActions](../ios/App/App/PlayerComponents.swift)。搜索和收藏夹使用 [VideoMenuActions](../ios/App/App/VideoActions.swift)。两者共用点赞、收藏和下载操作。分享菜单和单曲改名已移除。[SongMenu.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/menu/SongMenu.kt) · [YouTubeSongMenu.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/menu/YouTubeSongMenu.kt)

展开播放器时按当前视频加载资料，收起再展开会复用已有分 P 清单。视频详情缺失时分开取统计与分 P，统计失败时仍可打开分 P 歌单。[InnerTune PlayerConnection.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/playback/PlayerConnection.kt)

歌单内搜索只筛选显示的行，点歌后从该曲开始按当前排序播放整张歌单。播放全部关闭随机，随机按钮重新生成播放顺序。[InnerTune MusicService.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/playback/MusicService.kt#L432)

[UndoWindow.swift](../ios/App/App/UndoWindow.swift) 统一管理五秒撤销时限和操作条。快照属于对应的业务对象，关闭再打开页面不会延长时限。歌单列表的删除歌单、删除分组和封面变更共用一个位置，只有最近一次操作可撤销。歌单详情、队列和历史各自独立。[Metrolist QueueSideSheet.kt](https://github.com/MetrolistGroup/Metrolist/blob/85c3967f44d40eae74a73147fe2b7547ed8a2b7e/desktopApp/src/jvmMain/kotlin/com/metrolist/desktop/ui/components/QueueSideSheet.kt#L91-L105)

## 下载、点赞与历史

[AudioCache.swift](../ios/App/App/AudioCache.swift) 按视频和分 P 管理离线文件，容量清理、列表与播放提示共用一次目录扫描的结果。清空时取消下载和分析，等待中的批量下载在下一首开始前退出。响度和静音检测共用一次后台解码。播放计时器复用当前分 P 的静音区间，测量完成、删除缓存或切换开关后再读取。歌单管理提供本地文件导入导出及账号云同步入口。字幕、评论和收藏共用“播放设置 → 账号”中的扫码登录。[InnerTune StorageSettings.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/settings/StorageSettings.kt) · [BackupAndRestore.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/settings/BackupAndRestore.kt)

手动下载与智能下载均按分 P 去重。点赞触发的智能下载遵循网络偏好，手动下载独立处理。清理孤儿缓存时先解析歌单中的 `bvid#cid=…` 引用。只要曲库、歌单、点赞、历史或队列仍引用该视频，就保留它的所有分 P。清理按实际成功删除的缓存组计数，最后刷新一次目录。

[LikeSync.swift](../ios/App/App/LikeSync.swift) 负责向 B 站同步点赞。本地点按立即生效，单次和批量操作共用串行队列。翻页过程中发生的本地操作优先，远端列表截断或为空时保留本机记录。取消点赞请求失败时，本次应用会话会忽略该视频的旧远端记录。

[ListeningReport.swift](../ios/App/App/ListeningReport.swift) 用同一份本机数据生成统计和 CSV。每个视频只保留最近一次播放时间，日期分布无法还原全部播放事件。分钟数按已知时长和视频播放次数估算，同一视频有多个分 P 时优先用最近播放的分 P。删除历史不会删除累计次数。

本机播放历史按日期分组，并按曲名、艺人或视频 ID 搜索。播放全部和随机播放只取筛选后可播放的曲目，使用历史行对应的分 P。没有可播放结果时两个操作均禁用。点正在播放的歌曲可暂停或继续，更多菜单和侧滑提供移除操作。[InnerTune HistoryScreen.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/HistoryScreen.kt)

## 切换体验及平台接口

[YouTube Music 的音视频切换说明](https://support.google.com/youtubemusic/answer/6313574) 描述了用户操作。预加载参考 [Media3 预加载管理](https://developer.android.com/media/media3/exoplayer/preloading-media/preloadmanager)。iOS 采用 [AVPlayer.preroll](https://developer.apple.com/documentation/avfoundation/avplayer/preroll(atrate:completionhandler:)) 在播放器就绪并暂停时准备播放。

## 开源源码参考

- [PiliPlus 的 CDN 选择](https://github.com/bggRGjQaUbCoE/PiliPlus/blob/main/lib/utils/video_utils.dart) 区分普通镜像与 MCDN。本项目只对响应中给出的地址排序，保留备用地址。[AndroidX Media3 的 HTTP 数据源](https://github.com/androidx/media/blob/release/libraries/datasource/src/main/java/androidx/media3/datasource/DefaultHttpDataSource.java) 处理服务器忽略 Range 的情况，本地代理据此在返回整份数据时跳过偏移并限制输出长度。

- 全屏视频在窗口就绪后向当前 [UIWindowScene](https://developer.apple.com/documentation/uikit/uiwindowscene/requestgeometryupdate(_:errorhandler:)) 请求横屏。退出时恢复原方向，回到音频时恢复竖屏。系统限制旋转时继续用当前窗口尺寸播放。
- 横屏的画面和控制区布局参考 [InnerTune Player.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/Player.kt)。下载状态按媒体身份匹配，参考 [DownloadUtil.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/playback/DownloadUtil.kt)。
- 统计数据的组织参考 [StatsViewModel.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/viewmodels/StatsViewModel.kt)。InnerTune 的 [DatabaseDao.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/db/DatabaseDao.kt) 按播放事件汇总时长，本项目沿用设备上的视频计数与最近播放记录。

- InnerTune 将 `BottomSheetPlayer` 放在主导航之外，使用独立的展开和收起状态。队列入口属于播放器，队列内换曲保留队列界面。[MainActivity.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/MainActivity.kt) · [Queue.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/Queue.kt)
- InnerTune 通过 Media3 的播放顺序提供队列位置，随机模式下拖动只改变随机顺序。[PlayerConnection.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/playback/PlayerConnection.kt) · [Queue.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/Queue.kt)
- 队列中同一曲目可以出现多次，每次入队都有独立身份。点播和菜单操作按该身份定位，自动补歌或重排后保留仍可操作的多选项。参照 InnerTune 以 Media3 窗口身份维护队列行和选择的做法。[Queue.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/Queue.kt)
- 手动切歌按当前队列顺序前后移动，单曲循环和列表循环下均可手动从队尾切到队首。播放超过三秒后点上一首会从当前曲首重播。关闭循环且未设置播完停止时，播放页和锁屏的下一首都可接续相关歌曲。[PlayerConnection.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/playback/PlayerConnection.kt)
- 队列参考 InnerTune 的快照结构。本项目仅恢复当前行，忽略旧快照中的曲内秒数。[PersistQueue.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/models/PersistQueue.kt)
- InnerTune 将小窗播放控制与长期设置分别放在播放器和设置页中。[MiniPlayer.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/MiniPlayer.kt) · [PlayerMenu.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/menu/PlayerMenu.kt) · [PlayerSettings.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/settings/PlayerSettings.kt)
- InnerTune 的搜索行分别处理点播和更多操作。搜索联想跟随最新输入。[OnlineSearchResult.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/search/OnlineSearchResult.kt) · [OnlineSearchSuggestionViewModel.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/viewmodels/OnlineSearchSuggestionViewModel.kt) 首屏和后续分页都按媒体 ID 去重，最佳匹配从首屏中单独展示。[OnlineSearchViewModel.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/viewmodels/OnlineSearchViewModel.kt)
- InnerTune 的曲库和本地歌单按稳定曲目身份维护选中项，并在多选时集中展示批量操作。[LibrarySongsScreen.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/library/LibrarySongsScreen.kt) · [LocalPlaylistScreen.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/playlist/LocalPlaylistScreen.kt)
- Swiftfin 使用媒体项身份和 seek ID 丢弃过期回调，并在切换媒体项时取消 seek。[AVMediaPlayer.swift](https://github.com/jellyfin/Swiftfin/blob/3cd741ce8c27d625f83554fcd7dcd59c27f8cb44/Shared/Objects/MediaPlayerManager/Players/AVMediaPlayer.swift)
- InnerTune 读取网络计费状态来选择音质，并集中处理播放源错误。[MusicService.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/playback/MusicService.kt)
- 缓存音频打不开时移除对应文件，尝试从在线源继续同一曲目。下载先进入临时文件，接收成功后才放入离线缓存。[InnerTune MusicService.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/playback/MusicService.kt)
- Retro Music Player 分别处理自然结束和显式切歌，单曲循环仅在自然结束时复播。[MusicService.kt](https://github.com/RetroMusicPlayer/RetroMusicPlayer/blob/41af88df479c9571592327d0ccc53901f6a67b6e/app/src/main/java/code/name/monkey/retromusic/service/MusicService.kt)
- BBDown 分别读取 B 站 DASH 音频和视频轨，并在输出时合并两者。[BBDownMuxer.cs](https://github.com/nilaoda/BBDown/blob/259a5558cee0a349a7ebb60bd31e40c88e5bc1ed/BBDown/BBDownMuxer.cs)

- [SubtitleSession.swift](../ios/App/App/SubtitleSession.swift) 负责字幕清单、主字幕和译文。切换分 P 会清空旧会话，切换语言可复用清单。缓存保存语言列表、主轨和已有译文。切换语言后按新选择加载，只有需要补译文时才重新请求已过期的字幕地址。B 站没有可用歌词时再查网易云。仅在打开歌词且没有内置歌词时按需加载，视频播放不触发字幕请求。歌词高亮、换行和点击跳转使用原始时间。歌词页只在显示和复制时去掉行首尾的装饰音符，保留原始字幕和时间轴。歌词打开时定位到当前句。前台阅读歌词时保持屏幕常亮，暂停也可继续阅读。关闭歌词页后仅在前台播放视频时保持常亮。手动滚动会暂停跟随，停下四秒后自动回到当前句，也可直接点歌词跳转。字幕作为歌词来源时，只在需要时请求，并区分加载、空结果和请求失败。[InnerTune Lyrics.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/component/Lyrics.kt) · [ViMusic Lyrics.kt](https://github.com/vfsfitvnm/ViMusic/blob/6e83b8b83da13b0c275702a0d6d5bff78e24c07/app/src/main/kotlin/it/vfsfitvnm/vimusic/ui/screens/player/Lyrics.kt)
