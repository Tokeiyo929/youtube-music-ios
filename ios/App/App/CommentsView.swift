import SwiftUI

/// 评论页（YTM 的 comment sheet）：从 actionRow 的评论 chip 打开，
/// x/v2/reply/main cursor 翻页热门序拉取。加载失败显示可重试的错误
/// 行——评论是增强不是依赖，网络在 CI 上偶发 WAF 挑战（详情卡先例），
/// 失败不得把 sheet 变成白屏。
struct CommentsView: View {
    let bvid: String
    // feat 187 时间戳点击跳转:评论正文里的 m:ss 可点——sheet 先收起,
    // 再由呈现侧(唯一调用点 MusicHomeView)对 player.seek。真机有值,
    // 其他呈现语境 nil 安全。
    var onSeekStamp: ((Int) -> Void)?
    // feat 192 收藏评论: favorites 页签支持。favorites 是 model 镜像快照
    // (上游=MusicPlayerModel.favoriteComments), onToggleFavorite 翻一条;
    // 全部带默认值, 其他呈现语境零改动。
    #if DEBUG
    @Environment(MusicPlayerModel.self) private var player
    #endif
    var favorites: [FavoriteComment] = []
    var onToggleFavorite: ((BiliComment) -> Void)? = nil
    // feat 193 举报评论: 挑理由上抛(呈现侧对 BiliDirect.reportComment),
    // 返回三态人话文案落 sheet 级回执。全部带默认值, 其他呈现语境零改动。
    var onReport: ((BiliComment, CommentReportReason) async -> String)? = nil
    // feat 333 删除自己的评论: mid 取回闭包(呈现侧走 client 会话缓存,
    // 命中零网络)+删除上抛(呈现侧对 BiliDirect.deleteReply, 成功返回空
    // 串=行面回执, 拒单返回人话落回执行)。行菜单只对 comment.mid==
    // loginMid 的行出「删除」项; mid 取不到(未登录/风控)不判定。
    var onLoadLoginMid: (() async -> UInt64?)? = nil
    var onDelete: ((BiliComment) async -> String)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var comments: [BiliComment] = []
    // feat 194 置顶评论：首页 top 节解出的 UP 主置顶行，渲染在列表头
    // 带「置顶」徽标；翻页与失败不触碰（置顶是页面级属性不是流内容）。
    @State private var pinnedComment: BiliComment?
    @State private var nextCursor: Int?
    @State private var isEnd = false
    @State private var allCount = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var sortMode = CommentSort.hot
    @State private var showFavorites = false

    // feat 103 评论发表：草稿、回复目标与发送流转收在 sheet 级（输入栏
    // 是全 sheet 单例，行级状态教训只适用于列表行自己的展开/点赞态）。
    @State private var draft = ""
    @State private var replyTarget: ReplyTarget?
    @State private var isPosting = false
    @State private var postHint: String?

    // feat 193 举报: confirmDialog 的目标行与提交后的人话回执。
    @State private var reportTarget: BiliComment?
    @State private var reportNotice: String?
    // feat 333 自评删除: 登录 mid(自评判据)、confirmDialog 目标行。
    @State private var loginMid: UInt64?
    @State private var deleteTarget: BiliComment?

    // feat 195 头像直达空间页：行上报被点的评论，knownMID 用 member.mid
    // （缺失走名字解析兜底）。NavigationStack 是 sheet 自带宿主。
    @State private var spaceAuthor: BiliComment?
    // feat 196: 正文 @提及 点击推入被 @ 者空间页（与 195 头像块同族，
    // 独立 item 类型各挂一个 navigationDestination）。
    @State private var spaceMention: BiliMention?
    // feat 197 收藏页签本地排序（UI 态;纯函数=FavoriteCommentSort.sorted,
    // collected=落盘序即最近收藏在前,liked=快照点赞数降序）。
    @State private var favoriteSort: FavoriteCommentSort = .collected

    /// 回复目标：root=根评论 rpid，parent=直接回复的 rpid（行内回复
    /// 两值同根）。name 只用于占位文案。
    struct ReplyTarget: Equatable {
        let root: Int64
        let parent: Int64
        let name: String
    }

    private enum FetchStage { case first, more }

    /// mode=3 热门序（端点缺省）、mode=2 时间序（2026-12-05 探针：
    /// mode=2 首页 ctime 严格降序，两模式免签可达）。
    private enum CommentSort: Int, CaseIterable {
        case hot = 3
        case newest = 2

