import SwiftUI

enum RootTab: Hashable {
    case forum
    case discover
    case me
}

struct RootTabView: View {
    @State private var selection: RootTab = .forum

    var body: some View {
        TabView(selection: $selection) {
            Tab("贴吧", systemImage: "text.bubble", value: RootTab.forum) {
                ForumHomeView()
            }
            Tab("发现", systemImage: "sparkles", value: RootTab.discover) {
                DiscoverView()
            }
            Tab("我的", systemImage: "person.crop.circle", value: RootTab.me) {
                MeView()
            }
        }
        // iOS 26：底栏随滚动自动收起，液态玻璃是系统行为。
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}
