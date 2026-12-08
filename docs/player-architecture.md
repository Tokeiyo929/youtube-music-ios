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

# 响度归一化设计（feat 59, 2026-12-08 盘点基线 094a4e8）

B 站曲库各曲响度不一致（不同 UP 主不同编码链），切曲音量跳变。目标：ReplayGain 式逐曲增益——测每曲 integrated LUFS，播放时按 `gain = target(−14) − measured` 钳制后线性乘入音量咽喉。未测/关闭/解码失败一律恒等 amp=1，零风险降级。

## 盘点：音量写入与数据源
- **volume 咽喉已天然集中**：全部裸写 6 组同形 `volume × factor`（didSet 303-304 =1；play(at:) 1460-1461 =0 供 fade-in armed；sleepTick 3355-3356 =睡眠曲线；applyCrossfadeRamp 3463-3472 双分支 =step；restoreCrossfadeLoudness 3483-3484 =1），restoreCrossfadeLoudness 另有 9 个调用点（1056/1321/1463/2713/2795/2932/3143/3402/3461）。咽喉函数 syncPlayerVolume(factor) 收敛后全部物理写入点归一。
- **测量数据源唯一**：StreamCache 缓存文件 `Caches/streams/{bvid}-{cid}.audio`（完整 200 响应原子落盘，StreamCache.swift:80-87）；AVPlayer 能直挂 ⇒ AVAsset 能解析 ⇒ AVAssetReader AudioTrackOutput 可解 PCM。代理流播中无文件可测，不入分析。
- **下载触发点唯一**：StreamCache.download 成功返回（首播预热与 Smart Downloads worklist 全部缓存路径都过它），hook 一处覆盖全量。
- **持久化模式可复制**：LocalVolumeStore/LocalPrecacheStore（CatalogModels.swift:829/845）的 UserDefaults 隔离套件模式。

## 算法（ITU-R BS.1770-4）
1. K 加权：双 biquad（shelf + RLB 高通），系数按标准公式随采样率计算（B 站音频 44.1k/48k）。
2. 分块：400ms 块、100ms 步进（75% 重叠），逐块加权功率 → 块响度。
3. 门控：绝对门 −70 LUFS 淘汰静音块；相对门 = 未门控均值 −10 LU 二次筛。
4. integrated = −0.691 + 10·log10(门控块加权功率和)；双声道权重 1.0。
5. gain_dB = −14 − measured，钳 [−12, +12]；amp = 10^(gain/20)。

## 落点
- **core（零新文件避 pbxproj 手术）**：LoudnessMath 纯函数落 PlaybackState.swift（纯数学家同族），LocalLoudnessStore 落 CatalogModels.swift（store 之家，keyed `bvid-cid` → gain_dB）。合成信号钉测：满幅与 1/10 幅正弦差 ≈20 LU；静音段被门控；gain 公式与钳制边界。
- **iOS（切片 B，1631543 已落）**：LoudnessMeter（**AVAudioFile** 原生 float 解码壳——AVPlayer 能直挂的 m4a/aac AVAudioFile 必能读，比 AVAssetReader 少一整层 track 枚举 → LoudnessMath，失败静默不落库）；download ok 单漏斗 queueLoudnessAnalysis（已测跳过，Task.detached utility，MainActor note + 在播即应用）；`syncPlayerVolume(factor)` 咽喉收编 9 出裸写（grep `.volume = ` 仅剩咽喉内 2 行）；prepareTrack/adoptAutoAdvance 换曲重算 loudnessAmp（adopt 中先行于 restoreCrossfadeLoudness——恢复写入首拍即带新曲增益）；设置 Toggle 默认关 opt-in；LocalLoudnessPrefStore 进 CatalogModels。
- **双 player 同乘**：音频/视频态播同一曲源，共用 audio 侧增益是可接受近似。