        var label: String {
            switch self {
            case .hot: return "热门优先"
            case .newest: return "最新优先"
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Group {
                    if showFavorites {
                        favoritesState
                    } else if comments.isEmpty && pinnedComment == nil {
                        // feat 194：唯一的评论是置顶行时列表空但置顶面仍在。
                        emptyState
                    } else {
                        listState
                    }
                }
                // feat 195 头像块点击推入 UP 主空间页（同 159 合集详情页家族）。
                .navigationDestination(item: $spaceAuthor) { author in
                    SpaceVideosView(artistName: author.uname, knownMID: author.mid)
                }
                // feat 196 正文 @提及 点击同门：mid 缺失走名字解析兜底。
                .navigationDestination(item: $spaceMention) { mention in
                    SpaceVideosView(artistName: mention.uname, knownMID: mention.mid)
                }
                // feat 103 发表/回复输入栏常驻底部；空态也有落点（没有
                // 评论的场景恰恰最想发第一条）。收藏页签没有发表面, 输入
                // 栏随页签收起。
                if !showFavorites {
                    inputBar
                }
                // feat 193 举报回执：sheet 级一行，三态文案（已提交/
                // 未登录/未成功），6 秒后自动清。
                if let notice = reportNotice {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 6)
                }
            }
            .navigationTitle("评论")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .appColorScheme()
        // feat 193 举报理由 confirmDialog：presenting 形式拿住目标行，
        // 理由项直排 CommentReportReason.allCases。
        .confirmationDialog("举报这条评论？", isPresented: Binding(
            get: { reportTarget != nil },
            set: { if !$0 { reportTarget = nil } }
        ), titleVisibility: .visible, presenting: reportTarget) { target in
            ForEach(CommentReportReason.allCases, id: \.label) { reason in
                Button(reason.label) {
                    Task { await submitReport(target, reason: reason) }
                }
            }
            Button("取消", role: .cancel) {}
        }
        // feat 333 自评删除 confirmDialog：破坏性动作单键确认，成功
        // 行面即回执、拒单落 sheet 级回执行。
        .confirmationDialog("删除这条评论？", isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        ), titleVisibility: .visible, presenting: deleteTarget) { target in
            Button("删除评论", role: .destructive) {
                Task { await submitDelete(target) }
            }
            Button("取消", role: .cancel) {}
        }
        .task {
            #if DEBUG
            showFavorites = player.harnessCommentsFavoritesMode
            #endif
            if let provider = onLoadLoginMid {
                loginMid = await provider()
            }
            #if DEBUG
            if let seededMid = player.harnessCommentsLoginMid {
                loginMid = seededMid
            }
            #endif
            await load(.first)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            if isLoading && comments.isEmpty {
                ProgressView().tint(Color.primary)
            } else if let message = errorMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                    .multilineTextAlignment(.center)
                Button("重试") { Task { await load(.first) } }
                    .buttonStyle(.borderedProminent)
            } else {
                Image(systemName: "bubble.left")
                    .font(.title2)
                    .foregroundStyle(Color.secondary)
                Text("还没有评论")
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// feat 103 发表/回复输入栏。回复模式显示目标行与取消钮；提示行
    /// 承载发送成败的确定文案（含未登录指引，同 101 行内 hint 风格）。
    private var inputBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let target = replyTarget {
                HStack(spacing: 6) {
                    Text("回复 @\(target.name)")
                        .font(.caption2)
                        .foregroundStyle(Color.secondary)
                    Button {
                        replyTarget = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(Color.secondary)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(.horizontal, PlayerStyle.sidePadding)
            }
            if let hint = postHint {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
                    .padding(.horizontal, PlayerStyle.sidePadding)
            }
            HStack(spacing: 10) {
                TextField(replyTarget.map { "回复 @\($0.name)：" } ?? "发条友善的评论", text: $draft, axis: .vertical)
                    #if DEBUG
                    .onAppear { TestHarness.commentPostTrigger = { fireProbeSend() } }
                    .onDisappear { TestHarness.commentPostTrigger = nil }
                    .onAppear { TestHarness.commentDeleteTrigger = { fireProbeDelete() } }
                    .onDisappear { TestHarness.commentDeleteTrigger = nil }
                    #endif
                    .font(.subheadline)
                    .lineLimit(1...4)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(uiColor: .quaternarySystemFill), in: RoundedRectangle(cornerRadius: 14))
                Button {
                    Task { await send() }
                } label: {
                    Text(isPosting ? "发送中" : "发送")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CommentPost.isSendable(draft) && !isPosting ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
                .disabled(!CommentPost.isSendable(draft) || isPosting)
            }
            .padding(.horizontal, PlayerStyle.sidePadding)
            .padding(.bottom, 8)
        }
    }

    /// 行内回复入口把目标折成 ReplyTarget；非数字 rpid（smoke 种子行、
    /// 服务端新形态）给确定提示不进回复态。
    private func setReplyTarget(from comment: BiliComment) {
        guard let rpid = Int64(comment.id) else {
            postHint = "该行不是可回复的评论"
            return
        }
        replyTarget = ReplyTarget(root: rpid, parent: rpid, name: comment.uname)
    }

    /// feat 187 时间戳点击：sheet 先收起再跳——seek 语义全在呈现侧，
    /// 评论 sheet 只负责让位（B站原生行为：评论区点时间戳回播放页
    /// 跳转，跳完人正看着播放器）。
    private func seekStamp(_ seconds: Int) {
        dismiss()
        onSeekStamp?(seconds)
    }

    /// feat 103 发送：主楼或楼中楼按 replyTarget 分流。成败均给确定
    /// 形态的输入栏文案（未登录/风控拒绝不吞错），成功后重拉首页把
    /// 新评论从服务端带回来——发送回执只有 code，没有可乐观回填的
    /// 评论体。
    private func send() async {
        guard CommentPost.isSendable(draft), !isPosting else { return }
        isPosting = true
        defer { isPosting = false }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let currentTarget = replyTarget
        let outcome: BiliLikeOutcome
        do {
            if let target = currentTarget {
                outcome = try await BiliDirectClient.shared.postReply(bvid: bvid, root: target.root, parent: target.parent, text: text)
            } else {
                outcome = try await BiliDirectClient.shared.postComment(bvid: bvid, text: text)
            }
        } catch {
            outcome = .rejected
        }
        switch outcome {
        case .ok:
            draft = ""
            postHint = currentTarget != nil ? "回复已发送" : "评论已发送"
            replyTarget = nil
            await load(.first)
            #if DEBUG
            TestHarness.commentPostReport?("sent")
            #endif
        case .notLoggedIn:
            postHint = PlaybackState.biliLoginHint
            #if DEBUG
            // smoke 车道的单次回报（probe 挂 continuation 接住，真机为 nil）。
            TestHarness.commentPostReport?("not-logged-in hint")
            #endif
        case .rejected:
            postHint = "发送被拒绝（风控或服务端），稍后再试"
            #if DEBUG
            TestHarness.commentPostReport?("rejected")
            #endif
        }
    }

    #if DEBUG
    /// smoke 车道的发送触发器：probe 预填草稿走真发送路径（CI 无
    /// SESSDATA，send 的未登录分支给确定文案并单次回报；真机无人挂载，
    /// 覆盖写入无害）。
    private func fireProbeSend() {
        draft = "smoke probe draft"
        Task { await send() }
    }

    /// smoke 车道的删除触发器：probe 种 loginMid 命中种子行后经此直取
    /// 首条 own 行走真提交路径（CI 无 SESSDATA，deleteComment 的未登录
    /// 分支给确定回执并单次回报，行不摘除；真机无人挂载，覆盖写入无害）。
    private func fireProbeDelete() {
        guard let mid = loginMid else { return }
        var target: BiliComment? = comments.first { $0.mid == mid }
        if target == nil, let pinned = pinnedComment, pinned.mid == mid {
            target = pinned
        }
        guard let target else { return }
        Task { await submitDelete(target) }
    }
    #endif

    /// feat 193 举报提交：闭包上抛拿三态文案落 sheet 级回执，6 秒自动
    /// 清。fire-and-forget——举报没有本地状态镜像可回退。
    private func submitReport(_ target: BiliComment, reason: CommentReportReason) async {
        guard let onReport else { return }
        reportTarget = nil
        showNotice(await onReport(target, reason))
    }

    /// sheet 级回执行落字 + 6 秒自动清（同文案命中才清, 新回执可续命）。
    private func showNotice(_ notice: String) {
        reportNotice = notice
        Task {
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            if reportNotice == notice { reportNotice = nil }
        }
    }

    /// feat 333 自评判定：mid 双方都取到才比, 拿不到一律当非自评
    /// （删除菜单不出, 宁缺勿误删）。
    private func isOwn(_ comment: BiliComment) -> Bool {
        guard let mid = loginMid, let ownerMid = comment.mid else { return false }
        return ownerMid == mid
    }

    /// feat 333 删除提交：成功即本地移除行（远端 truth + 行面回执），
    /// 置顶行命中一并摘徽标块；拒单留行落回执行。
    private func submitDelete(_ target: BiliComment) async {
        guard let onDelete else { return }
        deleteTarget = nil
        let notice = await onDelete(target)
        #if DEBUG
        // smoke 车道单次回报 (probe 挂 continuation 接住, 真机为 nil)。
        TestHarness.commentDeleteReport?(notice.isEmpty ? "deleted" : notice)
        #endif
        if notice.isEmpty {
            comments.removeAll { $0.id == target.id }
            if pinnedComment?.id == target.id { pinnedComment = nil }
        } else {
            showNotice(notice)
        }
    }

    private var listState: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                sortChips
                // feat 194 置顶行：列表头单独呈现 + 徽标，评论体走同一
                // CommentRow（时间戳/表情/带图/点赞/回复全继承）。置顶行
                // 已从列表里按 rpid 去掉，不会双渲染。
                if let pin = pinnedComment {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 4) {
                            Image(systemName: "pin.fill")
                            Text("置顶")
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                        CommentRow(bvid: bvid, comment: pin, onReply: { target in
                            setReplyTarget(from: target)
                        }, onSeekStamp: seekStamp, onOpenSpace: { spaceAuthor = $0 }, onOpenMention: { spaceMention = $0 })
                        Divider().opacity(0.4)
                    }
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .contextMenu {
                        Button {
                            onToggleFavorite?(pin)
                        } label: {
                            Label(isFavorited(pin.id) ? "取消收藏" : "收藏评论",
                                  systemImage: isFavorited(pin.id) ? "bookmark.fill" : "bookmark")
                        }
                        Button {
                            reportTarget = pin
                        } label: {
                            Label("举报", systemImage: "exclamationmark.bubble")
                        }
                        // feat 333 自评删除：菜单项只在判得自评时出现。
                        if isOwn(pin) {
                            Button(role: .destructive) {
                                deleteTarget = pin
                            } label: {
                                Label("删除评论", systemImage: "trash")
                            }
                        }
                    }
                }
                ForEach(comments) { comment in
                    CommentRow(bvid: bvid, comment: comment, onReply: { target in
                        setReplyTarget(from: target)
                    }, onSeekStamp: seekStamp, onOpenSpace: { spaceAuthor = $0 }, onOpenMention: { spaceMention = $0 })
                        .padding(.horizontal, PlayerStyle.sidePadding)
                        .contextMenu {
                            Button {
                                onToggleFavorite?(comment)
                            } label: {
                                Label(isFavorited(comment.id) ? "取消收藏" : "收藏评论",
                                      systemImage: isFavorited(comment.id) ? "bookmark.fill" : "bookmark")
                            }
                            // feat 193 举报：挑理由 confirmDialog 的入口。
                            Button {
                                reportTarget = comment
                            } label: {
                                Label("举报", systemImage: "exclamationmark.bubble")
                            }
                            // feat 333 自评删除：菜单项只在判得自评时出现。
                            if isOwn(comment) {
                                Button(role: .destructive) {
                                    deleteTarget = comment
                                } label: {
                                    Label("删除评论", systemImage: "trash")
                                }
                            }
                        }
                    if comment.id != comments.last?.id { Divider().opacity(0.4) }
                }
                footer
                    .padding(.horizontal, PlayerStyle.sidePadding)
                    .padding(.vertical, 12)
            }
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder private var footer: some View {
        if isEnd {
            Text("没有更多评论了 · 共 \(allCount) 条")
                .font(.caption)
                .foregroundStyle(Color.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
        } else if isLoading {
            HStack(spacing: 8) {
                ProgressView().tint(Color.primary)
                Text("加载中…")
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        } else if let message = errorMessage {
            VStack(spacing: 8) {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(Color.secondary)
                Button("重试") { Task { await load(.more) } }
                    .font(.caption)
                    .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        } else {
            // 滚动到底自动翻页（YouTube Music 的评论区没有手动按钮）：
            // footer 进入视口即触发下一页，保留可点的按钮兜底以防
            // onAppear 在 LazyVStack 里被跳过。
            Button("加载更多") { Task { await load(.more) } }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, alignment: .center)
                .onAppear { Task { await load(.more) } }
        }
    }

    /// 排序 chips（同 UP 投稿页 orderChips 的惯用法）：点选即重拉首页。
    /// 换序失败回退旧列表——排序切换不该把已有内容变成失败态。
    private var sortChips: some View {
        HStack(spacing: 8) {
            // feat 197: 收藏页签里服务端排序 chips 换成本地收藏排序——
            // 服务端模式对快照列表无意义,本地重排零网络腿。
            if showFavorites {
                ForEach(FavoriteCommentSort.allCases, id: \.self) { candidate in
                    Button {
                        favoriteSort = candidate
                    } label: {
                        Text(favoriteSortLabel(candidate))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(favoriteSort == candidate ? Color.primary : Color.secondary)
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(favoriteSort == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                            // Fixed size: squeezed CJK glyphs vanish.
                            .fixedSize()
                    }
                    #if DEBUG
                    // 尾窗触发器挂点赞数 chip（195/196 家族同构:视图注册
                    // 闭包,harness 调用即改 @State 触发重排）。命中时顺带
                    // 写视图侧 liked 序快照——probe 侧只能读 model 镜像
                    // (不随本地 @State 翻转), 排序证据必须从这里出站。
                    .onAppear {
                        TestHarness.commentFavoriteSortTrigger = {
                            favoriteSort = .liked
                            TestHarness.commentFavoriteSortViewOrder = FavoriteCommentSort.sorted(favorites, by: .liked).map { $0.rpid }.joined(separator: ",")
                        }
                    }
                    .onDisappear { TestHarness.commentFavoriteSortTrigger = nil }
                    #endif
                }
            } else {
                ForEach(CommentSort.allCases, id: \.self) { candidate in
                    Button {
                        switchSort(candidate)
                    } label: {
                        Text(candidate.label)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(sortMode == candidate ? Color.primary : Color.secondary)
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(sortMode == candidate ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                            // Fixed size: squeezed CJK glyphs vanish.
                            .fixedSize()
                    }
                }
            }
            // feat 192 收藏评论: 页签切换骑在排序 chip 行上（YTM 评论
            // sheet 同构的收藏入口）。chip 只放图标免 CJK 压缩字形坑。
            Button {
                showFavorites.toggle()
            } label: {
                Image(systemName: showFavorites ? "bookmark.fill" : "bookmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(showFavorites ? Color.primary : Color.secondary)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(showFavorites ? Color.primary.opacity(0.15) : Color(uiColor: .quaternarySystemFill), in: Capsule())
                    .fixedSize()
            }
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
    }

    /// feat 192 收藏的评论页签：rpid 快照行（收藏时刻的点赞数/头像），
    /// 重构 BiliComment 复用 CommentRow 的渲染面。回复与时间戳跳转在
    /// 页签不可用（评论可能来自别的视频），两个闭包缺省 nil；长按取
    /// 消收藏走同一 toggle。
    @ViewBuilder private var favoritesState: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                sortChips
                if favorites.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "bookmark")
                            .font(.title3)
                            .foregroundStyle(Color.secondary)
                        Text("还没有收藏的评论")
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 40)
                } else {
                    ForEach(FavoriteCommentSort.sorted(favorites, by: favoriteSort), id: \.rpid) { record in
                        CommentRow(bvid: record.bvid, comment: reconstructed(record))
                            .padding(.horizontal, PlayerStyle.sidePadding)
                            .contextMenu {
                                Button(role: .destructive) {
                                    onToggleFavorite?(reconstructed(record))
                                } label: {
                                    Label("取消收藏", systemImage: "bookmark.slash")
                                }
                                // feat 193 举报：收藏页签同构入口。
                                Button {
                                    reportTarget = reconstructed(record)
                                } label: {
                                    Label("举报", systemImage: "exclamationmark.bubble")
                                }
                            }
                    }
                }
            }
            .padding(.vertical, 8)
        }
    }

    /// feat 197 收藏排序 chip 文案（UI 域映射,与 CommentSort.label 同族;
    /// chip 只放短词防 CJK 压缩字形坑,fixedSize 已兜底）。
    private func favoriteSortLabel(_ mode: FavoriteCommentSort) -> String {
        switch mode {
        case .collected: return "收藏时间"
        case .liked: return "点赞数"
        }
    }

    /// favorites 快照 → CommentRow 的渲染态。avatarURL 落盘的是字符串,
    /// 重构时扁平化回 URL;坏串 flatMap 天然安全。
    private func reconstructed(_ record: FavoriteComment) -> BiliComment {
        BiliComment(id: record.rpid, uname: record.uname, avatarURL: record.avatarURL.flatMap(URL.init(string:)), message: record.message, like: record.like, action: record.action, nestedCount: 0, nested: [], timeText: record.timeText)
    }

    /// rpid → 收藏态（mirror 快照查找，行渲染态不另存副本）。
    private func isFavorited(_ rpid: String) -> Bool {
        favorites.contains { $0.rpid == rpid }
    }

    private func switchSort(_ candidate: CommentSort) {
        guard candidate != sortMode else { return }
        sortMode = candidate
        let previous = comments
        comments = []
        nextCursor = nil
        isEnd = false
        allCount = 0
        Task {
            isLoading = true
            errorMessage = nil
            defer { isLoading = false }
            do {
                let page = try await BiliDirectClient.shared.comments(bvid: bvid, cursor: 0, mode: candidate.rawValue)
                applyFirstPage(page)
                nextCursor = page.nextCursor
                isEnd = page.isEnd
                allCount = page.allCount
                if comments.isEmpty && !isEnd { isEnd = true }
                print("COMMENTS sort=\(candidate.rawValue) rows=\(page.comments.count) all=\(page.allCount) end=\(isEnd)"); fflush(stdout)
            } catch {
                comments = previous
                print("COMMENTS sort switch fail mode=\(candidate.rawValue): \(error)"); fflush(stdout)
            }
        }
    }

    #if DEBUG
    /// smoke 种子行：免网络给点赞面铺两行——一行未赞（点出未登录
    /// hint），一行 action=1 已赞初始态（实心 + 计数不重复加）。
    /// 收宽为 internal: 收藏评论 probe(feat 192)用同一份种子行经
    /// model.toggleFavoriteComment 写入 store, 收藏页签才能呈现同一批
    /// 内容。种子行不变。
    static func smokeSeedComments() -> [BiliComment] {
        [
            // feat 187:未赞行带时间戳——既有评论窗截图自然带出染色可点
            // 的 01:23(解析钉测在 core 车道,渲染面靠这张图目检)。
            // feat 190:尾巴挂 [doge]——真实小黄脸 URL(x/emote/package
            // 实测),评论窗截图目检表情图内嵌渲染;加载失败回退 token
            // 字面,两种形态都不破窗。
            BiliComment(id: "smoke-rpid-1", uname: "SmokeSeeder", avatarURL: nil, message: "烟测种子评论 · 未赞行 01:23 [doge]", like: 12, action: 0, nestedCount: 0, nested: [], timeText: "3天前", emotes: ["[doge]": "https://i0.hdslb.com/bfs/emote/3087d273a78ccaff4bb1e9972e2ba2a7583c9f11.png"], pictures: [BiliComment.ImageAttachment(url: "https://i0.hdslb.com/bfs/emote/3087d273a78ccaff4bb1e9972e2ba2a7583c9f11.png", width: 320, height: 240)], mid: 3),
            // feat 196:已赞行带 @提及——@SmokeSeeder 命中名单染蓝可点,
            // 尾巴 @不存在的人 未登记照字面纯文本,一窗双脸防误染契约。
            BiliComment(id: "smoke-rpid-2", uname: "SmokeSeeder2", avatarURL: nil, message: "烟测种子评论 · 已赞行 @SmokeSeeder @不存在的人", like: 34, action: 1, nestedCount: 0, nested: [], timeText: "1小时前", mid: 4, mentions: [BiliMention(uname: "SmokeSeeder", mid: 3)]),
        ]
    }
    #endif

    /// feat 194 首页落地：置顶行单列头位 + 从列表按 rpid 去重（B 站把
    /// 置顶行同时放进 replies，不去重会双渲染）。无置顶时列表原样。
    private func applyFirstPage(_ page: BiliCommentPage) {
        pinnedComment = page.pinned
        comments = page.mergedComments()
    }

    private func load(_ stage: FetchStage) async {
        #if DEBUG
        // smoke 种子行（harness override）：CI 无登录拉不到评论，翻开
        // 种子开关就走本地行，点赞面的未登录 hint 才有落点。
        if TestHarness.harnessCommentsSeeded && stage == .first {
            // feat 194 种子：首行走置顶面——未赞行单列头位带徽标，已赞
            // 行留在列表，两张脸同窗可见。
            let seeds = Self.smokeSeedComments()
            pinnedComment = seeds.first
            var list = Array(seeds.dropFirst())
            // feat 198 侧门：楼中楼分页楼主行插普通列表首行（置顶位留给
            // 194 种子），行内分页/双触发器只在此行武装。
            if let root = TestHarness.replyThreadRootRow {
                list.insert(root, at: 0)
            }
            comments = list
            nextCursor = nil
            isEnd = true
            allCount = seeds.count
            return
        }
        #endif
        guard !isLoading else { return }
        let cursor: Int
        if stage == .first {
            cursor = 0
        } else {
            guard let next = nextCursor, !isEnd else { return }
            cursor = next
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let page = try await BiliDirectClient.shared.comments(bvid: bvid, cursor: cursor, mode: sortMode.rawValue)
            if stage == .first {
                applyFirstPage(page)
            } else {
                comments += page.comments
            }
            nextCursor = page.nextCursor
            isEnd = page.isEnd
            allCount = page.allCount
            // 自动翻页死循环护栏：空页但游标未收尾时按到底处理，
            // 否则 footer 复现即再触发，无评论的视频会狂打接口。
            if comments.isEmpty && !isEnd { isEnd = true }
            print("COMMENTS loaded \(page.comments.count) rows cursor=\(cursor) all=\(page.allCount) end=\(isEnd) pin=\(page.pinned != nil)"); fflush(stdout)
        } catch {
            errorMessage = "评论加载失败，检查网络后重试"
            print("COMMENTS load fail stage=\(stage) cursor=\(cursor): \(error)"); fflush(stdout)
        }
    }
}

