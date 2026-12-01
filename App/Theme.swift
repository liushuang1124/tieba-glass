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

            // 顶栏渐变：压在背景最上层，iOS 26 导航栏的玻璃会把这层颜色透出来
            LinearGradient(
                colors: [
                    TiebaTheme.accent.opacity(scheme == .dark ? 0.42 : 0.28),
                    TiebaTheme.accent.opacity(scheme == .dark ? 0.14 : 0.10),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 280)
            .frame(maxHeight: .infinity, alignment: .top)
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
