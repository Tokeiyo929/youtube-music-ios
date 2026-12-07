# 播放器实现说明

这个原型参考了 ViMusic 的时间戳歌词状态机，以及 YTMD 的 active 歌词自动居中和手动滚动暂停逻辑。

- ViMusic 参考链接 https://github.com/vfsfitvnm/ViMusic/blob/6e83b8b83da13b0c275702a0d6d5bff78e24c07/app/src/main/kotlin/it/vfsfitvnm/vimusic/utils/SynchronizedLyrics.kt
- YTMD 参考链接 https://github.com/ytmdesktop/ytmdesktop/blob/76c2f49e5a0f6785ee6e5ad42d3a8b9a5c8d0b7d/src/renderer/ytmview/scripts/setup/extras.ts

本项目只借鉴交互和状态设计，媒体播放使用 Apple AVFoundation 与 AVKit。MusicPlayerModel 统一管理音频播放器、视频播放器、播放进度、模式切换和歌词索引。LyricLine 把 mm:ss 转成秒数，LyricsView 使用 ScrollViewReader 把当前歌词滚动到中心。

切换 Song／Video 时，先暂停当前播放器，再将目标播放器移到同一进度，并延续播放状态和倍速。队列保存当前曲目及位置，音频可以从本地缓存打开。流地址按 Bilibili 的 bvid 和 cid 解析，只有当前请求的结果可以替换播放器。播放结束由 AVFoundation 通知，目录时长用于进度显示与歌词同步。

# 无缝切曲迁移设计（AVQueuePlayer，2026-12-08 盘点基线 3fc0422）

YTM 对标特性盘尽后仅存的引擎级缺口：自动连播切曲存在硬间隙（卸载→重挂→重新 resolve 的串行链）。以下是只读盘点结论与分阶段迁移设计，实施前不动播放核心。

## 盘点：现有播放链耦合点全集

### 播放器实例与挂载咽喉
- `audioPlayer`/`videoPlayer` 双 `AVPlayer` 实例（YouTubeMusicApp.swift:386-387），`activePlayer` 计算属性择一。
- 全部 item 替换收敛到 `replaceItem(_:on:label:)`（975-1032）——好消息，迁移只需动一处咽喉。内部依次做：watchers 清理 → `replaceCurrentItem` → 按已播秒数 seek 恢复（980）→ rate 恢复（981）→ per-item status KVO（985：failed 换 backup CDN，耗尽则 `failureAdvance` 连跳）→ loadedTimeRanges 首缓冲 note（1019）。
- 调用方 5 处：1110/1111（prepareTrack 卸载 nil）、1127（StreamCache 直挂）、1182（audio 挂载）、1193（video 挂载）、997（backup CDN 递归）。

### 切曲链（硬间隙的根源）
- `prepareTrack`（1115-1145）：pause 双 player → `replaceItem(nil)` 卸载双 player → resetTimeline。每次切曲必然经历 pause→卸载→resolve→重挂四段串行。
- `handleTrackEnd`（2626-2680）：pause 全家 → stop-after/repeat-one/radio/blockedAdvance 决策 → `play(at: next)` 重走全链。
- ended 订阅（438-450）：guard `isPlaying && item === activePlayer.currentItem`。

### currentItem 消费点 18 处（YouTubeMusicApp.swift），四类
1. **rate 写入守卫 7 处**：243、254、981、1267、2800、3388、3424（含 NowPlaying/LiveActivity 的 rate 判定）——读 `currentItem != nil` 决定是否恢复倍速。
2. **resolve/mount 判定 7 处**：1138、1141、1176、1177、1195、1246、2798——`currentItem == nil || status == .failed` 判定是否需要重挂/标记 resolve 失败。
3. **ended/status KVO 守卫 2 处**：442、985——通知/KVO 回调里比对 item 身份防串扰。
4. **buffered/asset 读 3 处**：336、349、356——loadedTimeRanges 与 asset URL。
- 另有：timeControlStatus 双 player 订阅（426-434）、0.5s `syncFromPlayer` 读 currentTime（3309）、seek 双 player 同步（2811-2812）、crossfade ramp 写双 player volume（3333-3360，曲线 core 钉测）、`warmNextTrack` 预热下一曲音频（1216-1219，无缝的地基已在）。

## 分阶段迁移

### 阶段 1 — 类型等价替换（零行为变化）
`audioPlayer: AVPlayer` → `AVQueuePlayer`。AVQueuePlayer 继承 AVPlayer 全部 API，`replaceCurrentItem` 在 queue 上同样可用（替换后队列清空为单 item），18 处 currentItem 消费点语义不变。验收 = CI 全绿 + 行为无差异。这一步只铺类型底座，后续 append 才可能。

### 阶段 2 — 无缝接续
核心转变：`ended → pause → play(at:) → 卸载重挂` 改为 `ended → queue 自动 advance → UI 侧同步切曲`。

