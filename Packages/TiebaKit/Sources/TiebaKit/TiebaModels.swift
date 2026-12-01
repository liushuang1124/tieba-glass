import Foundation

/// 一张贴吧图片。贴吧同时给缩略图 / 大图 / 原图三个地址，尺寸经常缺失，
/// 所以这里保留原始像素比例，展示层再按原版规则收口。
public struct TiebaImage: Identifiable, Hashable, Sendable {
    public let id: String
    public let thumbnail: URL?
    public let original: URL?
    public let width: Int
    public let height: Int

    init(id: String, thumbnail: URL?, original: URL?, width: Int = 0, height: Int = 0) {
        self.id = id
        self.thumbnail = thumbnail
        self.original = original
        self.width = width
        self.height = height
    }

    /// 接口没给尺寸时返回 nil，由展示层兜底。
    public var pixelAspectRatio: Double? {
        guard width > 0, height > 0 else { return nil }
        return Double(width) / Double(height)
    }

    /// 与贴吧原版一致的展示比例：超长图 / 超宽图会被收进 0.62...1.9。
    public var aspectRatio: Double {
        guard let raw = pixelAspectRatio else { return 4.0 / 3.0 }
        return min(max(raw, 0.62), 1.9)
    }

    /// 自动高清开关：开时优先原图，关时优先缩略图。
    public func displayURL(highQuality: Bool) -> URL? {
        highQuality ? (original ?? thumbnail) : (thumbnail ?? original)
    }
}

public struct ForumThread: Identifiable, Hashable, Sendable {
    public let id: Int64
    public let title: String
    public let authorID: Int64
    public let authorName: String
    public let portrait: String?
    public let replyCount: Int
    public let viewCount: Int
    public let isTop: Bool
    public let isGood: Bool
    public let lastReplyAt: Date?
    public let abstractText: String
    public let previewImages: [TiebaImage]
    /// 吧页列表里等于当前吧名；推荐流里是帖子所属的吧。
    public var forumName: String? = nil
    /// 视频帖标记，用于「屏蔽视频帖子」开关。
    public var hasVideo: Bool = false
}

public enum PostBlock: Hashable, Sendable {
    case text(String)
    case image(TiebaImage)
}

public struct TiebaPost: Identifiable, Hashable, Sendable {
    public let id: Int64
    public let floor: Int
    public let authorID: Int64
    public let authorName: String
    public let portrait: String?
    public let createdAt: Date?
    public let blocks: [PostBlock]
    public let subPostCount: Int
}

public struct TiebaUser: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let portrait: String?
    public let tbs: String?

    init(id: String, name: String, portrait: String?, tbs: String? = nil) {
        self.id = id
        self.name = name
        self.portrait = portrait
        self.tbs = tbs
    }
}

public struct TiebaSubPost: Identifiable, Hashable, Sendable {
    public let id: Int64
    public let authorName: String
    public let portrait: String?
    public let createdAt: Date?
    public let text: String

    init(id: Int64, authorName: String, portrait: String?, createdAt: Date?, text: String) {
        self.id = id
        self.authorName = authorName
        self.portrait = portrait
        self.createdAt = createdAt
        self.text = text
    }
}

public struct FollowedForum: Identifiable, Hashable, Sendable {
    public let id: Int64
    public let name: String
    public let avatar: URL?

    init(id: Int64, name: String, avatar: URL?) {
        self.id = id
        self.name = name
        self.avatar = avatar
    }
}

public struct TiebaThreadPage: Sendable {
    public let forumName: String
    public let forumID: Int64?
    public let title: String
    public let posts: [TiebaPost]
    public let currentPage: Int
    public let totalPage: Int
    public let hasMore: Bool
}

public enum TiebaURL {
    /// 贴吧返回的 portrait 通常是相对路径，头像域是 himg.bdimg.com。
    public static func avatar(_ portrait: String?) -> URL? {
        guard let portrait, !portrait.isEmpty else { return nil }
        if portrait.hasPrefix("http") { return URL(string: portrait) }
        return URL(string: "https://himg.bdimg.com/sys/portrait/item/" + portrait)
    }
}

public enum TiebaError: LocalizedError, Sendable {
    case server(code: Int, message: String)
    case badResponse
    case http(Int)
    case transport(String)

    public var errorDescription: String? {
        switch self {
        case let .server(code, message):
            return message.isEmpty ? "贴吧接口错误 \(code)" : message
        case .badResponse:
            return "贴吧返回的数据无法解析"
        case let .http(status):
            return "网络请求失败（HTTP \(status)）"
        case let .transport(message):
            return message
        }
    }
}
