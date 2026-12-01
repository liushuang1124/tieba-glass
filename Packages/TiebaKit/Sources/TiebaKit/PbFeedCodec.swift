import Foundation

/// 首页「推荐」流：`/c/f/excellent/personalized?cmd=309264`。
/// 字段号来自 Protos/Personalized.proto、ThreadInfo.proto、Media.proto、Abstract.proto。
/// 匿名就能拿到 11 条推荐（已用 Python 原型线上验证）。
enum PbFeedCodec {

    static func encodeRequest(
        page: Int,
        loadType: Int,
        identity: TiebaClientIdentity,
        credentials: TiebaCredentials?
    ) -> Data {
        var common = ProtoWriter()
        PbPageCodec.encodeCommon(identity, credentials: credentials, into: &common)

        var data = ProtoWriter()
        data.field(1, bytes: common.data)          // common
        data.field(2, varint: 0)                   // tag_code
        data.field(3, varint: 0)                   // need_tags
        data.field(4, varint: UInt64(loadType))    // load_type
        data.field(5, varint: 11)                  // page_thread_count
        data.field(6, varint: UInt64(page))        // pn
        data.field(7, varint: 0)                   // sug_count
        data.field(8, varint: UInt64(identity.screenWidth))
        data.field(9, varint: UInt64(identity.screenHeight))
        data.field(10, double: identity.screenScale)
        data.field(11, varint: 1)                  // q_type
        data.field(22, varint: 0)                  // need_forumlist
        data.field(23, varint: 1)                  // new_net_type
        data.field(26, varint: 0)                  // pre_ad_thread_count
        data.field(27, varint: 0)                  // new_install
        data.field(28, varint: 0)                  // request_times

        var root = ProtoWriter()
        root.field(1, bytes: data.data)
        return root.data
    }

    static func decode(_ data: Data) throws -> [ForumThread] {
        let root = ProtoReader.parse(data)
        let error = root.message(1)
        let code = error.int(1)
        if code != 0 {
            let message = error.string(3).isEmpty ? error.string(2) : error.string(3)
            throw TiebaError.server(code: code, message: message)
        }

        let payload = root.message(2)
        var threads: [ForumThread] = []

        for raw in payload.messages(2) {
            let id = Int64(raw.uint(1))
            let title = raw.string(3)
            guard id > 0, !title.isEmpty else { continue }

            let author = raw.message(18)
            let authorID = Int64(raw.uint(56))
            var name = author.string(4).isEmpty ? author.string(3) : author.string(4)
            if name.isEmpty {
                name = author.string(3)
            }
            let portrait = author.string(5)

            var abstract = ""
            for item in raw.messages(21) {
                abstract += item.string(2)
            }
            abstract = abstract.trimmingCharacters(in: .whitespacesAndNewlines)

            var images: [TiebaImage] = []
            for (index, media) in raw.messages(22).enumerated() {
                let thumb = media.string(8).isEmpty ? media.string(3) : media.string(8)
                let big = media.string(3).isEmpty ? media.string(8) : media.string(3)
                let origin = media.string(15).isEmpty ? big : media.string(15)
                guard !thumb.isEmpty || !origin.isEmpty else { continue }
                images.append(TiebaImage(
                    id: "feed-\(id)-\(index)",
                    thumbnail: URL(string: thumb.isEmpty ? origin : thumb),
                    original: URL(string: origin),
                    width: media.int(10),
                    height: media.int(11)
                ))
            }

            let lastTime = TimeInterval(raw.uint(7))
            threads.append(ForumThread(
                id: id,
                title: title,
                authorID: authorID,
                authorName: name,
                portrait: portrait.isEmpty ? nil : portrait,
                replyCount: raw.int(4),
                viewCount: raw.int(5),
                isTop: raw.int(9) == 1,
                isGood: raw.int(10) == 1,
                lastReplyAt: lastTime > 0 ? Date(timeIntervalSince1970: lastTime) : nil,
                abstractText: abstract,
                previewImages: images,
                forumName: raw.string(28).isEmpty ? nil : raw.string(28),
                hasVideo: !raw.message(79).isEmpty
            ))
        }
        return threads
    }
}
