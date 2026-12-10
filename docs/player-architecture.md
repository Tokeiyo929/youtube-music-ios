# 播放器实现说明

- App 入口在 [YouTubeMusicApp.swift](../ios/App/App/YouTubeMusicApp.swift)，负责注入播放器、启动曲库加载、接收快捷动作和系统搜索。
- [MusicPlayerModel.swift](../ios/App/App/MusicPlayerModel.swift) 负责播放队列、音频和视频切换、缓存和系统媒体控制。当前 AVPlayerItem 的结束通知交给同一个队列入口处理，排队顺序、循环、屏蔽歌手和播完本曲都在这里裁决。[PlaybackState.swift](../ios/App/App/PlaybackState.swift) 提供纯 Swift 的进度、歌词索引及队列规则。
- [MusicCatalog.swift](../ios/App/App/MusicCatalog.swift) 访问 MyFood 曲库和云备份，并协调媒体解析。[BiliDirect.swift](../ios/App/App/BiliDirect.swift) 处理 B 站直连接口。相关推荐和电台共用响应解码，有效的 cid 直接用于播放，缺 cid 的电台行才查询视频详情。
- 主播放器、搜索、曲库、队列、下载、歌词、评论和视频界面分别有对应源码文件。视图从播放器读取所需状态，进度、播放状态、歌词索引分别触发更新。
- 视频在进入 Video 模式时挂载。视频播放使用渐进式 MP4，DASH 源将视频轨和音频轨装入同一个 AVPlayerItem。切换模式继承进度、播放状态和倍速。快速拖动时只提交松手的位置，回调以当前播放器、媒体项和请求 ID 为准。
- 队列与续播位置保存在设备上。启动时恢复已保存的队列，远端目录更新同一 B 站分 P 的元数据，手动刷新时将新增条目追加至队尾。音频缓存命中时可离线播放。
- [PlayerComponents.swift](../ios/App/App/PlayerComponents.swift) 提供迷你播放器和共享进度条。[MusicHomeView+Smoke.swift](../ios/App/App/MusicHomeView+Smoke.swift) 承载 Debug 巡检入口。

[核心回归](../tests/CorePlaybackTests.swift) 覆盖队列刷新、循环边界及进度规则。[iOS 工作流](../.github/workflows/build-ios.yml) 负责编译、运行本地音频夹具、模拟器截图和证据归档。

播放器展开在根导航之上，首页、搜索和曲库保留各自的页面状态。点击或上推迷你播放器可展开，向下拖动播放器顶栏可收起。进度、传输按钮和队列入口固定在播放页底部。

本次参照的开源实现

- InnerTune 将 `BottomSheetPlayer` 放在主导航之外，使用独立的展开和收起状态。队列入口属于播放器，队列内换曲保留队列界面。[MainActivity.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/MainActivity.kt) · [Queue.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/player/Queue.kt)
- InnerTune 的搜索行分别处理点播和更多操作。搜索联想跟随最新输入。[OnlineSearchResult.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/ui/screens/search/OnlineSearchResult.kt) · [OnlineSearchSuggestionViewModel.kt](https://github.com/z-huang/InnerTune/blob/bfba5ecb16795cfc93ecce73d94ca583bcec917c/app/src/main/java/com/zionhuang/music/viewmodels/OnlineSearchSuggestionViewModel.kt)
- Swiftfin 使用媒体项身份和 seek ID 丢弃过期回调，并在切换媒体项时取消 seek。[AVMediaPlayer.swift](https://github.com/jellyfin/Swiftfin/blob/3cd741ce8c27d625f83554fcd7dcd59c27f8cb44/Shared/Objects/MediaPlayerManager/Players/AVMediaPlayer.swift)
- Retro Music Player 分别处理自然结束和显式切歌，单曲循环仅在自然结束时复播。[MusicService.kt](https://github.com/RetroMusicPlayer/RetroMusicPlayer/blob/41af88df479c9571592327d0ccc53901f6a67b6e/app/src/main/java/code/name/monkey/retromusic/service/MusicService.kt)
- BBDown 分别读取 B 站 DASH 音频和视频轨，并在输出时合并两者。[BBDownMuxer.cs](https://github.com/nilaoda/BBDown/blob/259a5558cee0a349a7ebb60bd31e40c88e5bc1ed/BBDown/BBDownMuxer.cs)

歌词高亮与自动居中的实现参考：

- ViMusic 参考链接 https://github.com/vfsfitvnm/ViMusic/blob/6e83b8b83da13b0c275702a0d6d5bff78e24c07/app/src/main/kotlin/it/vfsfitvnm/vimusic/utils/SynchronizedLyrics.kt
- YTMD 参考链接 https://github.com/ytmdesktop/ytmdesktop/blob/76c2f49e5a0f6785ee6e5ad42d3a8b9a5c8d0b7d/src/renderer/ytmview/scripts/setup/extras.ts
