import CryptoKit
import Foundation

/// 贴吧老接口的 form 签名：按 key 排序后直接拼 "k=v"，再拼 secret，取 MD5 大写。
/// 已用 Python 原型对线上接口验证（tiebakit.py）。
public enum TiebaSigner {
    public static let secret = "tiebaclient!!!"

    public static func sign(_ fields: [String: String], secret: String = TiebaSigner.secret) -> String {
        // 必须按 key 排序后拼 "k=v"，再整体拼 secret；不能按 "k=v" 字符串排序，
        // 否则遇到 k 是另一个 k 的前缀时会和官方算法分叉。
        let raw = fields.keys.sorted().map { "\($0)=\(fields[$0] ?? "")" }.joined()
        let digest = Insecure.MD5.hash(data: Data((raw + secret).utf8))
        return digest.map { String(format: "%02X", $0) }.joined()
    }
}
