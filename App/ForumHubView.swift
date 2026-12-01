import SwiftUI
import TiebaKit

/// 「进吧」页：搜索吧名 + 我关注的吧 + 常去 + 热门吧。
struct ForumHubView: View {
    @State private var path = NavigationPath()
    @State private var query = ""
    @State private var account = AccountStore.shared

    @State private var followed: [FollowedForum] = []
    @State private var followedLoaded = false
    @State private var isLoadingFollowed = false
    @State private var followedError: String?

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
                    followedSection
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
            .task { await loadFollowedIfNeeded() }
            .onChange(of: account.isLoggedIn) { _, _ in
                followedLoaded = false
                followed = []
                followedError = nil
                Task { await loadFollowedIfNeeded() }
            }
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

    @ViewBuilder
    private var followedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("我关注的吧")
                    .font(.headline)
                if isLoadingFollowed {
                    ProgressView()
                        .controlSize(.small)
                }
                Spacer(minLength: 0)
                if account.isLoggedIn, followedError != nil {
                    Button("重试") {
                        Task { await reloadFollowed() }
                    }
                    .font(.caption)
                }
            }

            if !account.isLoggedIn {
                Text("登录后在这里显示关注的吧")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if let followedError {
                Text(followedError)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if followed.isEmpty, !isLoadingFollowed {
                Text("还没有关注的吧")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8)
                    ],
                    spacing: 8
                ) {
                    ForEach(followed) { forum in
                        NavigationLink(value: ForumRoute(name: forum.name)) {
                            HStack(spacing: 6) {
                                CachedAsyncImage(
                                    url: forum.avatar,
                                    targetSize: CGSize(width: 22, height: 22)
                                ) { phase in
                                    if let image = phase.image {
                                        image.resizable().scaledToFill()
                                    } else {
                                        Circle().fill(.quaternary)
                                    }
                                }
                                .frame(width: 22, height: 22)
                                .clipShape(Circle())

                                Text(forum.name)
                                    .font(.footnote)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .glassEffect(
                                .regular,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                        .matchedTransitionSource(id: forum.name, in: zoom)
                    }
                }
            }
        }
    }

    private func loadFollowedIfNeeded() async {
        guard account.isLoggedIn else {
            followedLoaded = true
            return
        }
        guard !followedLoaded, !isLoadingFollowed else { return }
        await reloadFollowed()
    }

    private func reloadFollowed() async {
        guard account.isLoggedIn else { return }
        isLoadingFollowed = true
        followedError = nil
        defer { isLoadingFollowed = false }
        do {
            followed = try await account.client.followedForums()
            followedLoaded = true
        } catch {
            if let localized = error as? LocalizedError, let description = localized.errorDescription {
                followedError = description
            } else {
                followedError = error.localizedDescription
            }
        }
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
