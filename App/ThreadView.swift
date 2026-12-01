import Foundation
import SwiftUI
import TiebaKit

struct ThreadView: View {
    let route: ThreadRoute

    @State private var model = ThreadDetailModel()
    @State private var selectedImage: TiebaImage?
    @State private var subPostTarget: TiebaPost?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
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
            .padding(.vertical, 12)
        }
        .background(TiebaBackdrop())
        .tiebaTopBlur()
        .navigationTitle(model.title ?? (route.forum.isEmpty ? "帖子" : route.forum))
        .navigationBarTitleDisplayMode(.inline)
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
                    Text(text)
                        .font(isMain ? Font.body : Font.callout)
                        .lineSpacing(isMain ? 3 : 0)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case let .images(images, _):
                    if isMain {
                        VStack(spacing: 8) {
                            ForEach(images) { image in
                                FullWidthImage(image: image, onTap: onImageTap)
                            }
                        }
                    } else {
                        TiebaMediaGrid(
                            images: images,
                            onTap: onImageTap,
                            maxImageWidth: 268
                        )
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
            content.glassEffect(
                .regular,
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
