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
    /// 顶栏只隐藏系统底色；模糊改由最顶部的 StatusBarBlur 负责，
    /// 范围只到状态栏高度，不会盖住整个导航栏。
    func tiebaTopBlur() -> some View {
        self.toolbarBackground(.hidden, for: .navigationBar)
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

/// 只在状态栏高度铺一条毛玻璃，底部渐隐。
/// Reddit 那种：内容从状态栏下面穿过，被模糊，但导航栏区域保持通透。
struct StatusBarBlur: View {
    var height: CGFloat = 62

    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .frame(height: height)
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: 0.72),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .allowsHitTesting(false)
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
