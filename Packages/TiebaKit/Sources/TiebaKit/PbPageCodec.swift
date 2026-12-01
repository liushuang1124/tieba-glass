import Foundation

/// 客户端身份参数。`X-App-*` 那套在贴吧这边对应 `CommonRequest` 里的设备字段，
/// 匿名请求也必须有；字段号来自 Protos/CommonRequest.proto。
public struct TiebaClientIdentity: Sendable {
    public var clientID: String
    public var timestamp: Int64
    public var screenWidth: Int
    public var screenHeight: Int
    public var screenScale: Double
    public var osVersion: String
    public var model: String

    public init(
        clientID: String = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(),
        timestamp: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        screenWidth: Int = 1170,
        screenHeight: Int = 2532,
        screenScale: Double = 3.0,
        osVersion: String = "26.0",
        model: String = "iPhone"
    ) {
        self.clientID = clientID
        self.timestamp = timestamp
        self.screenWidth = screenWidth
        self.screenHeight = screenHeight
        self.screenScale = screenScale
        self.osVersion = osVersion
        self.model = model
    }
}

/// PbPageRequest 的编码 / PbPageResponse 的解码。
/// 字段号和 Python 原型（tiebakit.py）逐一对齐，单元测试里有黄金字节样本。
enum PbPageCodec {

    // MARK: - 请求

    static func encodeRequest(
        threadID: Int64,
        page: Int,
        sort: Int,
        identity: TiebaClientIdentity,
        credentials: TiebaCredentials? = nil
    ) -> Data {
        var common = ProtoWriter()
        encodeCommon(identity, credentials: credentials, into: &common)

        var payload = ProtoWriter()
        payload.field(2, varint: 0)                       // mark
        payload.field(4, varint: UInt64(threadID))        // kz = tid
        payload.field(5, varint: 0)                       // lz = 只看楼主
        payload.field(6, varint: UInt64(sort))            // r  = 排序
        payload.field(8, varint: 1)                       // with_floor
        payload.field(9, varint: 4)                       // floor_rn
        payload.field(13, varint: 15)                     // rn = 每页楼层数
        payload.field(14, varint: UInt64(identity.screenWidth))
        payload.field(15, varint: UInt64(identity.screenHeight))
        payload.field(16, double: identity.screenScale)
        payload.field(17, varint: 2)                      // q_type
        payload.field(18, varint: UInt64(page))           // pn
        payload.field(25, bytes: common.data)             // common
        payload.field(56, varint: 0)                      // forum_id
        payload.field(74, varint: 1)                      // floor_sort_type
        payload.field(75, varint: 2)                      // source_type

        var root = ProtoWriter()
        root.field(1, bytes: payload.data)
        return root.data
    }

    static func encodeCommon(
        _ identity: TiebaClientIdentity,
        credentials: TiebaCredentials?,
        into writer: inout ProtoWriter
    ) {
        writer.field(1, varint: 2)                          // _client_type
        writer.field(2, string: "12.52.1.0")                // _client_version
        writer.field(3, string: identity.clientID)          // _client_id
        writer.field(6, string: "1020031h")                 // from
        writer.field(7, string: identity.clientID)          // cuid
        writer.field(8, varint: UInt64(identity.timestamp)) // _timestamp
        writer.field(9, string: identity.model)             // model
        writer.field(12, varint: 1)                         // net_type
        writer.field(24, string: "1.0.3")                   // pversion
        writer.field(25, string: identity.osVersion)        // _os_version
        writer.field(26, string: "Apple")                   // brand
        writer.field(32, string: identity.clientID)         // cuid_galaxy2
        writer.field(37, varint: UInt64(identity.screenWidth))   // scr_w
        writer.field(38, varint: UInt64(identity.screenHeight))  // scr_h
        writer.field(39, double: identity.screenScale)      // scr_dip
        writer.field(40, varint: 0)                         // q_type
        writer.field(41, varint: 0)                         // is_teenager
        writer.field(62, string: "tieba/12.52.1.0")         // user_agent
        writer.field(63, varint: 1)                         // personalized_rec_switch

        // 登录态：BDUSS / tbs / stoken（字段号见 CommonRequest.proto）
        if let credentials, credentials.isUsable {
            writer.field(10, string: credentials.bduss)
            writer.field(11, string: credentials.tbs)
            writer.field(30, string: credentials.stoken)
        }
    }

    // MARK: - 响应