/// 评论列表的一行：主楼 + 可展开的楼中楼。展开状态收在行 struct 的
/// 本地 @State（队列 sheet 的教训：行级状态别往父视图搬）。首次展开时
/// 若 rcount 超过 reply/main 内联的预览数（B 站固定最多 2 条），补拉
/// x/v2/reply/reply 的全量线程，失败则保留预览并给重试按钮。
struct CommentRow: View {
    let bvid: String
    let comment: BiliComment
    // feat 103 回复入口：行只上报被点的那条，目标折算收在父级输入栏。
    private let onReply: ((BiliComment) -> Void)?
    // feat 187 时间戳点击:正文 m:ss 染色可点,行上报秒数,sheet 收起
    // 与 seek 由父级 seekStamp 串好。
    private let onSeekStamp: ((Int) -> Void)?
    // feat 195 头像块点击：整块（头像+名字+时间）可点，行上抛被点的
    // 评论，父级推入 UP 主空间页。
    private let onOpenSpace: ((BiliComment) -> Void)?
    // feat 196 正文 @提及 点击：行上抛被 @ 者档案，父级同门推空间页。
    private let onOpenMention: ((BiliMention) -> Void)?
    @State private var isExpanded = false
    @State private var thread: [BiliComment]?
    @State private var threadFailed = false
    @State private var isLoadingThread = false
    // feat 101 点赞态：初始值来自服务端 action 字段，交互后乐观更新，
    // 接口失败回退。@State 不能引用成员属性，用显式 init 注入初始值。
    @State private var liked = false
    @State private var likeCount = 0
    @State private var hintText: String?
    @State private var isLikingInFlight = false
    // feat 191 点开大图：本行选中的附件，sheet(item:) 呈现。
    @State private var previewPic: BiliComment.ImageAttachment?
    // feat 198 分页：服务端回执的总行数（注入腿=楼主行 nestedCount），
    // 加载更多药丸按 ThreadPagePlan 门语义显隐。
    @State private var threadTotal = 0