1. **逐曲 append 模式**：挂载曲 N 成功后，借 warmNextTrack 的预热结果 append 曲 N+1 的 item 入队；曲 N ended 时 AVQueuePlayer 自动接续，DidPlayToEndTime 通知只做 UI 侧切曲；advance 后再 append 曲 N+2。队列中永远最多两个 item，杜绝长队列的 resolve 失效问题。
2. **prepareTrack 拆分 — 实施落点 adoptAutoAdvance（2026-12-08）**：不做物理拆分，直接新增 `adoptAutoAdvance(at:)`（UI 侧切曲：track/resetTimeline/danmaku+subtitle 归属清理/queueIndex/recordPlay/note/applyStoredResumeIfNeeded/startPlayback 补 play+syncTimer/loadArtwork/updateNowPlaying/Spotlight.donate，尾部 Task { warmNextTrack() } 接续 append 链）；手动跳曲仍走完整 play(at:)。crossfade 交接初版不做（restore 确定性硬切，ramp 生命周期归阶段3统一）。**resume 归属（2026-12-08 读 play(at:)/applyStoredResumeIfNeeded 定案）**：outgoing 曲播完即 LocalResumePosition.remove（handleTrackEnd 语义"finished track restarts from top"），无需 saveResumePosition；incoming 曲的 `applyStoredResumeIfNeeded`（progress≤0.001 且有本地记录时 seek 回 resume 点）adopt 也调——advance 从 0:00 起播几秒后一次小 seek 跳动，语义与设计一致。
3. **ended 守卫改造（442）— 双兼容定案（2026-12-08 切片2 实施）**：通知与 advance 的先后顺序无文档保证，且 CI 车道测不到时序（note 只在真机自然曲终产生），守卫必须双兼容一次到位，append 与守卫改造同提交（单改守卫会留 UI 停滞死窗）。proxy URL 不可反查（`/stream?target=<encoded CDN URL>`，B 站 CDN 的 upgcxcode 路径不含 bvid/cid，2026-12-08 核实 StreamProxy.swift:67），映射走 model 侧登记表（切片1 已落）。ended 回调分流：**通知先到**（item === currentItem）且队列有 append item 且未 arm stop-after → 摘除播完 item 让 next 顶上 + `adoptAutoAdvance`（不依赖自发 advance，时序确定）；**advance 先行**（item !== currentItem）→ currentItem 查登记表 + queue.firstIndex 定位 → 直接 adopt；登记失败（unmapped/迟到的手动跳曲通知）→ 钉测 note 原样观测；无 append item → 原路 handleTrackEnd 零变。
4. **死流守卫矩阵 — 已实施（2026-12-08）**：append 只在预热命中缓存后发生（downloadAudio 成功 = 本地可播文件，天然排除死流主源）；append item 的 failed 监听独立订阅（`appendWatchers: [ObjectIdentifier: AnyCancellable]`，守卫放宽为"在队列中"），failed 即 removeItem 退化为曲终原路重挂，不触发 failureAdvance（那条链只归在播曲 KVO 管）。**边界清理双闭环**：视频挂载接管切曲路径（refreshBilibiliStreams videoURL 挂载点）与 stop-after arm（setStopAfterTrack(on: true)）都摘除 queue 里 currentItem 之外的 item——视频流不走队列会失同步，armed 后曲终必须停在 stop 逻辑。appendWatchers 条目在四出摘除点顺带清理，键值复用最多误清一条可重建的订阅。
5. **failureAdvance 双驱动消解**：queue 自动 advance 与 failureAdvance 连跳不得同时推进 queueIndex。规则：自动路径下 queueIndex 只由 ended 通知推进；failureAdvance 仅在挂载失败路径触发，触发后必须重对齐 queue 队头。
6. **crossfade 保留现状**：串行 queue 无重叠，单 player 音量 ramp（3333）与状态交接（1375-1379）原样成立。
7. **repeat-one 兼容**：queue 空 → ended → handleTrackEnd 现有 seek(0)+startPlayback 路径不变。
8. **videoPlayer 不动**：视频切曲本有 gap，双 queue 同步 seek 复杂度不值；仅 audioPlayer queue 化。

### 阶段 3（可选，超出本迭代）— 真重叠 crossfade
双 player 交替 + volume 混音实现曲间重叠淡入淡出。ramp 写入方已集中（applyCrossfadeRamp/restoreCrossfadeLoudness），留此接口余地。

## 风险与验证车道
- **ended/advance 时序竞态**：CI 车道测不到（note 只在真机自然曲终产生），切片2 以双兼容分流消除对时序的依赖；真机 note（"ended race, adopting" / "item ended, adopting queued next" / "adopt switch"）是接续路径的观测证据。
- **死流预 append**：守卫矩阵见上；failed item 永不入队。
- **smoke 车道不受影响**：免挂流契约（harnessShowSampleHead）不 mount 流；trackEnd 劫持指纹（failureAdvance 连跳零 trackEnd print）判定语义保留。
- **音频无缝无截图车道**：接续正确性用 note 链证明（自动切曲的 diagnostics 里无 "status=" 重挂行 = 无缝成立的证据）；buffered/时长算术已有 core 钉测兜底。
