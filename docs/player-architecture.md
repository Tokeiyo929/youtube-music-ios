# 播放器实现说明

这个原型参考了 ViMusic 的时间戳歌词状态机，以及 YTMD 的 active 歌词自动居中和手动滚动暂停逻辑。

- ViMusic 参考链接 https://github.com/vfsfitvnm/ViMusic/blob/6e83b8b83da13b0c275702a0d6d5bff78e24c07/app/src/main/kotlin/it/vfsfitvnm/vimusic/utils/SynchronizedLyrics.kt
- YTMD 参考链接 https://github.com/ytmdesktop/ytmdesktop/blob/76c2f49e5a0f6785ee6e5ad42d3a8b9a5c8d0b7d/src/renderer/ytmview/scripts/setup/extras.ts

本项目只借鉴交互和状态设计，媒体播放使用 Apple AVFoundation 与 AVKit。MusicPlayerModel 统一管理音频播放器、视频播放器、播放进度、模式切换和歌词索引。LyricLine 把 mm:ss 转成秒数，LyricsView 使用 ScrollViewReader 把当前歌词滚动到中心。

模式切换会保存当前进度，把另一个播放器 seek 到相同位置，再按原来的播放状态继续。真实目录服务接入时可以继续沿用带绝对时间戳的 LyricLine 数据结构。
