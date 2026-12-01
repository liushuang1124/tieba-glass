import SwiftUI
import TiebaKit
import UIKit

enum TiebaTheme {
    static let accent = Color(red: 0.13, green: 0.62, blue: 0.98)
    static let cardRadius: CGFloat = 22
    static let pagePadding: CGFloat = 16
    static let gridSpacing: CGFloat = 5
}

/// 系统分组背景：浅色模式浅灰、深色模式纯黑，白色卡片才会浮出来。
struct TiebaBackdrop: View {
    var body: some View {
        Color(uiColor: .systemGroupedBackground)
            .ignoresSafeArea()
    }
}

extension View {
    /// 顶栏完全透明：不加底色、不加模糊、不加遮罩。
    /// iOS 26 默认还会给滚动视图套一层 scroll edge effect，
    /// 必须显式 hidden，否则看起来永远像盖了一层。
    func tiebaTopBlur() -> some View {
        self
            .toolbarBackground(.hidden, for: .navigationBar)
            .scrollEdgeEffectHidden(true, for: .top)
    }

    /// 标准玻璃卡片：内边距 + 连续圆角。
    func glassCard(radius: CGFloat = TiebaTheme.cardRadius) -> some View {
        padding(14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// 小胶囊（标签、分类）。
    func glassPill() -> some View {
        padding(.horizontal, 13)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: Capsule())
    }
}

/// 顶部一点点渐变：用页面同色从实到透明，
/// 内容滚到顶部时淡入背景，不是黑色/白色遮罩。
struct TopFade: View {
    var height: CGFloat = 100

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: base.opacity(1.0), location: 0),
                .init(color: base.opacity(0.92), location: 0.35),
                .init(color: base.opacity(0.55), location: 0.7),
                .init(color: base.opacity(0.0), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: height)
        .allowsHitTesting(false)
    }

    private var base: Color {
        Color(uiColor: .systemGroupedBackground)
    }
}

struct AvatarView: View {
    let portrait: String?
    var size: CGFloat = 34

    var body: some View {
        CachedAsyncImage(
            url: TiebaURL.avatar(portrait),
            targetSize: CGSize(width: size, height: size)
        ) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Circle()
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: "person.fill")
                            .font(.system(size: size * 0.42))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}
