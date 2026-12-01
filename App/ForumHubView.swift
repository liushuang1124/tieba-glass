import SwiftUI

/// 「进吧」页：搜索吧名 + 常去 + 热门吧。结构对齐 TiebaPure 的 ForumHub。
struct ForumHubView: View {
    @State private var path = NavigationPath()
    @State private var query = ""
    @Namespace private var zoom

    private let favorites = ["iphone", "ios", "数码", "原神", "汽车", "摄影"]
    private let hot: [(name: String, title: String)] = [
        ("iphone", "iPhone"),
        ("ios", "iOS"),
        ("数码", "数码"),
        ("原神", "原神"),
        ("汽车", "汽车"),
        ("摄影", "摄影"),
        ("steam", "Steam"),
        ("switch", "Switch")
    ]

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    searchField
                    favoriteSection
                    hotSection
                }
                .padding(.horizontal, TiebaTheme.pagePadding)
                .padding(.top, 6)
                .padding(.bottom, 36)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(TiebaBackdrop())
            .tiebaTopBlur()
            .navigationTitle("进吧")
            .navigationDestination(for: ForumRoute.self) { route in
                ForumView(forumName: route.name)
                    .navigationTransition(.zoom(sourceID: route.name, in: zoom))
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("输入吧名，例如 iphone", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .onSubmit(openQuery)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var favoriteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("常去")
                .font(.headline)
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                ForEach(favorites, id: \.self) { name in
                    NavigationLink(value: ForumRoute(name: name)) {
                        Text(name)
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .matchedTransitionSource(id: name, in: zoom)
                }
            }
        }
    }

    private var hotSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("热门吧")
                .font(.headline)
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
                        .contentShape(Rectangle())
                        .glassCard()
                    }
                    .buttonStyle(.plain)
                    .matchedTransitionSource(id: hot[index].name, in: zoom)
                }
            }
        }
    }

    private func openQuery() {
        let name = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        path.append(ForumRoute(name: name))
        query = ""
    }
}