    static func decodePage(_ data: Data) throws -> TiebaThreadPage {
        let root = ProtoReader.parse(data)
        let error = root.message(1)
        let code = error.int(1)
        if code != 0 {
            let message = error.string(3).isEmpty ? error.string(2) : error.string(3)
            throw TiebaError.server(code: code, message: message)
        }

        let payload = root.message(2)
        guard !payload.isEmpty else { throw TiebaError.badResponse }

        let forumMessage = payload.message(2)
        let forumName = forumMessage.string(2)
        let forumID = Int64(forumMessage.uint(1))
        let pageInfo = payload.message(3)
        let thread = payload.message(8)

        // 楼层里的 author 只带 id，昵称在顶层 user_list 里，必须 join。
        var users: [Int64: (name: String, portrait: String)] = [:]
        for user in payload.messages(13) {
            let uid = Int64(user.uint(2))
            let name = user.string(4).isEmpty ? user.string(3) : user.string(4)
            users[uid] = (name, user.string(5))
        }

        var posts: [TiebaPost] = []
        for raw in payload.messages(6) {
            if let post = parsePost(raw, users: users) {
                posts.append(post)
            }
        }

        // 楼主内容有时单独放在 first_floor_post(38)，post_list 从 2 楼开始，
        // 不合并就会出现「点进去只有回复、没有正文」。
        if let first = parsePost(payload.message(38), users: users),
           posts.contains(where: { $0.id == first.id }) == false {
            posts.insert(first, at: 0)
        }

        // 再兜底：用 thread.firstPostContent(142) 拼主楼
        if posts.contains(where: { $0.floor == 1 }) == false {
            let contents = thread.messages(142)
            if !contents.isEmpty {
                let author = thread.message(18)
                let authorID = Int64(thread.uint(56))
                var name = author.string(4).isEmpty ? author.string(3) : author.string(4)
                var portrait = author.string(5)
                if name.isEmpty, let cached = users[authorID] {
                    name = cached.name
                    portrait = cached.portrait
                }
                let threadID = Int64(thread.uint(1))
                let firstPostID = Int64(thread.uint(40))
                let pid = firstPostID > 0 ? firstPostID : threadID
                let created = TimeInterval(thread.uint(45))
                posts.insert(TiebaPost(
                    id: pid,
                    floor: 1,
                    authorID: authorID,
                    authorName: name,
                    portrait: portrait.isEmpty ? nil : portrait,
                    createdAt: created > 0 ? Date(timeIntervalSince1970: created) : nil,
                    blocks: blocks(from: contents, pid: pid),
                    subPostCount: 0
                ), at: 0)
            }
        }

        // 还有一种情况：1 楼在 post_list 里但 content 为空，正文在 thread.firstPostContent
        if let index = posts.firstIndex(where: { $0.floor == 1 }), posts[index].blocks.isEmpty {
            let contents = thread.messages(142)
            if !contents.isEmpty {
                let existing = posts[index]
                posts[index] = TiebaPost(
                    id: existing.id,
                    floor: 1,
                    authorID: existing.authorID,
                    authorName: existing.authorName,
                    portrait: existing.portrait,
                    createdAt: existing.createdAt,
                    blocks: blocks(from: contents, pid: existing.id),
                    subPostCount: existing.subPostCount
                )
            }
        }

        // 接口返回是倒序（15、14……1），楼主在最后；按楼层升序排，1 楼在最上面
        posts.sort { $0.floor < $1.floor }

        let currentPage = pageInfo.int(3)
        let totalPage = pageInfo.int(5)
        let hasMore = pageInfo.int(6) == 1 || (totalPage > 0 && currentPage < totalPage)

        return TiebaThreadPage(
            forumName: forumName,
            forumID: forumID > 0 ? forumID : nil,
            title: thread.string(3),
            posts: posts,
            currentPage: currentPage,
            totalPage: totalPage,
            hasMore: hasMore
        )
    }

    private static func parsePost(
        _ raw: [ProtoField],
        users: [Int64: (name: String, portrait: String)]
    ) -> TiebaPost? {
        let pid = Int64(raw.uint(1))
        guard pid > 0 else { return nil }

        let authorID = Int64(raw.uint(19))
        let author = raw.message(23)
        var name = author.string(4).isEmpty ? author.string(3) : author.string(4)
        var portrait = author.string(5)
        if name.isEmpty, let cached = users[authorID] {
            name = cached.name
            portrait = cached.portrait
        }

        let seconds = TimeInterval(raw.uint(4))
        return TiebaPost(
            id: pid,
            floor: raw.int(3),
            authorID: authorID,
            authorName: name,
            portrait: portrait.isEmpty ? nil : portrait,
            createdAt: seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil,
            blocks: blocks(from: raw.messages(5), pid: pid),
            subPostCount: raw.int(13)
        )
    }

    private static func blocks(from contents: [[ProtoField]], pid: Int64) -> [PostBlock] {
        var blocks: [PostBlock] = []
        for content in contents {
            let text = content.string(2)
            if !text.isEmpty {
                blocks.append(.text(text))
            }
            let thumb = content.string(4)
            let big = content.string(6)
            let origin = content.string(25)
            if !thumb.isEmpty || !big.isEmpty || !origin.isEmpty {
                let thumbnail = URL(string: thumb.isEmpty ? big : thumb)
                let full = URL(string: origin.isEmpty ? (big.isEmpty ? thumb : big) : origin)
                blocks.append(.image(TiebaImage(
                    id: "\(pid)-\(blocks.count)",
                    thumbnail: thumbnail,
                    original: full,
                    width: content.int(18),
                    height: content.int(19)
                )))
            }
        }
        return blocks
    }
}
