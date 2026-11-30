import SwiftUI

struct DiscoverView: View {
    @Namespace private var zoom

    private let hot: [(name: String, title: String)] = [
        ("iphone", "iPhone"),
        ("ios", "iOS"),
        ("数码", "数码"),
        ("原神", "原神"),
        ("汽车", "汽车"),
        ("摄影", "摄影")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("热门吧")
                        .font(.headline)
                        .padding(.horizontal, TiebaTheme.pagePadding)

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ],
                        spacing: 12
                    ) {
                        ForEach(hot.indices, id: \.self) { index in
                            NavigationLink(value: ForumRoute(name: hot[index].name)) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(hot[index].title)
                                        .font(.headline)
                                    Text("进入 \(hot[index].name) 吧")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .glassCard()
                            }
                            .buttonStyle(.plain)
                            .matchedTransitionSource(id: hot[index].name, in: zoom)
                        }
                    }
                    .padding(.horizontal, TiebaTheme.pagePadding)
                }
                .padding(.top, 8)
                .padding(.bottom, 36)
            }
            .background(TiebaBackdrop())
            .navigationTitle("发现")
            .navigationDestination(for: ForumRoute.self) { route in
                ForumView(forumName: route.name)
                    .navigationTransition(.zoom(sourceID: route.name, in: zoom))
            }
        }
    }
}
