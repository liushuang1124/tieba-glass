import SwiftUI
import TiebaKit

enum TiebaTheme {
    static let accent = Color(red: 0.13, green: 0.62, blue: 0.98)
    static let cardRadius: CGFloat = 22
    static let pagePadding: CGFloat = 16
    static let gridSpacing: CGFloat = 5
}

/// 液态玻璃要有东西可以"透"，所以背景是深色渐变 + 两团光晕。
/// 所有玻璃卡片都浮在这层上面，滚动时才会有折射感。
struct TiebaBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            base
            Circle()
                .fill(TiebaTheme.accent.opacity(scheme == .dark ? 0.28 : 0.16))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: -130, y: -280)
            Circle()
                .fill(Color(red: 0.46, green: 0.36, blue: 0.96).opacity(scheme == .dark ? 0.22 : 0.12))
                .frame(width: 300, height: 300)
                .blur(radius: 100)
                .offset(x: 150, y: 330)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }

    private var base: Color {
        scheme == .dark
            ? Color(red: 0.05, green: 0.06, blue: 0.09)
            : Color(red: 0.95, green: 0.96, blue: 0.98)
    }
}

extension View {
    /// 顶部渐进模糊：隐藏导航栏底色，让内容从顶栏下方穿过，
    /// 再用 iOS 26 的 soft scroll edge effect 做由深到浅的虚化。
    func tiebaTopBlur() -> some View {
        self
            .toolbarBackground(.hidden, for: .navigationBar)
            .scrollEdgeEffectStyle(.soft, for: .top)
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
