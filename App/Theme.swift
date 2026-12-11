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
    /// 顶栏不加任何系统模糊，只有最顶部的状态栏渐变（TopStatusFade）。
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

/// App Store 式状态栏：页面同色从顶部实色渐变到透明，只覆盖状态栏高度。
struct TopStatusFade: View {
    var height: CGFloat = 58

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: base.opacity(1.0), location: 0),
                .init(color: base.opacity(0.85), location: 0.55),
                .init(color: base.opacity(0.0), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: height)
        .frame(maxWidth: .infinity, alignment: .top)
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
