import Foundation

/// 楼中楼：`/c/f/pb/floor?cmd=302002`，字段号来自 Protos/PbFloor/*.proto。
/// 已用 Python 原型线上验证（匿名可读）。
enum PbFloorCodec {

    static func encodeRequest(
        threadID: Int64,
        postID: Int64,
        page: Int,
        identity: TiebaClientIdentity,
        credentials: TiebaCredentials?
    ) -> Data {
        var common = ProtoWriter()
        PbPageCodec.encodeCommon(identity, credentials: credentials, into: &common)

        var data = ProtoWriter()
        data.field(1, varint: UInt64(threadID))       // kz
        data.field(2, varint: UInt64(postID))         // pid
        data.field(4, varint: UInt64(page))           // pn
        data.field(5, varint: UInt64(identity.screenWidth))
        data.field(6, varint: UInt64(identity.screenHeight))
        data.field(7, double: identity.screenScale)
        data.field(9, bytes: common.data)             // common
        data.field(10, varint: 0)                     // is_comm_reverse
        data.field(11, varint: 0)                     // forum_id
        data.field(15, varint: 0)                     // ori_ugc_type

        var root = ProtoWriter()
        root.field(1, bytes: data.data)
        return root.data
    }

    static func decode(_ data: Data) throws -> [TiebaSubPost] {
        let root = ProtoReader.parse(data)
        let error = root.message(1)
        let code = error.int(1)
        if code != 0 {
            let message = error.string(3).isEmpty ? error.string(2) : error.string(3)
            throw TiebaError.server(code: code, message: message)
        }

        let payload = root.message(2)
        var posts: [TiebaSubPost] = []

        for raw in payload.messages(4) {
            let id = Int64(raw.uint(1))
            guard id > 0 else { continue }

            let author = raw.message(7)
            let name = author.string(4).isEmpty ? author.string(3) : author.string(4)
            let portrait = author.string(5)

            var text = ""
            for content in raw.messages(2) {
                text += content.string(2)
            }
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)

            let seconds = TimeInterval(raw.uint(3))
            posts.append(TiebaSubPost(
                id: id,
                authorName: name,
                portrait: portrait.isEmpty ? nil : portrait,
                createdAt: seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil,
                text: text
            ))
        }
        return posts
    }
}