## 切分
- **切片 A**：LoudnessMath + LocalLoudnessStore + 合成钉测。零接线零新文件，CI 绿即验收。
- **切片 B**：解码壳 + download hook + 咽喉改道 + 换曲重同步 + Toggle + note。真机 note 验收（CI 车道无法合成音频文件）。
- **切片 C（余量裁）**：缓存删除联动清理条目、管理页显示每曲增益、target LUFS 档位。

## 切片 C 定案（盘点基线 1631543）
- **条目清理 API**：LocalLoudnessStore 增 `remove(bvid:cid:defaults:)` 与 `removeAll(defaults:)`（同 keyed 模式，isolated-suite 可测）。LUFS 属音频流测量——只删 `.audio` 文件才清条目，视频文件删除不动。
- **联动点两处（删除入口全量盘点）**：① CacheView.removeTrack 循环内 `StreamCache.remove(entry.name)` 处，parsed.kind == "audio" 时按 (bvid, cid) 清条目；② clearStreamCache() 在 StreamCache.clearAll() 后 removeAll。无第三入口（cacheTrack 只增不减，download 只增）。
- **管理页增益显示**：CacheView 行 summary 下加 LUFS 徽标（仅测得才显示，如 `−18.5 LU → +4.5 dB`）；@State 一次 load `LocalLoudnessStore.lufs()` 全量字典，onAppear 刷新；无测量行保持现状（不显示"未测"避免噪音）。
- **target 档位**：LocalLoudnessTargetStore（storageKey `loudness_target_lufs`，档位 [−23, −16, −14, −12]，默认 −14）。`LoudnessMath.normalizationGain(measured:target:)` 本就参数化——LocalLoudnessStore.linearAmp 增 `target: Double` 参数**带默认值**从档位 store 读，既有钉测签名零破坏；settings 响度均衡 Section 加 Picker（四档）。切换档位即时重算当前曲 amp（同 setLoudnessNormalization 路径）。
- **core 钉测增量**：remove/removeAll roundtrip；target=−23 时 gain=−23−(−18.5)=−4.5 → amp=10^(−4.5/20)≈0.5957 的方向反转钉测（负增益第一测例，现有钉测全是正增益单向）。

# 曲库多选设计（feat 60, 2026-12-08 盘点基线 ea74429）

曲库 sheet（LibraryView）单行 tap 只能点播一首，批量清理/加队列需逐首操作。目标：行级多选 + 批量"加队列/移出"，镜像 31-playlist-select 已验证的行级契约——纯函数定不变量、model 执行、UI 只做勾选翻转与 pills。

## 行级契约：PlaybackState.queueRemovalPlan（纯函数）
- **签名**：`(total: Int, playing: Int, removing: Set<Int>) -> [Int]?`。返回 nil = 整批拒绝；返回 [Int] = 计划移出的 queueIndex 列表（剔除在播行后升序）。
- **不变量**：在播行恒活——removing 含 playing 的批次整体拒 nil（不静默剔除，防用户误删在播不可恢复）；空批 nil；越界/负索引批次 nil；removing.count ≥ total（全移等于清空，含在播必含）也拒 nil。
- **拒绝理由不区分**：UI 只 toast 已移出 N 首，拒绝时按钮无效果（同 31 契约：纯函数只回答计划，UI 不解释）。

## model 执行：removeQueueIndices(indices:)
- 在播行剔除保护走 queueRemovalPlan（plan nil 直接 return）；执行后 queueIndex 投影 `firstIndex` 重定位到被移出区间之后的第一首（游标防越界，多行移出后仍在播原曲或顺延），批量 toast `已移出 N 首`（batchRemovalToast 纯函数生成措辞）。
- 不走 recordPlay 计数；只动 queue 数组——播放器 item 不重挂（在播曲不在移出批内，挂载态天然不受影响）。

