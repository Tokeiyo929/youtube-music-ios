import SwiftUI
import AVFoundation
import AVKit
import UIKit

struct RemoteVideoView: UIViewRepresentable {
    let player: AVPlayer?
    /// "fill" crops (the inline square), "fit" letterboxes (the fullscreen
    /// cover seeds this from the model's persisted 画面比例, feat 49).
    var gravity = "fill"
    func makeUIView(context: Context) -> VideoPlayerView {
        let view = VideoPlayerView()
        view.player = player
        view.gravityMode = PlaybackState.sanitizedVideoGravity(gravity)
        return view
    }
    func updateUIView(_ view: VideoPlayerView, context: Context) {
        if view.player !== player { view.player = player }
        let mode = PlaybackState.sanitizedVideoGravity(gravity)
        if view.gravityMode != mode { view.gravityMode = mode }
    }

    static func dismantleUIView(_ view: VideoPlayerView, coordinator: ()) {
        view.player = nil
    }
}

final class VideoPlayerView: UIView {
    var player: AVPlayer? { didSet { playerLayer.player = player } }
    private let playerLayer = AVPlayerLayer()
    /// Picture-in-picture (YouTube Music Premium's floating window): the
    /// controller wraps this view's own layer, and leaving the app in video
    /// mode floats the picture automatically — the system owns the
    /// background transition when the auto flag is on, so no scene-phase
    /// plumbing is needed. Inert where PiP is unavailable (simulator).
    /// var: optional lets of classes have no implicit nil, and this one is
    /// only decided after super.init (CI 47006790938).
    private var pipController: AVPictureInPictureController?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        layer.addSublayer(playerLayer)
        if AVPictureInPictureController.isPictureInPictureSupported() {
            let controller = AVPictureInPictureController(playerLayer: playerLayer)
            controller?.canStartPictureInPictureAutomaticallyFromInline = true
            pipController = controller
        } else {
            pipController = nil
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    /// The picture's ratio mode ("fit" letterboxes, "fill" crops); the
    /// fullscreen cover's 画面比例 chip writes the model, which flows
    /// back here on the next updateUIView pass.
    var gravityMode = "fill" {
        didSet { applyGravity() }
    }
    override func layoutSubviews() { super.layoutSubviews(); playerLayer.frame = bounds; applyGravity() }
    private func applyGravity() {
        playerLayer.videoGravity = gravityMode == "fill" ? .resizeAspectFill : .resizeAspect
    }
}

/// Bilibili's signature scrolling overlay for the fullscreen video: a
/// TimelineView samples the player's real clock ~30 times a second and
/// re-derives the whole comment set from the pure DanmakuLayout contract —
/// no per-comment timers, no observed per-comment state, so pausing
/// (frozen clock freezes every comment) and seeking (elapsed re-derives
/// from the new position) fall out of the clock for free. Mounts on the
/// fullscreen cover only: the inline artwork square is too cramped for
/// drifting text. The overlay never intercepts touches, so the tap
/// toggling the controls keeps working underneath.
/// feat 57 CC 字幕: YTM captions ride the bottom of the fullscreen
/// picture — one scrim-backed line, above the controls, only when the
/// switch is on and the archive carries cues. 15 fps sampling is plenty
/// for text that changes at word pace and half the cost of danmaku's 30.
private struct SubtitleOverlayView: View {
    let player: AVPlayer
    let cues: [SubtitleCue]
    /// The probe restores the queue without remounting a stream, so the
    /// AVPlayer can carry no item and its clock reads non-finite — the
    /// core query returns nil for a non-finite head. Fall back to the
    /// model's timeline clock (0 when paused at the top), which a live
    /// item never diverges from enough to matter for a caption.
    let fallbackNow: Double

