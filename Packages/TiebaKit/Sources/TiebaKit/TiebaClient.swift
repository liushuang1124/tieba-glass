import Foundation

public enum TiebaForumSort: String, Sendable {
    case replyTime = "0"
    case createTime = "1"
}

/// 贴吧 API 门面。当前只实现只读浏览：
/// - `homeFeed`     首页推荐（protobuf）
/// - `forumThreads` 吧页帖子列表（旧 form 通道）
/// - `threadPage`   帖子正文（multipart + protobuf）
/// - `subPosts`     楼中楼（multipart + protobuf）
public struct TiebaClient: Sendable {
    public var identity: TiebaClientIdentity
    public var transport: TiebaTransport
    public var stoken: String?
    public var credentials: TiebaCredentials?

    public init(
        identity: TiebaClientIdentity = TiebaClientIdentity(),
        transport: TiebaTransport = TiebaTransport(),
        stoken: String? = nil,
        credentials: TiebaCredentials? = nil
    ) {
        self.identity = identity
        self.transport = transport
        self.stoken = stoken
        self.credentials = credentials
    }

    public func forumThreads(
        forum: String,
        page: Int,
        sort: TiebaForumSort = .replyTime,
        onlyGood: Bool = false
    ) async throws -> [ForumThread] {
        var query: [String: String] = [
            "_client_version": "12.64.1.1",
            "_client_type": "2",
            "model": "Pixel",
            "net_type": "1",
            "kw": forum,
            "pn": String(page),
            "rn": "30",
            "sort_type": sort.rawValue
        ]
        if onlyGood {
            query["is_good"] = "1"
        }
        let data = try await transport.getJSON(
            host: "https://tiebac.baidu.com",
            path: "/c/f/frs/page",
            query: query,
            signed: true,
            // 这个 UA 是在线上验证过的组合（tiebakit.py 的 form 通道）。
            userAgent: "bdtb for Android 7.2.0.0",
            cookie: credentials?.cookieHeader
        )
        return try Self.parseThreadList(data, forum: forum)
    }

    /// 首页推荐流。匿名可用；登录后会带 BDUSS，推荐更贴近账号画像。
    public func homeFeed(page: Int) async throws -> [ForumThread] {
        let loadType = page <= 1 ? 1 : 2
        let payload = PbFeedCodec.encodeRequest(
            page: page,
            loadType: loadType,
            identity: identity,
            credentials: credentials
        )
        let data = try await transport.postProtobuf(
            host: "https://tieba.baidu.com",
            path: "/c/f/excellent/personalized",
            query: ["cmd": "309264"],
            payload: payload,
            stoken: stoken ?? credentials?.stoken,
            cookie: credentials?.cookieHeader ?? "ka=open",
            headers: ["X-BD-DATA-TYPE": "protobuf"]
        )
        return try PbFeedCodec.decode(data)
    }

    public func threadPage(threadID: Int64, page: Int) async throws -> TiebaThreadPage {
        let payload = PbPageCodec.encodeRequest(
            threadID: threadID,
            page: page,
            sort: 1,
            identity: identity,
            credentials: credentials
        )
        let data = try await transport.postProtobuf(
            host: "https://tieba.baidu.com",
            path: "/c/f/pb/page",
            query: ["cmd": "302001", "format": "protobuf"],
            payload: payload,
            stoken: stoken ?? credentials?.stoken,
            cookie: credentials?.cookieHeader
        )
        return try PbPageCodec.decodePage(data)
    }

    /// 楼中楼。匿名可读，登录后带 BDUSS。
    public func subPosts(threadID: Int64, postID: Int64, page: Int = 1) async throws -> [TiebaSubPost] {
        let payload = PbFloorCodec.encodeRequest(
            threadID: threadID,
            postID: postID,
            page: page,
            identity: identity,
            credentials: credentials
        )
        let data = try await transport.postProtobuf(
            host: "https://tieba.baidu.com",
            path: "/c/f/pb/floor",
            query: ["cmd": "302002", "format": "protobuf"],
            payload: payload,
            stoken: stoken ?? credentials?.stoken,
            cookie: credentials?.cookieHeader,
            headers: ["X-BD-DATA-TYPE": "protobuf"]
        )
        return try PbFloorCodec.decode(data)
    }

    /// 我关注的吧。需要登录态（BDUSS + uid）。
    public func followedForums() async throws -> [FollowedForum] {
        guard let credentials, credentials.isUsable else {
            throw TiebaError.server(code: 4, message: "请先登录")
        }
        let data = try await transport.postForm(
            host: "https://c.tieba.baidu.com",
            path: "/c/f/forum/getforumlist",
            fields: [
                "BDUSS": credentials.bduss,
                "stoken": credentials.stoken,
                "user_id": credentials.uid,
                "_client_version": "11.10.8.6"
            ],
            headers: [
                "User-Agent": "bdtb for Android 11.10.8.6",
                "Cookie": credentials.cookieHeader
            ]
        )

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TiebaError.badResponse
        }
        let code = Self.intValue(root["error_code"])
        if code != 0 {
            throw TiebaError.server(code: code, message: Self.stringValue(root["error_msg"]))
        }