## UI：LibraryView 多选态（镜像 31-playlist-select 全套）
- `@State isSelecting/selection` 本地视图态（不入 model——sheet 关闭即退出多选，无持久语义）；批量模式行 tap 翻转勾选替代点播；进入入口 = 工具栏多选按钮，drill 旗（harnessLibrarySelectDrill）onAppear 直入多选并勾前两行（smoke 免触控）。
- 三 pills：全选 / 加队列（selection 逐行入队）/ 移出（removeQueueIndices）。**foregroundStyle 全绝对 Color.\***（hierarchical .primary/.secondary 在 Button/tint 环境解析 accent 蓝——[[hierarch-foreground-resolves-relative-to-tint]]），chip/toast 中文禁 minimumScaleFactor+lineLimit(1) 组合（[[swiftui-cjk-minimumscalefactor-drops-glyph]]）。

## core 钉测（queueRemovalPlanChecks）
头尾散批正常计划（{0,1}+{3} 合并升序）；8 例拒绝：空批 / 越界单行 / 负索引 / 含在播全拒（{playing} 单独 + 混合批 + 全移=total）/ total ≤ 1 任何批 / playing 越界（防御性 nil）/ 重复索引幂等（Set 吸收）。toast 措辞钉测 batchRemovalToast(1)="已移出 1 首"、(3)="已移出 3 首"。

## smoke 60-library-multiselect（第十九尾窗，接替 57 成链尾单点兜底）
快照预态（种子恢复双向走 model 方法，镜像快照种子前捕获）→ 种 5 行免挂流队列 playing=2 → 曲库 sheet → marker 冻结勾圈 + 批量 pills 截图（60-library-multiselect.png）→ ack 后 removeQueueIndices({0,1}) 验游标 2→0 → 还原预态 → finishSmoke（从 57-captions 移交，TestHarness 三签名契约：startIfRequested + runSmokeChain + 调用点，net-zero 无网络腿，done.txt 落自己 probe 完成路径）。

## 车道边界
- CI core 车道：queueRemovalPlan/batchRemovalToast 全不变量（纯函数可合成）。
- smoke 车道：勾选圈、pills 形态、游标投影；快照还原防污染——移出批还原必须走 model 方法重种原队列，不靠数组手拼（同 [[smoke-diagnostics-overlay-bottom-of-01]] fallback 不得污染集合状态）。
- 不可测车道：真机手势进入多选（长按）无自动化，drill 旗即为其代理验证。

# 多选批量下载设计（feat 61, 2026-12-08 盘点基线 e480382）

feat 60 的曲库多选态只有"加队列/移出"两 pills，缓存管理页只能删不能批下；Smart Downloads 只做 liked-first 自动预热（无用户主动批量入口）。目标：多选 pills 加第三枚"下载"，选集行批量走 downloadAudio 单漏斗。缺口 7 候选排重后选定（EQ 要动播放咽喉、本地化全量翻不动、收藏夹分组与歌单重叠、剪贴板检测隐私面、历史导出低价值、播放速度/线控/AirPlay/歌词字号/侧滑/横屏/音质/睡眠定时均已实现）。

## 盘点：下载漏斗唯一（downloadAudio）
- **单漏斗**：`downloadAudio(for:resolvedURL:)`（model 私有，3190 附近）——`StreamCache.has(fileURL)` 已缓存即 true 短路；`cid != 0` 守卫使免挂流行惰性 false（**CI 零网络腿天然成立**，smoke 种子行 cid=0）；pendingAudioDownloads 字典去重并发；成功后 refreshCacheStats + queueLoudnessAnalysis（feat 59 联动自动复用）。
- **网络门**：precacheAllowed（wifi-only 策略）只管后台预热——`Explicitly requested downloads never consult this`（StreamCache.swift:135 注释定案）。用户点"下载"不过网关，直接漏斗。
- ** trickle 语义**：precacheAudio 循环逐曲 await + 2s sleep 防 CDN 突发；批量下载同样逐行 await downloadAudio（天然串行），行数少（用户手选）不加速度门。
- **worklist 上限**：precacheLimit=20 是防冷启动突发；用户主动批次不受其管（点了几首下几首）。

