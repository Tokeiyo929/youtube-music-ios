import SwiftUI

struct LibraryView: View {
    @Environment(MusicPlayerModel.self) private var player

    var body: some View {
        NavigationStack {
            List {
                entry("收藏", icon: "star.fill", color: .orange, sheet: .favorites)
                entry("点赞", icon: "hand.thumbsup.fill", color: .pink, sheet: .liked)
                entry("历史", icon: "clock.fill", color: .blue, sheet: .history)
                entry("统计", icon: "chart.bar.fill", color: .purple, sheet: .stats)
                entry("缓存", icon: "arrow.down.circle.fill", color: .teal, sheet: .cache)
            }
            .navigationTitle("曲库")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func entry(_ title: String, icon: String, color: Color, sheet: PlayerSheet) -> some View {
        Button { player.presentedSheet = sheet } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                    .frame(width: 24)
                Text(title)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 排序 pills 的单颗胶囊 (feat 248/249 两页同型): nil 候选显示「默认」,
/// 选中态 accent 实底白字。抽 struct 把 label 修饰链整体移出使用点 body
/// 的推断预算——49830373977 两处残崖 (拆 var+锚点常量仍超) 的终局解。
struct LibrarySortPill: View {
    let candidate: PlaybackState.LibrarySort?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(candidate.map { $0.label } ?? "默认")
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(isSelected
                                ? AnyShapeStyle(Color.accentColor)
                                : AnyShapeStyle(.quaternary),
                            in: Capsule())
        }
    }
}