    init(bvid: String, comment: BiliComment, onReply: ((BiliComment) -> Void)? = nil, onSeekStamp: ((Int) -> Void)? = nil, onOpenSpace: ((BiliComment) -> Void)? = nil, onOpenMention: ((BiliMention) -> Void)? = nil) {
        self.bvid = bvid
        self.comment = comment
        self.onReply = onReply
        self.onSeekStamp = onSeekStamp
        self.onOpenSpace = onOpenSpace
        self.onOpenMention = onOpenMention
        _liked = State(initialValue: comment.action == 1)
        _likeCount = State(initialValue: comment.like)
    }

    /// 展开后展示的行：全量线程优先，否则用内联预览。
    private var visibleReplies: [BiliComment] {
        if let thread = thread { return thread }
        return comment.nested
    }

    /// rcount 超过内联预览数才需要补拉全量线程。
    private var needsThreadFetch: Bool {
        comment.nested.count < comment.nestedCount
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                // feat 195 头像块直达空间页：avatar+uname+time 整块可点。
                Button {
                    onOpenSpace?(comment)
                } label: {
                    HStack(spacing: 10) {
                        AsyncImage(url: comment.avatarURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Circle().fill(Color.primary.opacity(0.12))
                        }
                        .frame(width: 32, height: 32)
                        .clipShape(Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(comment.uname)
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                                .lineLimit(1)
                            Text(comment.timeText)
                                .font(.caption2)
                                .foregroundStyle(Color(uiColor: .tertiaryLabel))
                        }
                    }
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                Button {
                    onReply?(comment)
                } label: {
                    Image(systemName: "arrowshape.turn.up.left")
                        .font(.caption2)
                        .foregroundStyle(Color.secondary)
                }
                .buttonStyle(.plain)
                .padding(.trailing, 10)
                Button {
                    toggleLike()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: liked ? "hand.thumbsup.fill" : "hand.thumbsup")
                        Text(CommentLike.countText(isLiked: liked, initialLiked: comment.action == 1, count: comment.like))
                    }
                    .font(.caption2)
                    .foregroundStyle(liked ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
            }
            messageBody(comment.message, emotes: comment.emotes, pictures: comment.pictures, mentions: comment.mentions ?? [], font: .subheadline)
            if let hintText = hintText {
                Text(hintText)
                    .font(.caption2)
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
            }
            if comment.nestedCount > 0 {
                if isExpanded {
                    ForEach(visibleReplies) { reply in
                        replyBody(reply)
                    }
                    threadFooter
                } else {
                    Button {
                        toggle()
                    } label: {
                        Label("\(comment.nestedCount) 条回复", systemImage: "arrowshape.turn.up.left")
                    }
                    .buttonStyle(.plain)
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
                }
            }
        }
        #if DEBUG
        // smoke 车道的点赞触发器：可见行把点赞动作挂进 TestHarness，
        // probe 现场调用（真机无人挂载，覆盖写入无害）。
        .onAppear {
            TestHarness.commentLikeTrigger = { toggleLike() }
            // feat 195 同构：头像块点击触发器，probe 现场推空间页。
            TestHarness.commentSpaceTrigger = { onOpenSpace?(comment) }
            // feat 196 同构：@提及段点击触发器（种子行首个命中段）。
            TestHarness.commentMentionTrigger = {
                if let hit = comment.mentions?.first {
                    onOpenMention?(hit)
                }
            }
            // feat 198 同构：楼中楼分页双触发器只在烟测楼主行武装。
            // 展开触发器幂等（已展开不再折叠，probe 可重入）；加载更多
            // 仅展开态生效，折叠态调用落回首拉补页。
            if TestHarness.replyThreadRootRow?.id == comment.id {
                TestHarness.replyThreadExpandTrigger = { if !isExpanded { toggle() } }
                TestHarness.replyThreadMoreTrigger = { Task { await loadMoreThread() } }
            }
        }
        .onDisappear {
            TestHarness.commentLikeTrigger = nil
            TestHarness.commentSpaceTrigger = nil
            TestHarness.commentMentionTrigger = nil
            if TestHarness.replyThreadRootRow?.id == comment.id {
                TestHarness.replyThreadExpandTrigger = nil
                TestHarness.replyThreadMoreTrigger = nil
            }
        }
        #endif
    }

    /// feat 101 点赞/取消。未登录（SESSDATA 或 bili_jct 缺一）直接行内
    /// hint 不发网络；已登录乐观翻转，接口失败回退并给出行内原因。
    private func toggleLike() {
        guard BiliSessdataKey.value() != nil, BiliJctKey.value() != nil else {
            hintText = PlaybackState.biliLoginHint
            #if DEBUG
            // smoke 车道的单次回报（probe 挂 continuation 接住，真机为 nil）。
            TestHarness.commentLikeReport?("not-logged-in hint")
            #endif
            return
        }
        guard !isLikingInFlight else { return }
        let wasLiked = liked
        liked.toggle()
        isLikingInFlight = true
        let bvid = self.bvid
        let rpid = comment.id
        Task {
            let outcome: BiliLikeOutcome
            do {
                outcome = try await BiliDirectClient.shared.likeComment(bvid: bvid, rpid: rpid, like: liked)
            } catch {
                outcome = .rejected
            }
            if outcome != .ok {
                liked = wasLiked
                hintText = outcome == .notLoggedIn
                    ? PlaybackState.biliLoginHint
                    : "点赞失败 · 稍后再试"
            }
            isLikingInFlight = false
        }
    }

    /// 内联楼中楼行：缩进、小头像、名字与正文同行（B 站网页风格）。
    private func replyBody(_ reply: BiliComment) -> some View {
        HStack(alignment: .top, spacing: 8) {
            AsyncImage(url: reply.avatarURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Circle().fill(Color.primary.opacity(0.12))
            }
            .frame(width: 20, height: 20)
            .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(reply.uname)
                        .font(.caption2)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                    Text(reply.timeText)
                        .font(.caption2)
                        .foregroundStyle(Color(uiColor: .tertiaryLabel))
                    Spacer(minLength: 0)
                    HStack(spacing: 3) {
                        Image(systemName: "hand.thumbsup")
                        Text(String(reply.like))
                    }
                    .font(.caption2)
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
                }
                messageBody(reply.message, emotes: reply.emotes, pictures: reply.pictures, mentions: reply.mentions ?? [], font: .caption)
            }
        }
        .padding(.leading, 32)
    }

    /// feat 187 评论正文渲染：多行按行拆段（commentSegments），时间戳
    /// 片段染色可点——语义与简介行（feat 145 descLineView）同族，只是
    /// 字体按主楼/楼中楼传入，点击走 onSeekStamp 由 sheet 收起后跳转。
    /// feat 190 再叠一层表情：非时间戳段进 emoteSplit，token 段渲染成
    /// 网络表情图（加载失败回退 token 字面），无 emotes 表恒走纯文本。
    /// feat 191 再叠附件：pictures 缺省 nil 纯文字行零破,有图在正文
    /// 尾部挂缩略行。
    @ViewBuilder private func messageBody(_ message: String, emotes: [String: String] = [:], pictures: [BiliComment.ImageAttachment]? = nil, mentions: [BiliMention] = [], font: Font) -> some View {
        ForEach(
            Array(BiliVideoDetail.commentSegments(message).enumerated()),
            id: \.offset
        ) { _, segments in
            HStack(spacing: 0) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    if segment.isStamp {
                        Button {
                            onSeekStamp?(segment.seconds)
                        } label: {
                            Text(segment.text)
                                .font(font.weight(.medium))
                                .foregroundStyle(Color.cyan)
                        }
                    } else {
                        ForEach(
                            Array(BiliComment.emoteSplit(segment.text, emotes: emotes).enumerated()),
                            id: \.offset
                        ) { _, span in
                            emoteSpanView(span, font: font, mentions: mentions)
                        }
                    }
                }
            }
        }
        if let pics = pictures, !pics.isEmpty {
            pictureRow(pics)
        }
    }

    /// feat 191 带图评论缩略行：横排附件缩略图（fit 折算原始宽高比,
    /// 宽高缺失回退方形）,点开 sheet 大图,点任意处关闭。
    private func pictureRow(_ pics: [BiliComment.ImageAttachment]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(pics) { pic in
                    if let remote = URL(string: pic.url) {
                        thumbPic(pic, url: remote)
                    }
                }
            }
        }
        .padding(.top, 4)
        .sheet(item: $previewPic) { pic in
            picPreview(pic)
        }
    }

    private func thumbPic(_ pic: BiliComment.ImageAttachment, url: URL) -> some View {
        let sz = BiliComment.ImageAttachment.fit(pic, maxSide: 120)
        return AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Color(uiColor: .tertiarySystemFill)
            }
        }
        .frame(width: sz.width, height: sz.height)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .onTapGesture { previewPic = pic }
    }

    private func picPreview(_ pic: BiliComment.ImageAttachment) -> some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 12) {
                if let remote = URL(string: pic.url) {
                    AsyncImage(url: remote) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFit()
                        } else if case .failure = phase {
                            Text("图片加载失败").foregroundStyle(Color.white)
                        } else {
                            ProgressView().tint(Color.white)
                        }
                    }
                }
                Text("点按任意处关闭")
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            .padding()
        }
        .onTapGesture { previewPic = nil }
    }

    /// 单个 emote 片段：有 URL 拉表情图（20pt 内嵌文本行），失败/无
    /// URL 回退 token 字面文本。纯文本尾巴再过一层 mentionSplit——
    /// 命中 members 名单的 @段 染色可点（feat 196，与时间戳同族
    /// cyan），未命中的 @照字面纯文本。
    @ViewBuilder private func emoteSpanView(_ span: BiliComment.EmoteSpan, font: Font, mentions: [BiliMention] = []) -> some View {
        if let url = span.emoteURL, let remote = URL(string: url) {
            AsyncImage(url: remote) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFit().frame(height: 20)
                } else if case .failure = phase {
                    Text(span.text).font(font).foregroundStyle(Color.primary)
                } else {
                    Color.clear.frame(height: 20)
                }
            }
        } else {
            ForEach(
                Array(BiliComment.mentionSplit(span.text, mentions: mentions).enumerated()),
                id: \.offset
            ) { _, row in
                if let uname = row.uname {
                    Button {
                        onOpenMention?(BiliMention(uname: uname, mid: row.mid))
                    } label: {
                        Text(row.text)
                            .font(font.weight(.medium))
                            .foregroundStyle(Color.cyan)
                    }
                } else {
                    Text(row.text)
                        .font(font)
                        .foregroundStyle(Color.primary)
                }
            }
        }
    }

    @ViewBuilder private var threadFooter: some View {
        if isLoadingThread {
            HStack(spacing: 6) {
                ProgressView().tint(Color.primary)
                Text("加载回复…")
            }
            .font(.caption2)
            .foregroundStyle(Color.secondary)
            .padding(.leading, 32)
        } else if threadFailed && needsThreadFetch {
            HStack(spacing: 8) {
                Text("回复加载失败")
                    .font(.caption2)
                    .foregroundStyle(Color.secondary)
                Button("重试") { Task { await retryThread() } }
                    .font(.caption2)
                    .buttonStyle(.bordered)
            }
            .padding(.leading, 32)
        } else if ThreadPagePlan.hasMore(loaded: visibleReplies.count, total: threadTotal) {
            // feat 198 加载更多：loaded 追平 total 收敛消失；pn 由已消
            // 费页数 ceil 折算，半页（25/40）不卡页码。
            Button {
                Task { await loadMoreThread() }
            } label: {
                Label("加载更多", systemImage: "arrowshape.turn.up.left")
            }
            .buttonStyle(.plain)
            .font(.caption2)
            .foregroundStyle(Color.secondary)
            .padding(.leading, 32)
        } else {
            Button {
                isExpanded = false
            } label: {
                Label("收起", systemImage: "arrowshape.turn.up.left.fill")
            }
            .buttonStyle(.plain)
            .font(.caption2)
            .foregroundStyle(Color.secondary)
            .padding(.leading, 32)
        }
    }

    /// 折叠/展开的同步状态翻转；需要全量线程时把补拉丢进 Task，
    /// Button action 里不能直接 await。
    private func toggle() {
        isExpanded.toggle()
        if isExpanded {
            Task { await ensureThread() }
        }
    }

    private func ensureThread() async {
        guard thread == nil, needsThreadFetch, !isLoadingThread else { return }
        isLoadingThread = true
        threadFailed = false
        defer { isLoadingThread = false }
        do {
            let page = try await loadThreadPage(pn: 1)
            thread = page.comments
            threadTotal = page.count
            #if DEBUG
            publishLoadedRows()
            #endif
            print("THREAD loaded \(page.comments.count) rows root=\(comment.id) count=\(page.count)"); fflush(stdout)
        } catch {
            threadFailed = true
            print("THREAD load fail root=\(comment.id): \(error)"); fflush(stdout)
        }
    }

    /// feat 198 加载更多：pn 按已消费页数 ceil 折算（半页不卡页码），
    /// 新页追加到线程尾部；追平 total 后药丸收敛消失。线程尚未展开时
    /// 落回首拉补页。
    private func loadMoreThread() async {
        guard !isLoadingThread else { return }
        guard thread != nil else {
            await ensureThread()
            return
        }
        isLoadingThread = true
        threadFailed = false
        defer { isLoadingThread = false }
        let pn = ThreadPagePlan.nextPage(loaded: thread?.count ?? 0)
        do {
            let page = try await loadThreadPage(pn: pn)
            thread = (thread ?? []) + page.comments
            threadTotal = page.count
            #if DEBUG
            publishLoadedRows()
            #endif
            print("THREAD more pn=\(pn) +\(page.comments.count) rows root=\(comment.id) loaded=\(thread?.count ?? 0)"); fflush(stdout)
        } catch {
            threadFailed = true
            print("THREAD load fail pn=\(pn) root=\(comment.id): \(error)"); fflush(stdout)
        }
    }

    private func loadThreadPage(pn: Int) async throws -> BiliThreadPage {
        #if DEBUG
        if TestHarness.replyThreadPageInject[comment.id] != nil {
            let rows = TestHarness.popReplyThreadPage(rpid: comment.id) ?? []
            return BiliThreadPage(comments: rows, count: comment.nestedCount)
        }
        #endif
        return try await BiliDirectClient.shared.thread(bvid: bvid, rpid: comment.id, pn: pn)
    }

    /// 失败重试统一口：首拉失败（线程为空）补拉页 1，加载更多失败
    /// （线程在位）补拉下一页。
    private func retryThread() async {
        if thread == nil {
            await ensureThread()
        } else {
            await loadMoreThread()
        }
    }

    #if DEBUG
    /// 198 出站证据：烟测楼主行已展示行数写给 harness（行级 @State
    /// probe 读不到，只走这条通道）。
    private func publishLoadedRows() {
        guard TestHarness.replyThreadRootRow?.id == comment.id else { return }
        TestHarness.replyThreadLoadedRows = visibleReplies.count
    }
    #endif
}