## 行级契约：PlaybackState.batchDownloadPlan（纯函数）
- **签名**：`(total: Int, selection: Set<Int>) -> [Int]?`。镜像 queueRemovalPlan 的验证形状但**去掉 playing 约束**——下载只读队列不动播放态，在播行可下、全选可下、total==1 单行可下（这是与 removal 三处不变量差异，均源自"不触碰播放"）。
- **不变量**：selection 空 nil（按钮惰性）；越界/负索引整批拒 nil（同 31/60 镜像契约：不静默裁剪，UI 不解释）；Set 吸收重复；有效批返回升序 [Int]。
- **toast**：batchDownloadToast(count:) = `已加入 \(count) 首下载`——计数=尝试数（plan 行数），不区分已缓存/新下（downloadAudio 对已缓存立即 true，语义"已请求"）。

## model 执行：downloadSelected(indices:)
plan nil 直接 return；否则升序逐行 `await downloadAudio(for: row)`（cid=0 惰性跳过、已缓存短路、并发去重），循环完 toast 一次 + note。逐行失败静默（Smart Downloads 降级语义同源）。不触碰 queue/queueIndex/播放器——多选移出的还原契约不受影响。

## UI：LibraryView 多选 pills 第三枚"下载"
镜像 60 两枚 pills 形状：arrow.down.circle 图标 + 绝对 Color.\*（tint 相对解析铁律同 60）。tap → `player.downloadSelected(selection)`，**不退出多选态**（YTM 行为：下载后可继续选）；toast 经诊断栏 note 链可见。

## smoke 61-multiselect-download（第二十尾窗，接替 60 成链尾单点兜底）
复用 60 的 drill 种子（种 5 行免挂流队列 playing=2 → 曲库 sheet 直入多选勾前两行）→ marker 冻结三 pills（60-library-multiselect 截图已有两枚，61 截图冻结第三枚下载 pill）→ ack 后 probe 调 `player.downloadSelected({0,1})`——cid=0 行惰性 false，断言无 pendingAudioDownloads 增长（net-zero 网络证据）+ toast note → 还原预态 → finishSmoke 从 60 移交（TestHarness 三签名契约）。

## 切分
- **切片 1（core，零新文件）**：batchDownloadPlan + batchDownloadToast 落 PlaybackState.swift（queueRemovalPlan 同族），钉测验证矩阵。
- **切片 2（model）**：downloadSelected + toast/note。cid=0 惰性使 CI 全绿即验收，无 UI。
- **切片 3（UI）**：第三 pill + probe 调用点。LibraryView 单 sheet 面（60 已验证多选态），PlaylistDetailView（31 多选面）不加——范围裁剪，留后。
- **切片 4（smoke）**：第二十尾窗 probe + finishSmoke 移交 + runner names/禁再激活名单 + 820s 注释块续写。

## 车道边界
- CI core 车道：plan 全不变量（空/越界/单行/全选/重复幂等）+ toast 措辞。
- smoke 车道：三 pills 形态、下载请求 note、惰性证据（无网络腿）。截图只冻结 pill 存在性，不验证下载结果。
- 真机车道：实际下载走 downloadAudio 同漏斗（loudness 联动/缓存统计自动复用），note 链观测。

# 曲库全部随机播放设计（feat 62, 2026-12-08 盘点基线 de28a74）

曲库 Songs sheet 只有排序/过滤 chips，没有任何"播放整个曲库"的入口——全库随机只能靠超级混音，但 supermix 是互动信号池（like+播放计数+最近+电台相关，骰子混洗上限 30、dislike 过滤），不是全库原样随机。YTM 对齐：Library → Songs 页顶部有 Shuffle 按钮，作用于**当前可见集合**。24 候选词 Explore 双清单排重：playAll/全部随机/全部播放 零命中；CarPlay 卡 entitlement 外部门禁、EQ 已定案拒（动响度归一咽喉+AVAudioEngine 会作废 58 的 AVQueuePlayer 迁移）、Mood/Explore 卡 WBI 签名+WAF 掷骰、音译卡数据源。