        let list = root["forum_info"] as? [[String: Any]] ?? []
        return list.compactMap { item in
            let name = Self.stringValue(item["forum_name"])
            guard !name.isEmpty else { return nil }
            let avatar = Self.stringValue(item["avatar"])
            return FollowedForum(
                id: Self.int64Value(item["forum_id"]),
                name: name,
                avatar: avatar.isEmpty ? nil : URL(string: avatar)
            )
        }
    }

    /// 刷新 tbs。关注吧、点赞、发帖等写操作都要它。
    public func fetchFreshTBS() async throws -> String {
        guard let credentials, credentials.isUsable else {
            throw TiebaError.server(code: 4, message: "请先登录")
        }
        let data = try await transport.getJSON(
            host: "https://tieba.baidu.com",
            path: "/mo/q/newmoindex",
            query: ["need_user": "1"],
            signed: false,
            userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            cookie: credentials.cookieHeader
        )
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payload = root["data"] as? [String: Any] else {
            throw TiebaError.badResponse
        }
        let tbs = Self.stringValue(payload["tbs"]).isEmpty
            ? Self.stringValue(payload["itb_tbs"])
            : Self.stringValue(payload["tbs"])
        guard !tbs.isEmpty else {
            throw TiebaError.server(code: 4, message: "没能拿到 tbs，请重新登录")
        }
        return tbs
    }

    /// 当前账号是否已关注某个吧。
    public func isForumFollowed(forumID: Int64) async throws -> Bool {
        guard let credentials, credentials.isUsable, forumID > 0 else { return false }
        let data = try await transport.postForm(
            host: "https://tiebac.baidu.com",
            path: "/c/f/forum/getUserForumLevelInfo",
            fields: [
                "BDUSS": credentials.bduss,
                "_client_version": "22.5.1.0",
                "forum_id": "\(forumID)",
                "friend_portrait": credentials.portrait
            ],
            headers: ["User-Agent": "tieba/22.5.1.0"],
            signing: true
        )
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return false
        }
        guard Self.intValue(root["error_code"]) == 0,
              let payload = root["data"] as? [String: Any] else {
            return false
        }
        if let info = payload["user_forum_info"] as? [String: Any] {
            return Self.intValue(info["is_follow"]) == 1
        }
        return Self.intValue(payload["is_follow"]) == 1
    }

    /// 关注 / 取消关注某个吧。
    public func setForumFollowed(forumID: Int64, followed: Bool, tbs: String) async throws {
        guard let credentials, credentials.isUsable else {
            throw TiebaError.server(code: 4, message: "请先登录")
        }
        guard forumID > 0, !tbs.isEmpty else {
            throw TiebaError.server(code: 4, message: "缺少吧 ID 或 tbs，请重新登录")
        }
        let data = try await transport.postForm(
            host: "https://tiebac.baidu.com",
            path: followed ? "/c/c/forum/like" : "/c/c/forum/unfavolike",
            fields: [
                "BDUSS": credentials.bduss,
                "fid": "\(forumID)",
                "tbs": tbs
            ],
            headers: ["User-Agent": "tieba/22.5.1.0"],
            signing: true
        )
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TiebaError.badResponse
        }
        let code = Self.intValue(root["error_code"])
        if code != 0 {
            throw TiebaError.server(code: code, message: Self.stringValue(root["error_msg"]))
        }
    }

    /// 当前登录用户。走 web 端 newmoindex，返回 uid / 昵称 / 头像 / tbs。
    public func currentUser() async throws -> TiebaUser {
        guard let credentials, credentials.isUsable else {
            throw TiebaError.server(code: 4, message: "尚未登录")
        }
        let data = try await transport.getJSON(
            host: "https://tieba.baidu.com",
            path: "/mo/q/newmoindex",
            query: ["need_user": "1"],
            signed: false,
            userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            cookie: credentials.cookieHeader
        )
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TiebaError.badResponse
        }
        if let message = root["error"] as? String, !message.isEmpty {
            throw TiebaError.server(code: 4, message: message)
        }
        guard let payload = root["data"] as? [String: Any] else {
            throw TiebaError.badResponse
        }

        let loginText = Self.stringValue(payload["is_login"])
        let isLogin = (payload["is_login"] as? Bool)
            ?? (!loginText.isEmpty && loginText != "0" && loginText.lowercased() != "false")
        guard isLogin else {
            throw TiebaError.server(code: 4, message: "登录已失效，请重新登录")
        }

        let uid = Self.stringValue(payload["uid"]).isEmpty
            ? Self.stringValue(payload["id"])
            : Self.stringValue(payload["uid"])
        let name = Self.stringValue(payload["name_show"]).isEmpty
            ? Self.stringValue(payload["name"])
            : Self.stringValue(payload["name_show"])
        let portrait = Self.stringValue(payload["portrait"])
        let tbs = Self.stringValue(payload["tbs"]).isEmpty
            ? Self.stringValue(payload["itb_tbs"])
            : Self.stringValue(payload["tbs"])
        return TiebaUser(
            id: uid,
            name: name,
            portrait: portrait.isEmpty ? nil : portrait,
            tbs: tbs.isEmpty ? nil : tbs
        )
    }

    // MARK: - JSON 映射（字段名以线上返回为准）

    static func parseThreadList(_ data: Data, forum: String? = nil) throws -> [ForumThread] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TiebaError.badResponse
        }
        let code = intValue(root["error_code"])
        guard code == 0 else {
            throw TiebaError.server(code: code, message: stringValue(root["error_msg"]))
        }
        guard let list = root["thread_list"] as? [[String: Any]] else {
            return []
        }

        var threads: [ForumThread] = []
        for raw in list {
            let tid = int64Value(raw["tid"])
            guard tid > 0 else { continue }
            let title = stringValue(raw["title"])
            guard !title.isEmpty else { continue }

            let author = raw["author"] as? [String: Any]
            let authorID = int64Value(raw["author_id"])

            var name = author.map { stringValue($0["name_show"]) } ?? ""
            if name.isEmpty, let author {
                name = stringValue(author["name"])
            }
            if name.isEmpty {
                name = stringValue(raw["author_name"])
            }

            var portrait: String?
            if let author {
                let value = stringValue(author["portrait"])
                portrait = value.isEmpty ? nil : value
            }

            var abstract = stringValue(raw["abstract"])
            if abstract.isEmpty, let blocks = raw["abstract"] as? [[String: Any]] {
                abstract = blocks.map { stringValue($0["text"]) }.joined()
            }
            abstract = abstract
                .replacingOccurrences(of: "<br/>", with: "\n")
                .replacingOccurrences(of: "<br>", with: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            var images: [TiebaImage] = []
            if let media = raw["media"] as? [[String: Any]] {
                for (index, item) in media.enumerated() {
                    let thumb = firstNonEmpty(item["src_pic"], item["big_pic"], item["url"])
                    let full = firstNonEmpty(item["origin_pic"], item["big_pic"], item["url"], item["src_pic"])
                    guard !thumb.isEmpty || !full.isEmpty else { continue }
                    images.append(TiebaImage(
                        id: "\(tid)-\(index)",
                        thumbnail: URL(string: thumb.isEmpty ? full : thumb),
                        original: URL(string: full.isEmpty ? thumb : full),
                        width: intValue(item["width"]),
                        height: intValue(item["height"])
                    ))
                }
            }

            let seconds = int64Value(raw["last_time_int"])
            let hasVideoInfo = raw["video_info"] != nil && !(raw["video_info"] is NSNull)
            threads.append(ForumThread(
                id: tid,
                title: title,
                authorID: authorID,
                authorName: name,
                portrait: portrait,
                replyCount: intValue(raw["reply_num"]),
                viewCount: intValue(raw["view_num"]),
                isTop: stringValue(raw["is_top"]) == "1",
                isGood: stringValue(raw["is_good"]) == "1",
                lastReplyAt: seconds > 0 ? Date(timeIntervalSince1970: TimeInterval(seconds)) : nil,
                abstractText: abstract,
                previewImages: images,
                forumName: forum,
                hasVideo: hasVideoInfo || stringValue(raw["is_video"]) == "1"
            ))
        }
        return threads
    }

    // MARK: - 类型兜底：贴吧同一个字段经常一会儿数字一会儿字符串

    static func stringValue(_ any: Any?) -> String {
        if let value = any as? String { return value }
        if let value = any as? NSNumber { return value.stringValue }
        return ""
    }

    static func firstNonEmpty(_ values: Any?...) -> String {
        for value in values {
            let text = stringValue(value)
            if !text.isEmpty { return text }
        }
        return ""
    }

    static func intValue(_ any: Any?) -> Int {
        if let value = any as? Int { return value }
        if let value = any as? String { return Int(value) ?? 0 }
        if let value = any as? NSNumber { return value.intValue }
        return 0
    }

    static func int64Value(_ any: Any?) -> Int64 {
        if let value = any as? Int64 { return value }
        if let value = any as? Int { return Int64(value) }
        if let value = any as? String { return Int64(value) ?? 0 }
        if let value = any as? NSNumber { return value.int64Value }
        return 0
    }
}
