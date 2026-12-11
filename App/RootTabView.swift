import SwiftUI

struct RootTabView: View {
    @State private var selection: RootTab = .home
    // 放在 Tab 容器里，切走再切回来不会重建、不会重新拉推荐
    @State private var homeModel = HomeFeedModel()

    var body: some View {
        TabView(selection: $selection) {
            Tab("首页", systemImage: "house", value: RootTab.home) {
                ForumHomeView(model: homeModel)
            }
            Tab("进吧", systemImage: "square.grid.2x2", value: RootTab.forums) {
                ForumHubView()
            }
            Tab("我的", systemImage: "person.crop.circle", value: RootTab.me) {
                MeView()
            }
        }
        // iOS 26：底栏随滚动自动收起，液态玻璃是系统行为。
        .tabBarMinimizeBehavior(.onScrollDown)
        .onAppear {
            SwipeBackInteractive.shared.installIfNeeded()
        }
    }
}

enum RootTab: Hashable {
    case home
    case forums
    case me
}