    var body: some View {
        if cues.isEmpty {
            Color.clear
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 15.0)) { _ in
                let t = player.currentTime().seconds
                let text = PlaybackState.subtitleCueAt(cues, now: t.isFinite ? t : fallbackNow)
                if let text {
                    Text(text)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                        .padding(.horizontal, 24)
                        .padding(.bottom, 86)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .transition(.opacity)
                        .animation(.easeInOut(duration: 0.2), value: text)
                } else {
                    Color.clear
                }
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

private struct DanmakuOverlayView: View {
    let player: AVPlayer
    let danmaku: [Danmaku]
    /// The settings drawer's live values, passed down so the overlay stays
    /// a pure renderer: the drawer owns the state, this view only obeys.
    var opacity: Double = 1.0
    var window: Double = DanmakuLayout.window
    var allowScrolling = true
    var allowTop = true
    var allowBottom = true
    /// The drawer's 屏蔽词 list, passed down like the other settings so the
    /// overlay stays a pure renderer: entries whose text contains any of
    /// these keywords never reach the lane grid.
    var blockedKeywords: [String] = []
    /// feat 168 发送者屏蔽, passed down like the keywords so a blocked
    /// user's comments never reach the lane grid either — the block is
    /// room-wide, not a list-only trick.
    var blockedSenders: Set<String> = []
    /// The drawer's 密度 cap, passed down like the other settings: after
    /// the mode and keyword filters, only the earliest-arriving entries up
    /// to this count render. 0 = 不限.
    var densityCap: Int = 0
    /// The drawer's 字号 scale, passed down like the other settings: the
    /// comment glyph renders at fontScaledSize(base 15pt, scale).
    var fontScale: Double = 1.0
    /// feat 48 弹幕校时: the whole comment timeline shifts by this offset
    /// at the sample point (positive delays), passed down like the other
    /// settings so the overlay stays a pure renderer.
    var timelineOffset: Double = 0.0
    /// feat 90 显示区域: the drawer's area ratio, passed down like the
    /// other settings — lanes the ratio no longer admits never render.
    var areaRatio: Double = 1.0
    /// The lane grid: 15pt text plus breathing room. The view itself sits
    /// inside the safe area, so lane 0 clears the notch and the bottom
    /// fixed lane clears the home indicator without extra math; edgeInset
    /// only adds breathing room inside that frame.
    private let laneHeight: CGFloat = 26
    private let edgeInset: CGFloat = 12

    var body: some View {
        if danmaku.isEmpty {
            Color.clear
        } else {
            // 30 fps is plenty for drifting text and a third of the cost of
            // animation-rate sampling.
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { _ in
                // feat 48 弹幕校时: the offset applies as one clock shift
                // here — every filter downstream (modes, keywords, density,
                // lanes) keeps operating on the shifted instant.
                let seconds = DanmakuSettings.shiftedClock(
                    player.currentTime().seconds, offset: timelineOffset)
                GeometryReader { proxy in
                    let entries = DanmakuLayout.entries(on: danmaku, at: seconds, window: window)
                        .filter { DanmakuSettings.allows(mode: $0.comment.mode, scrolling: allowScrolling, top: allowTop, bottom: allowBottom) }
                        .filter { DanmakuSettings.survivesKeywords($0.comment.text, blocked: blockedKeywords) }
                        .filter { DanmakuSettings.survivesSender($0.comment.sender, blocked: blockedSenders) }
                    let areaed = DanmakuSettings.areaCapped(entries, ratio: areaRatio)
                    let visible = DanmakuSettings.densityCapped(areaed, cap: densityCap)
                    ZStack {
                        ForEach(visible, id: \.id) { entry in
                            commentLabel(for: entry.comment)
                                .position(position(for: entry, size: proxy.size))
                        }
                    }
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func commentLabel(for comment: Danmaku) -> some View {
        let channels = DanmakuLayout.colorChannels(for: comment.color)
        return Text(comment.text)
            .font(.system(size: DanmakuSettings.fontScaledSize(base: 15, scale: fontScale), weight: .medium))
            .foregroundStyle(Color(red: channels.red, green: channels.green, blue: channels.blue))
            .opacity(DanmakuSettings.renderedOpacity(base: 1.0, setting: opacity))
            .lineLimit(1)
            .shadow(color: .black.opacity(0.6), radius: 1.5)
    }

    /// Center coordinates for one entry: scroll modes (1-3) drift right to
    /// left across exactly the window's span; bottom/top-fixed comments sit
    /// static in their lane's row, mirrored from the matching edge.
    private func position(for entry: DanmakuEntry, size: CGSize) -> CGPoint {
        let laneY = edgeInset + laneHeight * (CGFloat(entry.lane) + 0.5)
        switch entry.comment.mode {
        case 4:
            return CGPoint(x: size.width / 2, y: size.height - laneY)
        case 5:
            return CGPoint(x: size.width / 2, y: laneY)
        default:
            let progress = DanmakuLayout.progress(elapsed: entry.elapsed, window: window)
            return CGPoint(x: size.width * (1 - CGFloat(progress)), y: laneY)
        }
    }
}

/// Bilibili's danmaku settings drawer, re-hosted as a bottom card over the
/// fullscreen picture: the master toggle plus the stepped opacity/speed
/// cycles and the three display-mode switches. A standalone struct keeps
/// the fullscreen view's type-check load flat. Chip rows cycle through
/// DanmakuSettings' steps — tapping 透明度/速度 steps to the next value and
/// the chip's label announces where in the cycle it sits.
private struct DanmakuSettingsDrawer: View {
    @Binding var showsDanmaku: Bool
    @Binding var opacity: Double
    @Binding var speed: Double
    @Binding var allowScrolling: Bool
    @Binding var allowTop: Bool
    @Binding var allowBottom: Bool
    /// The 密度 cap, same session-local family as opacity/speed: tapping
    /// the chip steps 不限 → ¼屏 → ½屏 → ¾屏 and back.
    @Binding var densityCap: Int
    /// The 字号 scale, same session-local family as density: tapping the
    /// chip cycles 标准 → 大 → 小 → 标准, and the overlay renders at the
    /// scaled size.
    @Binding var fontScale: Double
    /// feat 48 校时 offset: persisted on the model like opacity/speed —
    /// a corrected sync survives relaunch, so the chip writes through the
    /// model's setter instead of a session-local channel.
    @Binding var offset: Double
    /// feat 90 显示区域: persisted on the model like 校时 — the chip
    /// writes through the model's setter instead of a session-local
    /// channel, so the band survives relaunch.
    @Binding var areaRatio: Double
    /// feat 107 高能条: persisted on the model like 显示区域 — the chip
    /// flips the player page's density strip through the model's setter,
    /// so the choice survives relaunch.
    @Binding var heatOn: Bool
    /// The 屏蔽词 list lives on the model (persisted), so the drawer reads a
    /// snapshot and hands add/remove back through closures — same shape as
    /// the queue sheet's model handoffs.
    let keywords: [String]
    let onAddKeyword: (String) -> Void
    let onRemoveKeyword: (String) -> Void
    /// feat 104 发弹幕: the draft/hint live in the fullscreen view's
    /// session-local state; the drawer only renders the row and hands
    /// the send back through the closure — the keyword block's shape.
    @Binding var danmakuDraft: String
    @Binding var danmakuSendHint: String?
    let isSendingDanmaku: Bool
    let onSendDanmaku: (Int, Int) -> Void
    /// feat 144 弹幕列表: the playing track's comments, passed down like
    /// the keywords snapshot so the panel renders what the room said; the
    /// expanded flag lives in the fullscreen view's session-local state
    /// (the drill arms it) and the seek hands back through the closure —
    /// the drawer owns no playback state.
    let danmaku: [Danmaku]
    @Binding var showsList: Bool
    let onSeek: (Double) -> Void
    /// feat 168 发送者屏蔽: the blocked senders snapshot plus the toggle
    /// closure — the list row's 屏蔽 button flips one user, and the
    /// keyword-style chip row unblocks (the list filters blocked senders
    /// out, so the chips are the only way back).
    let blockedSenders: Set<String>
    let onToggleSender: (String) -> Void
    /// feat 169 列表合并相同内容: persisted on the model like 高能条 —
    /// the chip writes through the model's setter, so the choice survives
    /// relaunch and the list re-derives on the next render.
    @Binding var mergeOn: Bool
    @State private var keywordDraft = ""
    // feat 105 发送行的色板/模式选择：会话态不持久化（B 站网页同构），
    // 关抽屉即复位；发送闭包把两个值一起带走。
    @State private var danmakuColor = 16777215
    @State private var danmakuMode = 1

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("弹幕设置")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { showsDanmaku = false }
                } label: {
                    Text(showsDanmaku ? "弹幕开" : "弹幕关")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(showsDanmaku ? .black : .white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(showsDanmaku ? Color.white : Color.white.opacity(0.2), in: Capsule())
                }
                .accessibilityLabel(showsDanmaku ? "关闭弹幕" : "打开弹幕")
            }
            chipRow(title: "不透明度", label: DanmakuSettings.opacityLabel(for: opacity)) {
                opacity = DanmakuSettings.nextOpacity(after: opacity)
            }
            chipRow(title: "滚动速度", label: DanmakuSettings.speedLabel(for: speed)) {
                speed = DanmakuSettings.nextSpeed(after: speed)
            }
            chipRow(title: "弹幕密度", label: DanmakuSettings.densityLabel(for: densityCap)) {
                densityCap = DanmakuSettings.nextDensityCap(after: densityCap)
            }
            chipRow(title: "弹幕字号", label: DanmakuSettings.fontScaleLabel(for: fontScale)) {
                fontScale = DanmakuSettings.nextFontScale(after: fontScale)
            }
            chipRow(title: "弹幕校时", label: DanmakuSettings.offsetLabel(for: offset)) {
                offset = DanmakuSettings.nextOffset(after: offset)
            }
            chipRow(title: "显示区域", label: DanmakuSettings.areaLabel(for: areaRatio)) {
                areaRatio = DanmakuSettings.nextAreaRatio(after: areaRatio)
            }
            chipRow(title: "高能条", label: heatOn ? "开" : "关") {
                heatOn.toggle()
            }
            chipRow(title: "弹幕列表", label: showsList ? "开" : "关") {
                withAnimation(.easeInOut(duration: 0.15)) { showsList.toggle() }
            }
            // feat 169 列表合并相同内容: the collapse toggle only shapes
            // the list panel below — the overlay keeps rendering every
            // comment either way.
            chipRow(title: "合并相同内容", label: mergeOn ? "开" : "关") {
                mergeOn.toggle()
            }
            if showsList {
                danmakuListSection
            }
            HStack(spacing: 10) {
                modeChip("滚动", isOn: allowScrolling) { allowScrolling.toggle() }
                modeChip("顶部", isOn: allowTop) { allowTop.toggle() }
                modeChip("底部", isOn: allowBottom) { allowBottom.toggle() }
                Spacer()
            }
            sendSection
            keywordSection
        }
        .padding(20)
        .background(Color.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    /// feat 144 弹幕列表: the playing track's comments as a scrollable
    /// roster — B站's fullscreen 弹幕列表, hosted inside the drawer. Rows
    /// carry the comment's on-screen moment (the shared clockText renders
    /// it m:ss) and its dm color; tapping one seeks the player to that
    /// moment and collapses the list. DanmakuSettings.listRows applies the
    /// same keyword filter as the overlay and the 校时 shift; the height
    /// cap keeps the drawer a bottom card even in a busy room.
    private var danmakuListSection: some View {
        // feat 169: the merge shapes the source before the shared filter —
        // merged runs ride the same keyword/sender gates and 校时 shift as
        // every comment, and the run's head keeps the seek instant.
        let source = mergeOn ? DanmakuSettings.mergedByContent(danmaku) : danmaku
        let rows = DanmakuSettings.listRows(source, blocked: keywords, senders: blockedSenders, offset: offset)
        return Group {
            if rows.isEmpty {
                Text("这条视频还没有弹幕")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 10)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            HStack(spacing: 10) {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.15)) { showsList = false }
                                    onSeek(row.seconds)
                                } label: {
                                    HStack(spacing: 10) {
                                        Text(PlaybackState.clockText(row.seconds))
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.white.opacity(0.6))
                                        let channels = DanmakuLayout.colorChannels(for: row.color)
                                        Text(row.text)
                                            .font(.caption)
                                            .foregroundStyle(Color(red: channels.red, green: channels.green, blue: channels.blue))
                                            .lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                }
                                // feat 169: the merged run's size badge —
                                // only runs above one carry it, so the
                                // unmerged list renders byte-identical.
                                if row.dupCount > 1 {
                                    Text("x\(row.dupCount)")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.7))
                                }
                                // feat 168: the dm attribute line's sender,
                                // dimmed like the clock; the 屏蔽 capsule
                                // flips one user out of the list (the seek
                                // tap stays on the row's own Button).
                                if !row.sender.isEmpty {
                                    Text(row.sender)
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.5))
                                        .lineLimit(1)
                                    Button {
                                        onToggleSender(row.sender)
                                    } label: {
                                        Text("屏蔽")
                                            .font(.caption2)
                                            .foregroundStyle(.white.opacity(0.8))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.white.opacity(0.15), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 5)
                        }
                    }
                }
                .frame(maxHeight: 240)
            }
        }
    }

    /// B站's 屏蔽词 block: an input row committing on return or the plus
    /// button, then the newest-first chips with per-chip ✕. Chips carry
    /// lineLimit(1) without minimumScaleFactor — that combo evaporates CJK
    /// glyphs (run 4714…), and a keyword shorter than its capsule never
    /// needs scaling.
    private var keywordSection: some View {
        VStack(spacing: 10) {
            HStack {
                Text("屏蔽词")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                if !keywords.isEmpty {
                    Text("\(keywords.count)/\(LocalDanmakuKeywordStore.limit)")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            HStack(spacing: 8) {
                TextField("添加屏蔽词", text: $keywordDraft)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .onSubmit(commitKeyword)
                Button(action: commitKeyword) {
                    Image(systemName: "plus.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("添加屏蔽词")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            if !keywords.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(keywords, id: \.self) { word in
                        HStack(spacing: 4) {
                            Text(word)
                                .font(.caption)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Button {
                                onRemoveKeyword(word)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            .accessibilityLabel("移除屏蔽词 \(word)")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.15), in: Capsule())
                    }
                }
            }
            // feat 168 已屏蔽用户: same chip shape as the keywords — the
            // list hides blocked senders' rows, so these capsules are the
            // only way back. Set iteration is unordered; sorted() keeps
            // the grid stable across renders.
            if !blockedSenders.isEmpty {
                HStack {
                    Text("已屏蔽用户")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                    Spacer()
                    Text("\(blockedSenders.count)")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(blockedSenders.sorted(), id: \.self) { sender in
                        HStack(spacing: 4) {
                            Text(sender)
                                .font(.caption)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Button {
                                onToggleSender(sender)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            .accessibilityLabel("解除屏蔽 \(sender)")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.15), in: Capsule())
                    }
                }
            }
        }
    }

    private func commitKeyword() {
        let word = keywordDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }
        onAddKeyword(word)
        keywordDraft = ""
    }

    /// feat 104 发弹幕 block: B站's send row hosts the draft TextField
    /// plus a send button; the hint line reports the deterministic
    /// outcome (未登录 / 拒绝 / 已发送). CommentsView's send contract
    /// mirrored — the draft only clears on .ok, and the smoke lane's
    /// trigger registers on the field's appear exactly like the comment
    /// input bar.
    private var sendSection: some View {
        VStack(spacing: 10) {
            HStack {
                Text("发弹幕")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
            }
            HStack(spacing: 8) {
                TextField("发个弹幕见证当下", text: $danmakuDraft)
                    .onAppear { TestHarness.danmakuSendTrigger = { color, mode in fireProbeSend(color: color, mode: mode) } }
                    .onDisappear { TestHarness.danmakuSendTrigger = nil }
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit { onSendDanmaku(danmakuColor, danmakuMode) }
                    .disabled(isSendingDanmaku)
                Button { onSendDanmaku(danmakuColor, danmakuMode) } label: {
                    Text(isSendingDanmaku ? "发送中" : "发送")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSendingDanmaku ? .white.opacity(0.4) : .white)
                }
                .disabled(isSendingDanmaku || !DanmakuPost.isSendable(danmakuDraft))
                .accessibilityLabel("发送弹幕")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            // feat 105 色板与模式行：八色圆点（选中加白描边环）+ 三模式
            // capsule，全在发送框下一行；通道折色复用 DanmakuSettings 的
            // 同一渲染真源，发的颜色和 overlay 里看到的完全一致。
            HStack(spacing: 10) {
                ForEach(DanmakuPost.colorPalette, id: \.color) { entry in
                    Button {
                        danmakuColor = entry.color
                    } label: {
                        let channels = DanmakuLayout.colorChannels(for: entry.color)
                        Circle()
                            .fill(Color(red: channels.red, green: channels.green, blue: channels.blue))
                            .frame(width: 20, height: 20)
                            .overlay(Circle().stroke(
                                danmakuColor == entry.color ? Color.white : Color.clear, lineWidth: 2))
                    }
                    .accessibilityLabel("弹幕颜色\(entry.name)")
                }
                Spacer()
                ForEach(DanmakuPost.modeOptions, id: \.value) { option in
                    Button {
                        danmakuMode = option.value
                    } label: {
                        Text(option.name)
                            .font(.caption2.weight(danmakuMode == option.value ? .bold : .regular))
                            .foregroundStyle(danmakuMode == option.value ? .black : .white.opacity(0.7))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                danmakuMode == option.value ? Color.white : Color.white.opacity(0.15),
                                in: Capsule())
                    }
                    .accessibilityLabel("弹幕模式\(option.name)")
                }
            }
            if let hint = danmakuSendHint {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// smoke 车道的发送触发器：probe 预填草稿走真发送路径（CI 无
    /// SESSDATA，未登录分支给确定文案并单次回报；真机无人挂载）。
    /// feat 105 后 probe 同时指定色/模式，覆盖 styleRow 的默认白/滚动。
    private func fireProbeSend(color: Int, mode: Int) {
        danmakuDraft = "smoke probe draft"
        danmakuColor = color
        danmakuMode = mode
        onSendDanmaku(color, mode)
    }

    /// One stepped row: the title, then the chip carrying the current
    /// step's label (stepping cycles, so the chip doubles as the readout).
    private func chipRow(title: String, label: String, step: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            Button(action: step) {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.white, in: Capsule())
            }
        }
    }

    private func modeChip(_ title: String, isOn: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isOn ? .black : .white.opacity(0.7))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(isOn ? Color.white : Color.white.opacity(0.15), in: Capsule())
        }
    }
}

