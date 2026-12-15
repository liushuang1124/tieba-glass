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
            .ignoresSafeArea(edges: .top)
            .contentMargins(.top, 100, for: .scrollContent)
            .background(TiebaBackdrop())
            .tiebaTopBlur()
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
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .padding(10)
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
            url: image.displayURL(highQuality: true),
            targetSize: CGSize(width: 1000, height: 700)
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

/// 首页普通单图：按原比例完整显示，不裁切。
struct FeedFullImage: View {
    let image: TiebaImage

    /// 用接口给的宽高比提前占位，图片加载前后高度不变，滚动不会跳。
    private var ratio: CGFloat {
        let raw = image.pixelAspectRatio ?? (4.0 / 3.0)
        return CGFloat(min(max(raw, 0.3), 3.0))
    }

    var body: some View {
        CachedAsyncImage(
            url: image.displayURL(highQuality: true),
            targetSize: CGSize(width: 1000, height: 1000)
        ) { phase in
            if let uiImage = phase.image {
                uiImage
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
            } else {
                Color(uiColor: .secondarySystemBackground)
            }
        }
        .aspectRatio(ratio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// 首页单图：默认 240pt 裁切收起，点「展开」后按原比例完整显示，并自动换成原图。
struct FeedExpandableImage: View {
    let image: TiebaImage
    @State private var expanded = false

    /// 展开后也提前按真实比例占位，避免图片加载完高度突变。
    private var expandedRatio: CGFloat {
        let raw = image.pixelAspectRatio ?? 0.5
        return CGFloat(min(max(raw, 0.1), 3.0))
    }

    var body: some View {
        Group {
            if expanded {
                CachedAsyncImage(
                    url: image.displayURL(highQuality: true),
                    targetSize: CGSize(width: 1400, height: 1400)
                ) { phase in
                    if let uiImage = phase.image {
                        uiImage
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                    } else {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    }
                }
                .aspectRatio(expandedRatio, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    pill(title: "收起", icon: "arrow.down.right.and.arrow.up.left") {
                        withAnimation(.snappy) { expanded = false }
                    }
                    .padding(8)
                }
            } else {
                FeedCoverImage(image: image)
                    .overlay(alignment: .bottomTrailing) {
                        pill(title: "展开", icon: "arrow.up.left.and.arrow.down.right") {
                            withAnimation(.snappy) { expanded = true }
                        }
                        .padding(8)
                    }
            }
        }
    }

    private func pill(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.caption2.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
    }
}

/// 推荐流卡片：比吧页列表更接近原版首页——标题、正文摘要、图片区、底部作者/回复。
struct FeedThreadCard: View {
    let thread: ForumThread

    /// 只有长截图这种极端比例才收起+展开：宽高比 < 0.3（高度 > 3.3 倍宽度）。
    private static func isLongImage(_ image: TiebaImage) -> Bool {
        guard let ratio = image.pixelAspectRatio else { return false }
        return ratio < 0.3
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let forum = thread.forumName, !forum.isEmpty {
                Text("#\(forum)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(TiebaTheme.accent)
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
                if Self.isLongImage(image) {
                    FeedExpandableImage(image: image)
                } else {
                    FeedFullImage(image: image)
                        .allowsHitTesting(false)
                }
            } else if !thread.previewImages.isEmpty {
                TiebaMediaGrid(images: thread.previewImages, onTap: { _ in })
                    .allowsHitTesting(false)
            }

            HStack(spacing: 8) {
                AvatarView(portrait: thread.portrait, size: 20)
                Text(thread.authorName)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Label("\(thread.replyCount)", systemImage: "bubble.right")
                Label("\(thread.viewCount)", systemImage: "eye")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(
            Color(uiColor: .systemBackground),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
    }
}
