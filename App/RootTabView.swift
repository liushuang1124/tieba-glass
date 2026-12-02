import SwiftUI

struct RootTabView: View {
    @State private var selection: RootTab = .home
    // 放在 Tab 容器里，切走再切回来不会重建、不会重新拉推荐
    @State private var homeModel = HomeFeedModel()

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selection) {
                Tab("首页", systemImage: "house", value: RootTab.home) {
                    ForumHomeView(model: homeModel)
                        .toolbar(.hidden, for: .tabBar)
                }
                Tab("进吧", systemImage: "square.grid.2x2", value: RootTab.forums) {
                    ForumHubView()
                        .toolbar(.hidden, for: .tabBar)
                }
                Tab("我的", systemImage: "person.crop.circle", value: RootTab.me) {
                    MeView()
                        .toolbar(.hidden, for: .tabBar)
                }
            }
            .toolbar(.hidden, for: .tabBar)

            RootTabBar(selection: $selection)
                .padding(.horizontal, 44)
                .padding(.bottom, 4)
        }
    }
}

/// 悬浮玻璃胶囊底栏，风格对齐 XHSNative 那种 UIGlassEffect 底栏。
private struct RootTabBar: View {
    @Binding var selection: RootTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(RootTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.snappy(duration: 0.22)) {
                        selection = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 17, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .foregroundStyle(selection == tab ? Color.accentColor : Color.secondary)
                    .background {
                        if selection == tab {
                            Capsule().fill(Color.accentColor.opacity(0.14))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .glassEffect(.regular.interactive(), in: Capsule())
    }
}

enum RootTab: Hashable, CaseIterable {
    case home
    case forums
    case me

    var title: String {
        switch self {
        case .home: return "首页"
        case .forums: return "进吧"
        case .me: return "我的"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .forums: return "square.grid.2x2"
        case .me: return "person.crop.circle"
        }
    }
}
