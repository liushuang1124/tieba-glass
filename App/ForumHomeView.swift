import SwiftUI
import UIKit
import TiebaKit

struct ForumHomeView: View {
    let model: HomeFeedModel

    @State private var path = NavigationPath()
    @State private var query = ""
    @State private var account = AccountStore.shared
    @State private var blocked = BlockedForumsStore.shared
    @State private var showBlockedSheet = false
    @Namespace private var zoom

    private let suggestions = ["iphone", "ios", "数码", "原神", "汽车", "摄影"]

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(spacing: 10) {
                    searchField
                    suggestionStrip
                    feed
                }
                .padding(.horizontal, TiebaTheme.pagePadding)
                .padding(.top, 6)
                .padding(.bottom, 36)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(TiebaBackdrop())
            .tiebaTopBlur()
            .navigationTitle("首页")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showBlockedSheet = true
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("屏蔽管理")
                }
            }
            .sheet(isPresented: $showBlockedSheet) {
                BlockedForumsSheet(store: blocked)
            }
            .navigationDestination(for: ForumRoute.self) { route in
                ForumView(forumName: route.name)
                    .navigationTransition(.zoom(sourceID: route.name, in: zoom))
            }
            .navigationDestination(for: ThreadRoute.self) { route in
                ThreadView(route: route)
            }
            // 只在首次出现时加载；切 Tab 回来不再自动刷新
            .task {
                await model.loadIfNeeded()
            }
            .onChange(of: account.isLoggedIn) { _, _ in
                Task { await model.reload() }
            }
            .refreshable { await model.reload() }
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("搜贴吧，例如 iphone", text: $query)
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

    private var suggestionStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { name in
                    NavigationLink(value: ForumRoute(name: name)) {
                        Text(name)
                            .font(.footnote)
                            .glassPill()
                    }
                    .buttonStyle(.plain)
                    .matchedTransitionSource(id: name, in: zoom)
                }
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private var feed: some View {
        if model.threads.isEmpty, model.isLoading {
            ProgressView()
                .padding(.vertical, 40)
        }

        ForEach(visibleThreads) { thread in
            ZStack(alignment: .topTrailing) {
                NavigationLink(value: ThreadRoute(threadID: thread.id, forum: thread.forumName ?? "")) {
                    FeedThreadCard(thread: thread)
                }
                .buttonStyle(.plain)

                if let forum = thread.forumName, !forum.isEmpty {
                    Menu {
                        Button(role: .destructive) {
                            blocked.block(forum)
                        } label: {
                            Label("屏蔽 #\(forum)", systemImage: "eye.slash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 30)
                    }
                    .padding(.top, 4)
                    .padding(.trailing, 4)
                }
            }
            .onAppear {
                guard thread.id == visibleThreads.last?.id else { return }
                Task { await model.loadMore() }
            }
        }

        if let errorText = model.errorText, model.threads.isEmpty {
            Text(errorText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.vertical, 24)
        }
    }

    private var visibleThreads: [ForumThread] {
        let hideVideo = SettingsStore.shared.hideVideoThreads
        return model.threads.filter { thread in
            if hideVideo, thread.hasVideo { return false }
            if let forum = thread.forumName, blocked.isBlocked(forum) { return false }
            return true
        }
    }

    private func openQuery() {
        let name = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        path.append(ForumRoute(name: name))
        query = ""
    }
}

/// 首页单图封面：固定高度、cover 裁切，避免竖图把整屏撑满。
struct FeedCoverImage: View {
    let image: TiebaImage
    var height: CGFloat = 240

    var body: some View {
        CachedAsyncImage(
            url: image.displayURL(highQuality: SettingsStore.shared.effectiveHighQuality),
            targetSize: CGSize(width: 520, height: 320)
        ) { phase in
            if let uiImage = phase.image {
                uiImage
                    .resizable()
                    .scaledToFill()
            } else {
                Color(uiColor: .secondarySystemBackground)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// 推荐流卡片：比吧页列表更接近原版首页——标题、正文摘要、图片区、底部作者/回复。
struct FeedThreadCard: View {
    let thread: ForumThread

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                AvatarView(portrait: thread.portrait, size: 20)
                Text(thread.authorName)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if let forum = thread.forumName, !forum.isEmpty {
                    Text("· \(forum)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
            }

            Text(thread.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)

            if !thread.abstractText.isEmpty {
                Text(thread.abstractText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }

            if thread.previewImages.count == 1, let image = thread.previewImages.first {
                FeedCoverImage(image: image)
                    .allowsHitTesting(false)
            } else if !thread.previewImages.isEmpty {
                TiebaMediaGrid(images: thread.previewImages, onTap: { _ in })
                    .allowsHitTesting(false)
            }

            HStack(spacing: 14) {
                Label("\(thread.replyCount)", systemImage: "bubble.right")
                Label("\(thread.viewCount)", systemImage: "eye")
                Spacer(minLength: 0)
                Image(systemName: "square.and.arrow.up")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(
            Color(uiColor: .systemGray6),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
    }
}