## 行级契约：PlaybackState.libraryVisibleIndices（纯函数，投影下沉）
- **动机**：visibleIndices 的复合投影（libraryRows 一次投影 + followedIndices 二次过滤）目前内联在 LibraryView 里，shuffle 按钮与列表行必须共享同一投影（单一真源）——按钮作用于"用户看到的行"。下沉纯函数后视图只剩调用。
- **签名**：`(rows: [(index:Int,title:String,artist:String,duration:Double)], bvids: [String], counts: [String:Int], recentBvids: [String], likedBvids: Set<String>, followedArtists: Set<String>, query: String, likedOnly: Bool, followedOnly: Bool, sort: LibrarySort) -> [Int]`。
- **不变量**：无过滤 = libraryRows 原序透传；followedOnly 在 sort 之后二次过滤（视图现行为保序）；空结果返回 []（按钮侧 guard）。bvids 参数仅供 liked 过滤（libraryRows 同形）。

## model 执行：playLibraryShuffled(indices:)
照 playPlaylistShuffled/playArtistShuffled 三处同构语义：guard 空 → note；shuffle 未开则置位；`queue = indices.map { queue[$0] }` takeover + `queueIndex = 0` + `play(at: 0)`。**不发明新洗牌语义**——入队按当前排序原序，isShuffle 让 advance 跳曲（与歌单/歌手随机一致）；首曲 = 排序首行，与 YTM 一致。视图传 visibleIndices（过滤态是视图私有 @State，61 的 downloadSelected 同形快照传入）。

## UI：LibraryShuffleButton（独立 struct）
- **悬崖防御**：LibraryView body 在 61 刚拆 LibraryRowButton+batchPills 才过 CI（47926227294 约束图超时史），新按钮必须独立 struct，零侵入 body。
- **isSelecting 守卫**：选中态持有 captured 队列 index，全队列重排会错乱选中映射（observable-shrinking-queue-stale-index-row-crash 同族面；de28a74 的 bounds-guard 只防越界崩，不防语义错位）——多选中按钮 .disabled。
- **落点**：sort chips 行下方独立行，YTM Shuffle 形态（shuffle 图标 +「随机播放全部」）；绝对 Color.*（tint 相对解析铁律）。

## smoke 62-shuffle-all（第二十二尾窗，接替 61 成链尾单点兜底）
probe 开头深锚 `waitForMarker("61-multiselect-download-restored", retries: 3360)`（双门契约；61 的 own-ack 与 restore 腿分离不动）→ 种免挂流队列 → 呈现曲库 sheet → marker 冻结按钮 → ack 后 probe 调 `player.playLibraryShuffled(visibleIndices)`，断言 shuffle 置位 + queueIndex==0 + 队列集合守恒 → 还原预态（harnessRestoreQueue，不走 recordPlay 污染计数）→ finishSmoke 从 61 移交。runner names 白名单 + 禁再激活名单 + 820s 注释块续写（+1 窗 ≈ +5-10s 中段 drain，840s 深锚预算不动）。

## 切分
- **切片 1（core）**：libraryVisibleIndices 落 PlaybackState.swift，钉测（无过滤透传/查询/仅收藏/仅关注/组合/空）注册 runsAllChecks。
- **切片 2（model）**：playLibraryShuffled（guard/note/toggle/takeover/play）。
- **切片 3（UI）**：LibraryShuffleButton 独立 struct + visibleIndices 改调纯函数。
- **切片 4（smoke）**：第二十二尾窗 + TestHarness 签名契约 + runner 名单/预算块。

## 车道边界
- CI core 车道：libraryVisibleIndices 全不变量（复合过滤矩阵）。
- smoke 车道：按钮存在性冻结 + shuffle 置位/queueIndex/集合守恒断言（note 链）；随机性本身不可截图——advance 跳曲语义已由 isShuffle 机制背书（与 playlist/artist 同构）。
- 真机车道：真实随机播放体验不可自动化，靠语义同构背书。

# 队列去重设计（feat 63, 2026-12-08 盘点基线 43de810）

