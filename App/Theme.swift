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
    /// 关掉系统整条顶栏的滚动边缘效果，模糊交给 TopBlurBand。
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

/// 只覆盖状态栏高度的纯模糊条，不加 material 底色；
/// 底部 20pt 渐变到页面背景，避免硬边看起来像遮罩。
struct TopBlurBand: View {
    var height: CGFloat = 110
    var fadeHeight: CGFloat = 30

    var body: some View {
        ZStack(alignment: .bottom) {
            BlurEffectView(style: .regular)
            LinearGradient(
                colors: [
                    Color(uiColor: .systemGroupedBackground).opacity(0),
                    Color(uiColor: .systemGroupedBackground)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: fadeHeight)
        }
        .frame(height: height)
        .clipped()
        .allowsHitTesting(false)
    }
}

private struct BlurEffectView: UIViewRepresentable {
    let style: UIBlurEffect.Style

    func makeUIView(context: Context) -> UIVisualEffectView {
        let view = UIVisualEffectView(effect: UIBlurEffect(style: style))
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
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
