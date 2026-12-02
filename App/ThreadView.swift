import Foundation
import SwiftUI
import TiebaKit
import UIKit

struct ThreadView: View {
    let route: ThreadRoute

    @State private var model = ThreadDetailModel()
    @State private var selectedImage: TiebaImage?
    @State private var subPostTarget: TiebaPost?
    @State private var account = AccountStore.shared
    @State private var isFollowingForum = false
    @State private var followBusy = false
    @State private var followError: String?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                forumHeader

                if let main = mainPost {
                    PostCard(
                        post: main,
                        onImageTap: { selectedImage = $0 },
                        onOpenSubPosts: { subPostTarget = $0 },
                        style: .main,
                        title: model.title
                    )

                    ForEach(replies) { post in
                        PostCard(
                            post: post,
                            onImageTap: { selectedImage = $0 },
                            onOpenSubPosts: { subPostTarget = $0 }
                        )
                    }
                } else {
                    if let title = model.title, !title.isEmpty {
                        Text(title)
                            .font(.title2.weight(.bold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .padding(.bottom, 2)
                    }

                    ForEach(model.posts) { post in
                        PostCard(
                            post: post,
                            onImageTap: { selectedImage = $0 },
                            onOpenSubPosts: { subPostTarget = $0 }
                        )
                    }
                }

                if model.isLoading {
                    ProgressView()
                        .padding(.vertical, 14)
                }

                if let errorText = model.errorText, model.posts.isEmpty {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 24)
                }
            }
            .padding(.horizontal, TiebaTheme.pagePadding)
            .padding(.top, 52)
            .padding(.bottom, 12)
        }
        .background(TiebaBackdrop())
        .background(SwipeBackEnabler().frame(width: 0, height: 0))
        .toolbar(.hidden, for: .navigationBar)
        .scrollEdgeEffectHidden(true, for: .top)
        .overlay(alignment: .top) {
            GlassTopBar(title: model.title ?? (route.forum.isEmpty ? "帖子" : route.forum))
        }
        .refreshable { await model.reload(route: route) }
        .task { await model.loadIfNeeded(route: route) }
        .fullScreenCover(item: $selectedImage) { image in
            MediaViewerView(images: model.allImages, startID: image.id)
        }
        .sheet(item: $subPostTarget) { post in
            SubPostSheet(threadID: route.threadID, post: post)
        }
    }

    private var mainPost: TiebaPost? {
        model.posts.first(where: { $0.floor == 1 })
    }

    private var replies: [TiebaPost] {
        model.posts.filter { $0.floor != 1 }
    }

    private var forumDisplayName: String? {
        if let name = model.forumName, !name.isEmpty {
            return name
        }
        return route.forum.isEmpty ? nil : route.forum
    }

    @ViewBuilder
    private var forumHeader: some View {
        HStack(spacing: 10) {
            if let forum = forumDisplayName {
                NavigationLink(value: ForumRoute(name: forum)) {
                    HStack(spacing: 4) {
                        Text(forum)
                            .font(.subheadline.weight(.semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .glassPill()
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)

            if account.isLoggedIn, forumDisplayName != nil {
                Button {
                    Task { await toggleForumFollow() }
                } label: {
                    Text(isFollowingForum ? "已关注" : "关注")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .glassEffect(.regular, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(followBusy)
            }
        }
        .padding(.horizontal, 2)
        .task(id: model.forumID) {
            await loadForumMembership()
        }
        .onChange(of: account.isLoggedIn) { _, _ in
            Task { await loadForumMembership() }
        }
        .alert("操作失败", isPresented: Binding(
            get: { followError != nil },
            set: { if $0 == false { followError = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(followError ?? "")
        }
    }

    private func loadForumMembership() async {
        guard account.isLoggedIn, let forumID = model.forumID, forumID > 0 else {
            isFollowingForum = false
            return
        }
        isFollowingForum = (try? await account.client.isForumFollowed(forumID: forumID)) ?? false
    }

    private func toggleForumFollow() async {
        guard account.isLoggedIn, let forumID = model.forumID, forumID > 0 else {
            followError = "请先登录"
            return
        }
        followBusy = true
        defer { followBusy = false }
        do {
            var tbs = account.credentials?.tbs ?? ""
            if tbs.isEmpty {
                tbs = try await account.client.fetchFreshTBS()
                account.credentials?.tbs = tbs
            }
            try await account.client.setForumFollowed(
                forumID: forumID,
                followed: !isFollowingForum,
                tbs: tbs
            )
            isFollowingForum.toggle()
        } catch {
            if let localized = error as? LocalizedError, let description = localized.errorDescription {
                followError = description
            } else {
                followError = error.localizedDescription
            }
        }
    }
}

struct PostCard: View {
    enum Style {
        case main
        case reply
    }

    let post: TiebaPost
    let onImageTap: (TiebaImage) -> Void
    let onOpenSubPosts: (TiebaPost) -> Void
    var style: Style = .reply
    var title: String? = nil

    private var isMain: Bool { style == .main }

    var body: some View {
        VStack(alignment: .leading, spacing: isMain ? 12 : 10) {
            HStack(spacing: isMain ? 12 : 10) {
                AvatarView(portrait: post.portrait, size: isMain ? 44 : 34)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(post.authorName)
                            .font(isMain ? Font.headline : Font.footnote.weight(.semibold))
                        if isMain {
                            Text("楼主")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .foregroundStyle(TiebaTheme.accent)
                                .background(
                                    TiebaTheme.accent.opacity(0.15),
                                    in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                                )
                        }
                    }
                    if let date = post.createdAt {
                        Text(date, format: .dateTime.month().day().hour().minute())
                            .font(isMain ? Font.caption : Font.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 8)

                if !isMain {
                    Text("#\(post.floor)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if isMain, let title, !title.isEmpty {
                Text(title)
                    .font(.title3.weight(.bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            content

            if post.subPostCount > 0 {
                Button {
                    onOpenSubPosts(post)
                } label: {
                    Text("\(post.subPostCount) 条楼中楼")
                        .font(isMain ? Font.caption : Font.caption2)
                        .foregroundStyle(TiebaTheme.accent)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(isMain ? 2 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(PostCardChrome(isMain: isMain))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: isMain ? 10 : 8) {
            ForEach(groupedBlocks) { group in
                switch group {
                case let .text(text, _):
                    RichTextContent(
                        text: text,
                        font: isMain ? Font.body : Font.callout,
                        lineSpacing: isMain ? 3 : 0
                    )
                case let .images(images, _):
                    VStack(spacing: 8) {
                        ForEach(images) { image in
                            FullWidthImage(image: image, onTap: onImageTap)
                        }
                    }
                }
            }
        }
    }

    /// 贴吧正文是 text/image 交替的块，连续图片必须合并成一组，
    /// 否则每张图都会单独占一张卡片，和原版排版对不上。
    private var groupedBlocks: [BlockGroup] {
        var groups: [BlockGroup] = []
        for block in post.blocks {
            switch block {
            case let .text(text):
                if let last = groups.last {
                    switch last {
                    case let .text(existing, groupID):
                        groups[groups.count - 1] = .text(existing + text, groupID)
                    case .images:
                        groups.append(.text(text, groups.count))
                    }
                } else {
                    groups.append(.text(text, groups.count))
                }
            case let .image(image):
                if let last = groups.last {
                    switch last {
                    case let .images(list, groupID):
                        groups[groups.count - 1] = .images(list + [image], groupID)
                    case .text:
                        groups.append(.images([image], groups.count))
                    }
                } else {
                    groups.append(.images([image], groups.count))
                }
            }
        }
        return groups
    }
}

private struct PostCardChrome: ViewModifier {
    let isMain: Bool

    func body(content: Content) -> some View {
        if isMain {
            content
        } else {
            content.background(
                Color(uiColor: .systemBackground),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
        }
    }
}

private enum BlockGroup: Identifiable {
    case text(String, Int)
    case images([TiebaImage], Int)

    var id: Int {
        switch self {
        case let .text(_, identifier):
            return identifier
        case let .images(_, identifier):
            return identifier
        }
    }
}
