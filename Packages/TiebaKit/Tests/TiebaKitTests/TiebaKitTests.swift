import XCTest
@testable import TiebaKit

final class TiebaKitTests: XCTestCase {

    // MARK: - 签名

    func testSignerMatchesGoldenVector() {
        let fields = [
            "kw": "ios",
            "pn": "1",
            "rn": "30",
            "_client_type": "2",
            "_client_version": "12.64.1.1"
        ]
        XCTAssertEqual(TiebaSigner.sign(fields), "82686D73FB15464FF118340A8A8284AC")
    }

    // MARK: - 请求编码（与 Python 原型逐字节一致）

    func testPbPageRequestMatchesGoldenBytes() {
        let identity = TiebaClientIdentity(
            clientID: "0123456789abcdef0123456789abcdef",
            timestamp: 1_796_071_800_000,
            screenWidth: 1170,
            screenHeight: 2532,
            screenScale: 3.0,
            osVersion: "26.0",
            model: "iPhone"
        )
        let data = PbPageCodec.encodeRequest(threadID: 123_456, page: 1, sort: 1, identity: identity)
        let hex = data.map { String(format: "%02x", $0) }.joined()
        let golden = "0a8602100020c0c4072800300140014804680f70920978e41381010000000000000840880102900101ca01d3010802120931322e35322e312e301a203031323334353637383961626364656630313233343536373839616263646566320831303230303331683a20303132333435363738396162636465663031323334353637383961626364656640c0f9e2f1a2344a066950686f6e656001c20105312e302e33ca010432362e30d201054170706c658202203031323334353637383961626364656630313233343536373839616263646566a8029209b002e413b9020000000000000840c00200c80200f2030f74696562612f31322e35322e312e30f80301c00300d00401d80402"
        XCTAssertEqual(hex, golden)
    }

    // MARK: - 正文解码

    func testDecodeSyntheticPage() throws {
        var forum = ProtoWriter()
        forum.field(1, varint: 123)
        forum.field(2, string: "iphone")

        var page = ProtoWriter()
        page.field(3, varint: 1)
        page.field(5, varint: 2)
        page.field(6, varint: 1)

        var thread = ProtoWriter()
        thread.field(1, varint: 999)
        thread.field(3, string: "标题")

        var user = ProtoWriter()
        user.field(2, varint: 42)
        user.field(3, string: "name")
        user.field(4, string: "昵称")
        user.field(5, string: "portrait-token")

        var author = ProtoWriter()
        author.field(2, varint: 42)

        var text = ProtoWriter()
        text.field(1, varint: 0)
        text.field(2, string: "hello")

        var image = ProtoWriter()
        image.field(1, varint: 3)
        image.field(4, string: "https://x/thumb.jpg")
        image.field(25, string: "https://x/full.jpg")
        image.field(18, varint: 800)
        image.field(19, varint: 600)

        var postMessage = ProtoWriter()
        postMessage.field(1, varint: 555)
        postMessage.field(3, varint: 2)
        postMessage.field(4, varint: 1_700_000_000)
        postMessage.field(5, bytes: text.data)
        postMessage.field(5, bytes: image.data)
        postMessage.field(13, varint: 3)
        postMessage.field(19, varint: 42)
        postMessage.field(23, bytes: author.data)
        postMessage.field(46, varint: 999)

        var data = ProtoWriter()
        data.field(2, bytes: forum.data)
        data.field(3, bytes: page.data)
        data.field(6, bytes: postMessage.data)
        data.field(8, bytes: thread.data)
        data.field(13, bytes: user.data)

        var error = ProtoWriter()
        error.field(1, varint: 0)

        var root = ProtoWriter()
        root.field(1, bytes: error.data)
        root.field(2, bytes: data.data)

        let decoded = try PbPageCodec.decodePage(root.data)
        XCTAssertEqual(decoded.forumName, "iphone")
        XCTAssertEqual(decoded.title, "标题")
        XCTAssertEqual(decoded.currentPage, 1)
        XCTAssertEqual(decoded.totalPage, 2)
        XCTAssertTrue(decoded.hasMore)
        XCTAssertEqual(decoded.posts.count, 1)

        let post = try XCTUnwrap(decoded.posts.first)
        XCTAssertEqual(post.floor, 2)
        XCTAssertEqual(post.id, 555)
        XCTAssertEqual(post.authorName, "昵称")
        XCTAssertEqual(post.subPostCount, 3)
        XCTAssertEqual(post.blocks.count, 2)

        guard case let .image(media) = post.blocks[1] else {
            return XCTFail("第二个 block 应该是图片")
        }
        XCTAssertEqual(media.width, 800)
        XCTAssertEqual(media.height, 600)
        XCTAssertEqual(media.aspectRatio, 4.0 / 3.0, accuracy: 0.001)
        XCTAssertEqual(media.original?.absoluteString, "https://x/full.jpg")
    }

    // MARK: - 吧页 JSON 映射

    func testParseThreadList() throws {
        let json = """
        {
          "error_code": 0,
          "thread_list": [
            {
              "tid": 111,
              "title": "测试帖",
              "author": {"name_show": "作者A", "portrait": "p1"},
              "author_id": 9,
              "reply_num": 12,
              "view_num": 345,
              "is_top": "1",
              "is_good": "0",
              "last_time_int": 1700000000,
              "abstract": "第一行<br/>第二行",
              "media": [{"src_pic": "https://x/t.jpg", "origin_pic": "https://x/o.jpg", "width": 800, "height": 1200}]
            }
          ]
        }
        """
        let threads = try TiebaClient.parseThreadList(Data(json.utf8))
        XCTAssertEqual(threads.count, 1)

        let thread = try XCTUnwrap(threads.first)
        XCTAssertEqual(thread.id, 111)
        XCTAssertEqual(thread.title, "测试帖")
        XCTAssertEqual(thread.authorName, "作者A")
        XCTAssertEqual(thread.replyCount, 12)
        XCTAssertEqual(thread.viewCount, 345)
        XCTAssertTrue(thread.isTop)
        XCTAssertFalse(thread.isGood)
        XCTAssertEqual(thread.abstractText, "第一行\n第二行")
        XCTAssertEqual(thread.previewImages.count, 1)
        XCTAssertEqual(thread.previewImages[0].aspectRatio, 2.0 / 3.0, accuracy: 0.001)
    }
}
