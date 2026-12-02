import CoreGraphics
import Foundation
import Observation
import TiebaKit

struct ForumRoute: Hashable {
    let name: String
}

struct ThreadRoute: Hashable {
    let threadID: Int64
    let forum: String
}

@MainActor
@Observable
final class HomeFeedModel {
    var threads: [ForumThread] = []
    var isLoading = false
    var errorText: String?

    private var page = 0
    private var hasMore = true
    private var isLoaded = false

    func loadIfNeeded() async {
        guard !isLoaded else { return }
        await reload()
    }

    func reload() async {
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let list = try await AccountStore.shared.client.homeFeed(page: 1)
            threads = list
            page = 1
            hasMore = !list.isEmpty
            isLoaded = true
            prefetchImages(in: list)
        } catch {
            errorText = message(for: error)
        }
    }

    func loadMore() async {
        guard hasMore, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let list = try await AccountStore.shared.client.homeFeed(page: page + 1)
            if list.isEmpty {
                hasMore = false
            } else {
                threads.append(contentsOf: list)
                page += 1
                prefetchImages(in: list)
            }
        } catch {
            hasMore = false
        }
    }

    private func message(for error: Error) -> String {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            return description
        }
        return error.localizedDescription
    }

    /// 预取尺寸必须和列表实际解码尺寸一致：
    /// 单图卡整宽（420）、多图九宫格（220），否则缓存 key 对不上。
    private func prefetchImages(in threads: [ForumThread]) {
        let highQuality = SettingsStore.shared.effectiveHighQuality
        let singles = threads.filter { $0.previewImages.count == 1 }
        let longURLs = singles
            .filter { ($0.previewImages.first?.pixelAspectRatio ?? 1) < 0.3 }
            .flatMap { $0.previewImages }
            .compactMap { $0.displayURL(highQuality: true) }
        let normalURLs = singles
            .filter { ($0.previewImages.first?.pixelAspectRatio ?? 1) >= 0.3 }
            .flatMap { $0.previewImages }
            .compactMap { $0.displayURL(highQuality: true) }
        let multi = threads.filter { $0.previewImages.count > 1 }
            .flatMap { $0.previewImages }
            .compactMap { $0.displayURL(highQuality: highQuality) }
        guard !longURLs.isEmpty || !normalURLs.isEmpty || !multi.isEmpty else { return }
        Task {
            await ImagePipeline.shared.prefetch(
                longURLs,
                targetSize: CGSize(width: 1000, height: 700)
            )
            await ImagePipeline.shared.prefetch(
                normalURLs,
                targetSize: CGSize(width: 1000, height: 1000)
            )
            await ImagePipeline.shared.prefetch(
                multi,
                targetSize: CGSize(width: 220, height: 220)
            )
        }
    }
}

@MainActor
@Observable
final class ForumFeedModel {
    var threads: [ForumThread] = []
    var isLoading = false
    var errorText: String?

    private var page = 0
    private var hasMore = true
    private var sort: TiebaForumSort = .replyTime
    private var onlyGood = false
    private let client: TiebaClient

    init(client: TiebaClient? = nil) {
        self.client = client ?? AccountStore.shared.client
    }

    func loadIfNeeded(forum: String, sort: TiebaForumSort, onlyGood: Bool) async {
        guard threads.isEmpty, !isLoading else { return }
        await reload(forum: forum, sort: sort, onlyGood: onlyGood)
    }

    func reload(forum: String, sort: TiebaForumSort, onlyGood: Bool) async {
        self.sort = sort
        self.onlyGood = onlyGood
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let list = try await client.forumThreads(forum: forum, page: 1, sort: sort, onlyGood: onlyGood)
            threads = list
            page = 1
            hasMore = list.count >= 20
        } catch {
            errorText = message(for: error)
        }
    }

    func loadMore(forum: String) async {
        guard hasMore, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let next = page + 1
            let list = try await client.forumThreads(forum: forum, page: next, sort: sort, onlyGood: onlyGood)
            if list.isEmpty {
                hasMore = false
            } else {
                threads.append(contentsOf: list)
                page = next
            }
        } catch {
            hasMore = false
        }
    }

    private func message(for error: Error) -> String {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}

@MainActor
@Observable
final class ThreadDetailModel {
    var title: String?
    var forumName: String?
    var forumID: Int64?
    var posts: [TiebaPost] = []
    var allImages: [TiebaImage] = []
    var isLoading = false
    var errorText: String?

    private var isLoaded = false
    private let client: TiebaClient

    init(client: TiebaClient? = nil) {
        self.client = client ?? AccountStore.shared.client
    }

    func loadIfNeeded(route: ThreadRoute) async {
        guard !isLoaded else { return }
        await reload(route: route)
    }

    func reload(route: ThreadRoute) async {
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let page = try await client.threadPage(threadID: route.threadID, page: 1)
            title = page.title
            forumName = page.forumName.isEmpty ? nil : page.forumName
            forumID = page.forumID
            posts = page.posts
            allImages = page.posts.flatMap { post in
                post.blocks.compactMap { block -> TiebaImage? in
                    if case let .image(image) = block { return image }
                    return nil
                }
            }
            isLoaded = true
        } catch {
            errorText = message(for: error)
        }
    }

    private func message(for error: Error) -> String {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}
