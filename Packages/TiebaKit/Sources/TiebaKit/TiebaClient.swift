import Foundation

/// 贴吧 API 门面。当前只实现只读浏览：
/// - `forumThreads` 吧页帖子列表（旧 form 通道）
/// - `threadPage`   帖子正文（multipart + protobuf）
public struct TiebaClient: Sendable {
    public var identity: TiebaClientIdentity
    public var transport: TiebaTransport
    public var stoken: String?

    public init(
        identity: TiebaClientIdentity = TiebaClientIdentity(),
        transport: TiebaTransport = TiebaTransport(),
        stoken: String? = nil
    ) {
        self.identity = identity
        self.transport = transport
        self.stoken = stoken
    }

    public func forumThreads(forum: String, page: Int) async throws -> [ForumThread] {
        let query: [String: String] = [
            "_client_version": "12.64.1.1",
            "_client_type": "2",
            "model": "Pixel",
            "net_type": "1",
            "kw": forum,
            "pn": String(page),
            "rn": "30"
        ]
        let data = try await transport.getJSON(
            host: "https://tiebac.baidu.com",
            path: "/c/f/frs/page",
            query: query,
            signed: true,
            // 这个 UA 是在线上验证过的组合（tiebakit.py 的 form 通道）。
            userAgent: "bdtb for Android 7.2.0.0"
        )
        return try Self.parseThreadList(data)
    }

    public func threadPage(threadID: Int64, page: Int) async throws -> TiebaThreadPage {
        let payload = PbPageCodec.encodeRequest(
            threadID: threadID,
            page: page,
            sort: 1,
            identity: identity
        )
        let data = try await transport.postProtobuf(
            host: "https://tieba.baidu.com",
            path: "/c/f/pb/page",
            query: ["cmd": "302001", "format": "protobuf"],
            payload: payload,
            stoken: stoken
        )
        return try PbPageCodec.decodePage(data)
    }

    // MARK: - JSON 映射（字段名以线上返回为准）

    static func parseThreadList(_ data: Data) throws -> [ForumThread] {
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
                previewImages: images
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
