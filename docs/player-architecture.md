# 播放器实现说明

- App 入口在 [YouTubeMusicApp.swift](../ios/App/App/YouTubeMusicApp.swift)，负责注入播放器、启动曲库加载、接收快捷动作和系统搜索。
- [MusicPlayerModel.swift](../ios/App/App/MusicPlayerModel.swift) 管理队列、AVQueuePlayer 音频播放、AVPlayer 视频播放、缓存和系统媒体控制。[PlaybackState.swift](../ios/App/App/PlaybackState.swift) 提供进度、歌词索引及队列决策等纯逻辑。
- [MusicCatalog.swift](../ios/App/App/MusicCatalog.swift) 访问 MyFood 曲库和云备份，并协调媒体解析。[BiliDirect.swift](../ios/App/App/BiliDirect.swift) 处理 B 站直连接口。相关推荐和电台共用响应解码，有效的 cid 直接用于播放，缺 cid 的电台行才查询视频详情。
- 主播放器、搜索、曲库、队列、下载、歌词、评论和视频界面分别有对应源码文件。视图从播放器读取所需状态，进度、播放状态、歌词索引分别触发更新。
- 歌曲和视频切换时沿用当前播放位置、状态和倍速。队列与续播位置保存在设备上。音频可从本地缓存播放，缓存未命中时走媒体流。

核心回归见 [CorePlaybackTests.swift](../tests/CorePlaybackTests.swift)。[iOS 工作流](../.github/workflows/build-ios.yml) 负责编译、模拟器巡检和证据归档。主页的巡检入口仅在 Debug 构建中启用。

歌词高亮与自动居中的实现参考：

- ViMusic 参考链接 https://github.com/vfsfitvnm/ViMusic/blob/6e83b8b83da13b0c275702a0d6d5bff78e24c07/app/src/main/kotlin/it/vfsfitvnm/vimusic/utils/SynchronizedLyrics.kt
- YTMD 参考链接 https://github.com/ytmdesktop/ytmdesktop/blob/76c2f49e5a0f6785ee6e5ad42d3a8b9a5c8d0b7d/src/renderer/ytmview/scripts/setup/extras.ts