/// Fullscreen video (YTM's expanded player): the playing AVPlayer
/// re-presented edge-to-edge over black, letterboxed; a tap toggles the
/// compact control overlay, which auto-hides like the system player's.
/// A standalone view keeps the home surface's type-check load flat, and
/// the model arrives as a plain property because @Observable environment
/// propagation into presentations has burned this app before (the queue
/// sheet re-injects for the same reason).
/// 驾车模式使用共享进度条和固定十秒的快进、后退按钮。
struct DrivingModeView: View {
    let model: MusicPlayerModel
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 28) {
                // Exit affordance, the layer's only chrome.
                HStack {
                    Button(action: onClose) {
                        Image(systemName: "chevron.down")
                            .font(.title2.weight(.medium))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("退出驾驶模式")
                    Spacer()
                    Text("驾驶模式")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Spacer()
                    Color.clear.frame(width: 44, height: 44)
                }
                Spacer()
                CachedArtworkPhase(url: model.track.artworkURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Rectangle().fill(Color.white.opacity(0.12))
                    }
                }
                .frame(width: 260, height: 260)
                .clipShape(RoundedRectangle(cornerRadius: 24))
                VStack(spacing: 6) {
                    Text(model.displayName(for: model.track))
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(model.track.artist)
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
                .padding(.horizontal, 24)
                ScrubSlider(model: model, touchHeight: 44)
                HStack(spacing: 18) {
                    Button(action: { model.seekRelative(-10) }) {
                        Image(systemName: "gobackward.10")
                            .font(.system(size: 44, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("后退 10 秒")
                    .disabled(model.duration == 0)
                    PlaybackToggleButton(model: model, size: 64, iconSize: 52, tint: .white)
                    Button(action: { model.seekRelative(10) }) {
                        Image(systemName: "goforward.10")
                            .font(.system(size: 44, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("前进 10 秒")
                    .disabled(model.duration == 0)
                    Button(action: { Task { await model.skipForward() } }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 44, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("下一首")
                    .disabled(!model.canSkipForward)
                    .opacity(model.canSkipForward ? 1 : 0.42)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
        }
    }
}

struct VideoFullscreenView: View {
    let model: MusicPlayerModel
    let onClose: () -> Void
    @State private var showsControls = true
    /// Bilibili's danmaku toggle: session-local, defaulting on, so a user
    /// who wants a clean picture can silence the overlay without touching
    /// the archive fetch.
    @State private var showsDanmaku = true
    /// The settings drawer's live values: opacity/speed live on the model
    /// (feat 46 — persisted, probe-reachable), the mode switches stay
    /// session-local, and the overlay reads everything through the mount
    /// below.
    @State private var allowScrolling = true
    @State private var allowTop = true
    @State private var allowBottom = true
    @State private var showsDanmakuSettings = false
    /// feat 144 弹幕列表: session-local like the drawer itself — a
    /// re-presentation starts collapsed, and the 144 drill arms it ahead
    /// of the first onAppear.
    @State private var showsList = false
    /// 89's fullscreen lock (Bilibili's 锁定): session-local, so a
    /// re-presentation starts unlocked. While locked the controls overlay
    /// is replaced by the unlock button alone — the picture, the danmaku
    /// and the captions keep playing, but no tap can re-show or dismiss
    /// any overlay (the tap policy swallows everything), and the
    /// auto-hide countdown stops mattering because the controls are not
    /// rendered at all.
    @State private var isLocked = false
    /// feat 104 发弹幕: draft/hint are session-local like the drawer's
    /// chips; the send rides BiliDirectClient.shared like feat 103's
    /// comments, and a .ok echoes locally at the shifted playhead so the
    /// sent danmaku is visible immediately (校时 offset shared).
    @State private var danmakuDraft = ""
    @State private var danmakuSendHint: String?
    @State private var isSendingDanmaku = false
    /// The 密度 cap seeds from the persisted probe channel so a probe can
    /// arm it before this view is first presented (the drawer's own taps
    /// stay session-local, same family as opacity/speed). Re-presenting
    /// recreates this state, so the next open re-reads the key.
    @State private var danmakuDensityCap = UserDefaults.standard.integer(forKey: "danmaku_density_cap")
    /// The 字号 scale seeds from the persisted probe channel like the
    /// density cap: a probe can arm it before the first presentation, and a
    /// missing or foreign value falls back to 标准 so the label and the
    /// rendered glyph never disagree.
    @State private var danmakuFontScale = {
        let stored = UserDefaults.standard.double(forKey: "danmaku_font_scale")
        return DanmakuSettings.fontScales.contains(stored) ? stored : 1.0
    }()
    private struct SurfaceScrub {
        let selection: UUID
        let origin: Double
        let duration: Double
        let width: Double
        var offset: Double

        var target: Double {
            PlaybackState.scrubTarget(elapsed: origin, offset: offset, duration: duration)
        }

        func offset(at translation: CGFloat) -> Double {
            PlaybackState.dragSeconds(anchorX: 0, currentX: translation, width: width, duration: duration)
        }
    }

    @State private var surfaceScrub: SurfaceScrub?
    @State private var ignoresDrag = false
    @State private var isTimelineScrubbing = false
    @GestureState private var isSurfaceDragging = false
    @State private var lastControlTap = UUID()

    private var hideControlsRequest: UUID? {
        guard showsControls, model.isPlaying, !model.isBuffering, !isLocked,
              !showsDanmakuSettings, !isTimelineScrubbing, surfaceScrub == nil,
              model.capturedFrame == nil else { return nil }
        return lastControlTap
    }

    private var allowsSurfaceScrubbing: Bool {
        model.mode == .video && model.duration > 0 && !isLocked && !isTimelineScrubbing
            && !showsDanmakuSettings && model.capturedFrame == nil
    }

    /// feat 104 发弹幕：走 BiliDirectClient 与评论同一 mutations 门禁；
    /// .ok 时把发出的弹幕回显进 model.danmaku——overlay 渲染在
    /// DanmakuSettings.shiftedClock 上，回显秒数同轴偏移，校时状态下
    /// 刚发的弹幕才立刻可见。outcome 驱动抽屉提示行并回报 smoke。
    private func sendDanmaku(color: Int, mode: Int) {
        let text = danmakuDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard DanmakuPost.isSendable(text), !isSendingDanmaku else { return }
        isSendingDanmaku = true
        danmakuSendHint = nil
        let bvid = model.track.bvid
        let cid = model.track.cid
        let seconds = DanmakuSettings.shiftedClock(
            model.elapsedSeconds, offset: model.danmakuTimelineOffset)
        Task { @MainActor in
            let outcome = (try? await BiliDirectClient.shared.postDanmaku(
                bvid: bvid, cid: cid, text: text, color: color, mode: mode)) ?? .rejected
            isSendingDanmaku = false
            switch outcome {
            case .ok:
                danmakuDraft = ""
                model.danmaku.append(Danmaku(seconds: seconds, mode: mode, color: color, text: text))
                model.danmaku.sort { $0.seconds < $1.seconds }
                danmakuSendHint = "已发送 · \(DanmakuPost.colorName(for: color)) · \(DanmakuPost.modeName(for: mode))"
                TestHarness.danmakuSendReport?("sent")
            case .notLoggedIn:
                danmakuSendHint = "未登录：在缓存设置粘贴 SESSDATA 与 bili_jct 后可发弹幕"
                TestHarness.danmakuSendReport?("not-logged-in hint")
            case .rejected:
                danmakuSendHint = "发送被拒绝（风控或服务端），稍后再试"
                TestHarness.danmakuSendReport?("rejected")
            }
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RemoteVideoView(player: model.videoPlayer, gravity: model.videoGravity)
                .ignoresSafeArea()
                // feat 91 画面调节: the three knobs grade the picture
                // surface only — the overlay text rides above untouched,
                // B站's adjustment never tints the comments. The additive
                // brightness offset plus contrast/saturation multipliers
                // come straight from the preset's params.
                .brightness(model.pictureFilter.params.brightness)
                .contrast(model.pictureFilter.params.contrast)
                .saturation(model.pictureFilter.params.saturation)
            videoGestureSurface
            // The comments ride above the picture, below the controls, and
            // only when this track's archive actually has some. Safe-area
            // respecting on purpose: run 47144469724's 05 capture showed
            // lane 0 colliding with the status bar when the overlay went
            // edge-to-edge, so the lanes now start below the notch.
            if !model.danmaku.isEmpty, showsDanmaku {
                DanmakuOverlayView(player: model.videoPlayer, danmaku: model.danmaku,
                                   opacity: model.danmakuOpacity,
                                   window: DanmakuSettings.travelWindow(speedScale: model.danmakuSpeed),
                                   allowScrolling: allowScrolling,
                                   allowTop: allowTop,
                                   allowBottom: allowBottom,
                                   blockedKeywords: model.danmakuKeywords,
                                   blockedSenders: model.danmakuBlockedSenders,
                                   densityCap: danmakuDensityCap,
                                   fontScale: danmakuFontScale,
                                   timelineOffset: model.danmakuTimelineOffset,
                                   areaRatio: model.danmakuAreaRatio)
            }
            if model.isSubtitlesOn {
                SubtitleOverlayView(player: model.videoPlayer, cues: model.subtitleCues,
                                    fallbackNow: model.progress * model.duration)
            }
            if let offset = scrubOffset {
                // 92 滑动进度: B站's drag bubble rides center-screen while
                // the finger is down — current time → landing time in the
                // shared clock format. Hit-testing off so the drag keeps
                // flowing underneath it.
                Text(PlaybackState.scrubBubble(elapsed: scrub.origin, offset: scrub.offset, duration: scrub.duration))
                    .font(.title3.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .allowsHitTesting(false)
            }
            if isLocked {
                // The lock's own button is the only thing on screen: B站's
                // locked surface keeps a single unlock affordance at the
                // top-left while the video, danmaku and captions continue
                // underneath. A hidden lock would be a dead screen, so
                // this button never auto-hides.
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isLocked = false
                        // Restart the auto-hide countdown; if the old
                        // countdown is still alive it will simply win a
                        // little earlier — B站's unlock behaves the same.
                        showsControls = true
                    }
                    model.note("unlocked")
                } label: {
                    Image(systemName: "lock.open.fill")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Color.black.opacity(0.4)))
                }
                .accessibilityLabel("解锁屏幕")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(16)
                .transition(.opacity)
            } else if showsControls {
                controls
                    .simultaneousGesture(TapGesture().onEnded { lastControlTap = UUID() })
                    .transition(.opacity)
            }
            if showsDanmakuSettings {
                DanmakuSettingsDrawer(showsDanmaku: $showsDanmaku,
                                      // feat 46: opacity/speed round-trip
                                      // through the model's persisted setters,
                                      // so every chip tap lands in
                                      // UserDefaults and survives relaunch.
                                      opacity: Binding(get: { model.danmakuOpacity },
                                                       set: { model.setDanmakuOpacity($0) }),
                                      speed: Binding(get: { model.danmakuSpeed },
                                                     set: { model.setDanmakuSpeed($0) }),
                                      allowScrolling: $allowScrolling,
                                      allowTop: $allowTop,
                                      allowBottom: $allowBottom,
                                      densityCap: $danmakuDensityCap,
                                      fontScale: $danmakuFontScale,
                                      // feat 48: 校时 rides the same
                                      // persisted setters as opacity/speed,
                                      // so the drawer's chip tap lands in
                                      // UserDefaults and shifts the overlay
                                      // on the next sample frame.
                                      offset: Binding(get: { model.danmakuTimelineOffset },
                                                      set: { model.setDanmakuTimelineOffset($0) }),
                                      // feat 90: 显示区域 rides the same
                                      // persisted-setter family as 校时, so
                                      // the chip tap lands in UserDefaults
                                      // and the lane cap re-derives on the
                                      // next sample frame.
                                      areaRatio: Binding(get: { model.danmakuAreaRatio },
                                                         set: { model.setDanmakuAreaRatio($0) }),
                                      // feat 107: 高能条 rides the same
                                      // persisted-setter family as 显示区域,
                                      // so the chip flip lands in
                                      // UserDefaults and the player page's
                                      // strip re-derives on the next render.
                                      heatOn: Binding(get: { model.danmakuHeatOn },
                                                      set: { model.setDanmakuHeatOn($0) }),
                                      keywords: model.danmakuKeywords,
                                      onAddKeyword: { model.addDanmakuKeyword($0) },
                                      onRemoveKeyword: { model.removeDanmakuKeyword($0) },
                                      // feat 104: the send row rides the
                                      // fullscreen view's session-local
                                      // draft/hint; the send itself goes
                                      // through BiliDirectClient like 103's
                                      // comments.
                                      danmakuDraft: $danmakuDraft,
                                      danmakuSendHint: $danmakuSendHint,
                                      isSendingDanmaku: isSendingDanmaku,
                                      onSendDanmaku: { color, mode in sendDanmaku(color: color, mode: mode) },
                                      // feat 144: the list panel renders the
                                      // model's parsed comments and seeks
                                      // through the model like the A-B loop;
                                      // the expanded flag rides the
                                      // fullscreen view's session-local
                                      // state so the drill can arm it.
                                      danmaku: model.danmaku,
                                      showsList: $showsList,
                                      onSeek: { model.seek(to: $0) },
                                      // feat 168: the sender axis rides the
                                      // model's persisted mirror like the
                                      // keywords above.
                                      blockedSenders: model.danmakuBlockedSenders,
                                      onToggleSender: { model.toggleDanmakuSenderBlock($0) },
                                      // feat 169: the merge toggle rides the
                                      // same persisted-setter family as 高能条.
                                      mergeOn: Binding(get: { model.danmakuListMerge },
                                                       set: { model.setDanmakuListMerge($0) }) )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if let frame = model.capturedFrame {
                // feat 95 截图分享: the overlay rides above everything
                // (it replaces the surface for the moment it is open) and
                // closes through the model, so the probe and the button
                // share one channel.
                FrameShareOverlay(frame: frame,
                                  onClose: {
                                      withAnimation(.easeInOut(duration: 0.2)) { model.capturedFrame = nil }
                                  })
                    .transition(.opacity)
            }
        }
        .task(id: hideControlsRequest) {
            guard let request = hideControlsRequest else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            guard !Task.isCancelled, request == hideControlsRequest else { return }
            withAnimation(.easeInOut(duration: 0.2)) { showsControls = false }
        }
        .onChange(of: isSurfaceDragging) { _, dragging in
            if !dragging { clearSurfaceScrub() }
        }
        .onChange(of: model.trackSelection) { _, _ in
            cancelSurfaceScrub()
            lastControlTap = UUID()
        }
        .onChange(of: allowsSurfaceScrubbing) { _, allowed in
            if !allowed { cancelSurfaceScrub() }
        }
        .onChange(of: model.isPlaying) { _, playing in
            if !playing && !isLocked { showsControls = true }
        }
        .onChange(of: model.isResolveFailed) { _, failed in
            if failed && !isLocked { showsControls = true }
        }
        .onAppear {
            // feat 46's drill: 37-danmaku-persist arms the persisted
            // opacity/speed through the model's setters, then sets this
            // channel before the fullscreen view presents, so onAppear
            // lands with the drawer already up — the capture freezes the
            // highlighted 半/慢速 chips without UI automation (the same
            // onAppear-consumes-the-key pattern as the playlist drill).
            // The key is cleared here so a user-driven re-presentation
            // never opens the drawer on its own.
            if UserDefaults.standard.bool(forKey: "danmaku_drawer_open") {
                UserDefaults.standard.removeObject(forKey: "danmaku_drawer_open")
                withAnimation(.easeInOut(duration: 0.2)) { showsDanmakuSettings = true }
                model.note("drawer drill armed")
            }
            // feat 144's list drill: the same onAppear-consumes-the-key
            // pattern as the drawer drill — the probe arms the channel
            // before the fullscreen view presents, so onAppear lands with
            // the drawer up and the comment roster expanded, and the
            // capture freezes the list rows without UI automation. The
            // key is cleared here so a user-driven re-presentation never
            // opens the list on its own.
            if UserDefaults.standard.bool(forKey: "danmaku_list_open") {
                UserDefaults.standard.removeObject(forKey: "danmaku_list_open")
                withAnimation(.easeInOut(duration: 0.2)) {
                    showsDanmakuSettings = true
                    showsList = true
                }
                model.note("danmaku list drill armed")
            }
            // 89's lock drill: the same onAppear-consumes-the-key pattern
            // as the drawer drill — a probe arms the channel before the
            // fullscreen view presents, so onAppear lands with the lock
            // already on and the capture freezes the locked surface
            // without UI automation. The key is cleared here so a
            // user-driven re-presentation never locks on its own.
            if UserDefaults.standard.bool(forKey: "fullscreen_lock_armed") {
                UserDefaults.standard.removeObject(forKey: "fullscreen_lock_armed")
                withAnimation(.easeInOut(duration: 0.2)) { isLocked = true }
                model.note("lock drill armed")
            }
            // 92's scrub drill: the same onAppear-consumes-the-key pattern
            // as the drawer and lock drills — a probe arms the channel
            // with a Double second-offset payload before the fullscreen
            // view presents, so onAppear lands with the scrub bubble
            // already riding the mid-drag surface (no UI automation can
            // hold a finger down for a capture). The key is cleared here
            // so a user-driven re-presentation never bubbles on its own.
            if let armed = UserDefaults.standard.object(forKey: "fullscreen_scrub_armed") as? Double {
                UserDefaults.standard.removeObject(forKey: "fullscreen_scrub_armed")
                surfaceScrub = SurfaceScrub(selection: model.trackSelection, origin: model.elapsedSeconds,
                                            duration: model.duration, width: 1, offset: armed)
                model.note("scrub drill armed")
            }
            // feat 95 截图: prime the pixel sink at presentation so the
            // capture button's first tap finds a decoded buffer at the
            // clock (an output bolted on at tap time can copy nil).
            // Re-attachment after a track swap is handled inside
            // attachFrameOutput.
            model.attachFrameOutput()
        }
    }

    private var videoGestureSurface: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                    switch PlaybackState.fullscreenTapPolicy(showsDanmakuSettings: showsDanmakuSettings, isLocked: isLocked) {
                    case .dismissDrawer:
                        withAnimation(.easeInOut(duration: 0.2)) { showsDanmakuSettings = false }
                    case .toggleControls:
                        withAnimation(.easeInOut(duration: 0.2)) { showsControls.toggle() }
                    case .ignored:
                        break
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 20)
                        .updating($isSurfaceDragging) { _, dragging, _ in dragging = true }
                        .onChanged { value in
                            guard allowsSurfaceScrubbing, !ignoresDrag else { return }
                            if surfaceScrub == nil {
                                guard abs(value.translation.width) > abs(value.translation.height) else {
                                    ignoresDrag = true
                                    return
                                }
                                surfaceScrub = SurfaceScrub(selection: model.trackSelection,
                                                            origin: model.livePlaybackSeconds,
                                                            duration: model.duration,
                                                            width: max(proxy.size.width, 1), offset: 0)
                            }
                            guard let scrub = surfaceScrub, scrub.selection == model.trackSelection else { return }
                            surfaceScrub?.offset = scrub.offset(at: value.translation.width)
                        }
                        .onEnded { value in
                            defer { clearSurfaceScrub() }
                            guard allowsSurfaceScrubbing, !ignoresDrag, var scrub = surfaceScrub,
                                  scrub.selection == model.trackSelection else { return }
                            scrub.offset = scrub.offset(at: value.translation.width)
                            model.seek(to: scrub.target)
                        }
                )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func cancelSurfaceScrub() {
        surfaceScrub = nil
        ignoresDrag = isSurfaceDragging
    }

    private func clearSurfaceScrub() {
        surfaceScrub = nil
        ignoresDrag = false
    }

    private var controls: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { onClose() } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("退出全屏")
                Button {
                    // Locking freezes the surface: the controls hide and
                    // the auto-hide countdown stops mattering because the
                    // locked overlay renders only the unlock button. An
                    // open drawer stays put — the locked tap policy
                    // swallows everything, so B站's locked surface can
                    // only be left via this button.
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isLocked = true
                        showsControls = false
                    }
                    model.note("locked")
                } label: {
                    Image(systemName: "lock.fill")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("锁定屏幕")
                Text(model.displayName(for: model.track))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { showsDanmaku.toggle() }
                } label: {
                    Image(systemName: showsDanmaku ? "bubble.left.fill" : "bubble.left")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(showsDanmaku ? "关闭弹幕" : "打开弹幕")
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showsDanmakuSettings = true }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("弹幕设置")
                Button {
                    // feat 95 截图: the tap samples the pixel sink and
                    // raises the share overlay in one shot. A nil return
                    // (empty sink) stays silent above the video — the note
                    // chain is the failure channel, not a broken toast.
                    model.captureVideoFrame()
                } label: {
                    Image(systemName: "camera.viewfinder")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("截图")
            }
            .padding(.horizontal, 16)
            Spacer()
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    // feat 49 画面比例: the cycle chip — fit letterboxes,
                    // fill crops. The tap writes through the model's
                    // persisted setter so it survives relaunch, and the
                    // video layer re-derives its AVPlayerLayer.gravity on
                    // the next updateUIView pass.
                    Button {
                        model.setVideoGravity(PlaybackState.nextVideoGravity(after: model.videoGravity))
                    } label: {
                        Text(PlaybackState.videoGravityLabel(for: model.videoGravity))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
                    }
                    .accessibilityLabel("画面比例")
                    // feat 91 画面调节: the cycle chip — 标准 → 鲜艳 →
                    // 柔和 wraps. The tap writes through the model's
                    // persisted setter so the grade survives relaunch, and
                    // the picture layer re-grades on the next render pass;
                    // the danmaku and captions above never re-grade with
                    // it.
                    Button {
                        model.setPictureFilter(PlaybackState.nextPictureFilter(after: model.pictureFilter))
                    } label: {
                        Text(model.pictureFilter.rawValue)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
                    }
                    .accessibilityLabel("画面调节")
                    // feat 51 A-B 段落循环: the three-state cycle chip —
                    // unarmed taps arm A at the playhead, armed-A taps arm
                    // B there (a B at-or-before A re-arms A instead, so a
                    // mistap never wipes the window), a full loop's tap
                    // disarms. Armed renders filled so the live window is
                    // legible against the letterboxed video. The tick gate
                    // in syncFromPlayer does the actual rewinding.
                    Button {
                        if model.abLoopStart == nil, model.abLoopEnd == nil {
                            model.setABLoop(start: model.progress, end: nil)
                        } else if model.abLoopStart != nil, model.abLoopEnd == nil {
                            if let start = model.abLoopStart, model.progress > start {
                                model.setABLoop(start: start, end: model.progress)
                            } else {
                                model.setABLoop(start: model.progress, end: nil)
                            }
                        } else {
                            model.clearABLoop()
                        }
                    } label: {
                        Text(PlaybackState.abLoopLabel(start: model.abLoopStart, end: model.abLoopEnd))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(model.abLoopStart == nil && model.abLoopEnd == nil ? .white : Color.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background {
                                if model.abLoopStart != nil || model.abLoopEnd != nil {
                                    Capsule().fill(Color.white)
                                } else {
                                    Capsule().strokeBorder(Color.white.opacity(0.5), lineWidth: 1)
                                }
                            }
                    }
                    .accessibilityLabel("A-B 循环")
                    Spacer()
                }
                ScrubSlider(model: model, touchHeight: 44, showsPlaybackButton: true,
                            surfacePreview: surfaceScrub?.target, onScrubbingChanged: { isTimelineScrubbing = $0 })
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

}

/// feat 95 截图分享: the fullscreen surface's share overlay — the captured
/// frame on a near-black backdrop with 分享 and 保存到相册. One-shot OS
/// surfaces (ShareLink / UIImageWriteToSavedPhotosAlbum) plus the close
/// button; the frame lives session-local on the model, so the overlay is
/// never resurrected by a relaunch. A standalone struct keeps the
/// type-check cliff away from VideoFullscreenView's body
/// (queue-list-typecheck-cliff-extract-struct 同款).
private struct FrameShareOverlay: View {
    let frame: UIImage
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("画面截图")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.white.opacity(0.2)))
                }
                .accessibilityLabel("关闭截图")
            }
            Image(uiImage: frame)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .frame(maxHeight: 320)
            HStack(spacing: 12) {
                ShareLink(item: Image(uiImage: frame),
                          preview: SharePreview("视频画面", image: Image(uiImage: frame))) {
                    Label("分享", systemImage: "square.and.arrow.up")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .background(Capsule().fill(Color.white))
                }
                Button {
                    UIImageWriteToSavedPhotosAlbum(frame, nil, nil, nil)
                } label: {
                    Label("保存到相册", systemImage: "square.and.arrow.down")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20).padding(.vertical, 10)
                        .background(Capsule().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.92).ignoresSafeArea())
    }
}
