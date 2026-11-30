import Foundation

/// 贴吧登录态。BDUSS 是核心凭证，STOKEN/BAIDUID 用于部分写接口和风控。
public struct TiebaCredentials: Codable, Hashable, Sendable {
    public var bduss: String
    public var stoken: String
    public var baiduid: String
    public var tbs: String
    public var uid: String
    public var name: String
    public var portrait: String

    public init(
        bduss: String,
        stoken: String = "",
        baiduid: String = "",
        tbs: String = "",
        uid: String = "",
        name: String = "",
        portrait: String = ""
    ) {
        self.bduss = bduss
        self.stoken = stoken
        self.baiduid = baiduid
        self.tbs = tbs
        self.uid = uid
        self.name = name
        self.portrait = portrait
    }

    public var isUsable: Bool {
        !bduss.isEmpty
    }

    /// 贴吧 web 系接口（/mo/q/...、/c/f/frs/page）靠 Cookie 认人。
    public var cookieHeader: String {
        var parts = ["BDUSS=\(bduss)"]
        if !stoken.isEmpty {
            parts.append("STOKEN=\(stoken)")
        }
        if !baiduid.isEmpty {
            parts.append("BAIDUID=\(baiduid)")
        }
        parts.append("ka=open")
        return parts.joined(separator: "; ")
    }
}
