import SwiftUI

/// 评论页（YTM 的 comment sheet）：从 actionRow 的评论 chip 打开，
/// x/v2/reply/main cursor 翻页热门序拉取。加载失败显示可重试的错误
/// 行——评论是增强不是依赖，网络在 CI 上偶发 WAF 挑战（详情卡先例），
/// 失败不得把 sheet 变成白屏。
struct CommentsView: View {
    let bvid: String
    @Environment(\.dismiss) private var dismiss
    @State private var comments: [BiliComment] = []
    @State private var nextCursor: Int?
    @State private var isEnd = false
    @State private var allCount = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var sortMode = CommentSort.hot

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
            Group {
                if comments.isEmpty {
                    emptyState
                } else {
                    listState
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
        .task { await load(.first) }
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

    private var listState: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                sortChips
                ForEach(comments) { comment in
                    CommentRow(bvid: bvid, comment: comment)
                        .padding(.horizontal, PlayerStyle.sidePadding)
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
            Spacer()
        }
        .padding(.horizontal, PlayerStyle.sidePadding)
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
                comments = page.comments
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

    /// 翻页加载。first 复位全部状态；more 追加。失败时保留已加载内容
    /// （more 在列表底部换错误行，first 在空态换重试按钮），错误文案
    /// 打 stdout 留证据，与 SEARCH/VIEW/COMMENTS 客户端行同一裁决链。
    /// smoke 种子行：免网络给点赞面铺两行——一行未赞（点出未登录
    /// hint），一行 action=1 已赞初始态（实心 + 计数不重复加）。
    private static func smokeSeedComments() -> [BiliComment] {
        [
            BiliComment(id: "smoke-rpid-1", uname: "SmokeSeeder", avatarURL: nil, message: "烟测种子评论 · 未赞行", like: 12, action: 0, nestedCount: 0, nested: [], timeText: "3天前"),
            BiliComment(id: "smoke-rpid-2", uname: "SmokeSeeder2", avatarURL: nil, message: "烟测种子评论 · 已赞行", like: 34, action: 1, nestedCount: 0, nested: [], timeText: "1小时前"),
        ]
    }

    private func load(_ stage: FetchStage) async {
        // smoke 种子行（harness override）：CI 无登录拉不到评论，翻开
        // 种子开关就走本地行，点赞面的未登录 hint 才有落点。
        if TestHarness.harnessCommentsSeeded && stage == .first {
            comments = Self.smokeSeedComments()
            nextCursor = nil
            isEnd = true
            allCount = comments.count
            return
        }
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
                comments = page.comments
            } else {
                comments += page.comments
            }
            nextCursor = page.nextCursor
            isEnd = page.isEnd
            allCount = page.allCount
            // 自动翻页死循环护栏：空页但游标未收尾时按到底处理，
            // 否则 footer 复现即再触发，无评论的视频会狂打接口。
            if comments.isEmpty && !isEnd { isEnd = true }
            print("COMMENTS loaded \(page.comments.count) rows cursor=\(cursor) all=\(page.allCount) end=\(isEnd)"); fflush(stdout)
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

    init(bvid: String, comment: BiliComment) {
        self.bvid = bvid
        self.comment = comment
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
                Spacer(minLength: 0)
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
            Text(comment.message)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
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
        // smoke 车道的点赞触发器：可见行把点赞动作挂进 TestHarness，
        // probe 现场调用（真机无人挂载，覆盖写入无害）。
        .onAppear { TestHarness.commentLikeTrigger = { toggleLike() } }
        .onDisappear { TestHarness.commentLikeTrigger = nil }
    }

    /// feat 101 点赞/取消。未登录（SESSDATA 或 bili_jct 缺一）直接行内
    /// hint 不发网络；已登录乐观翻转，接口失败回退并给出行内原因。
    private func toggleLike() {
        guard BiliSessdataKey.value() != nil, BiliJctKey.value() != nil else {
            hintText = "登录后才可点赞 · 缓存设置粘贴 SESSDATA 与 bili_jct"
            // smoke 车道的单次回报（probe 挂 continuation 接住，真机为 nil）。
            TestHarness.commentLikeReport?("not-logged-in hint")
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
                    ? "登录已失效 · 重新粘贴 SESSDATA 与 bili_jct"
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
                Text(reply.message)
                    .font(.caption)
                    .foregroundStyle(Color.primary)
            }
        }
        .padding(.leading, 32)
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
                Button("重试") { Task { await ensureThread() } }
                    .font(.caption2)
                    .buttonStyle(.bordered)
            }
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
            let page = try await BiliDirectClient.shared.thread(bvid: bvid, rpid: comment.id)
            thread = page.comments
            print("THREAD loaded \(page.comments.count) rows root=\(comment.id) count=\(page.count)"); fflush(stdout)
        } catch {
            threadFailed = true
            print("THREAD load fail root=\(comment.id): \(error)"); fflush(stdout)
        }
    }
}