电台漫游 + 手动加歌 + 队列接管(supixmix/歌单/电台)混用的长队列里同一首歌可以出现多次(YTM 队列本就允许重复, radio 重复 seed 时更甚)——队列 sheet 目前只有清头/清尾/清空, 没有"把重复行收走"的口。候选词排重结论: 艺人页(LocalFollowedArtistStore)、启动队列恢复(LocalQueueStore+didSet)、倍速/中断处理(interruptionNotification+routeChangeNotification 拔耳机暂停)均已实现; 主屏静态 widget 卡 App Group entitlement 外部门禁(同 CarPlay 拒); 收藏时间戳书签非 YTM 域。

## 行级契约: PlaybackState.queueDeduplicationPlan(纯函数, 下沉)
- **签名**: `(keys: [String], current: Int) -> Set<Int>`。
- **语义**: 保留每个 key 的**首次出现**; 其余重复行全部移出; 在播行(current)永不入移除集——即使它是重复(首次出现在更早处), 也保留在播、移走更早的那份。键 = DemoTrack.bvid(流的真实身份, title 相同 bvid 不同不算重复)。
- **不变量**: 空队列/无重复返回空集(调用侧 no-op note); 单元素空集; current 越界(防御)不参与; 结果不包含负值; 移除集大小 = 行数 − 保留数。
- **复用**: model 侧走现成 `removeQueueIndices(indices:)` 漏斗——它已做 current 行保护 + `survivors.firstIndex(of: queueIndex)` 的游标重映射, 去重只负责算出移除集, 不发明第二套移除语义(撤销 pill 单移除不接 batch, 同 60 契约)。

## model 执行: deduplicateQueue() -> String? (toast)
guard 队列空 → nil; plan 空 → note「没有重复曲目」返回 nil 不发 toast; 否则 removeQueueIndices(plan) + note「已去重 N 行」——N = plan.count。cursor 移动/撤销/持久化全部由漏斗既有路径背书, 本函数零新增状态。

## UI: 队列 sheet toolbar 加一枚「去重」
- **落点**: 清除已播与清空队列之间(同 .topBarTrailing 组, `arrow.triangle.2.circlepath` 图标, accessibilityLabel「去重」), `.disabled(player.queue.count <= 1)`。
- **悬崖防御**: 不动 QueueView body 现有结构, 只插一枚独立 ToolbarItem(52 清除已播已验证此面)。
- 非破坏性按钮(无 role: .destructive)——移除的都是重复行, 且漏斗保护在播行。

## smoke 63-dedupe(第二十三尾窗, 接替 62 成链尾单点兜底)
probe 开头深锚 `waitForMarker("62-shuffle-all-restored", retries: 3600)`(双门契约; 62 尾窗 restore 末尾写 -restored marker) → 种免挂流队列(harnessSeedQueue 基础上把 2 号行 bvid 改成与 0 号相同, 构造一处重复; 经 harness 方法注入, 不裸赋值) → 调 `player.deduplicateQueue()` → 断言: count 减一、queueIndex 不动(在播行保留)、被移走的是首次出现之外的那份(bvid 集合守恒: 移除后队列 bvid 无重复) → 曲库 sheet 冻结去重按钮 → ack 后净零还原(harnessRestoreQueue, 不走 recordPlay) → finishSmoke 从 62 移交。runner names 白名单 + 禁再激活名单 + 860s 注释块续写。

## 切分
- **切片 1（core）**: queueDeduplicationPlan 落 PlaybackState.swift, 钉测(无重复空集/一段重复/重复含 current 保留在播/全同键留一/单行/越界防御)注册 runsAllChecks。
- **切片 2（model）**: deduplicateQueue(note/toast/漏斗调用)。
- **切片 3（UI）**: queue sheet toolbar 独立 ToolbarItem。
- **切片 4（smoke）**: 第二十三尾窗 + TestHarness 签名契约 + runner 名单/预算块。

## 车道边界
- CI core 车道: queueDeduplicationPlan 全不变量(键矩阵含 current 重复)。
- smoke 车道: 按钮存在性冻结 + count/cursor/键守恒断言(note 链)。
- 真机车道: 真实长队列去重体验不可自动化, 靠 core 钉测背书。
