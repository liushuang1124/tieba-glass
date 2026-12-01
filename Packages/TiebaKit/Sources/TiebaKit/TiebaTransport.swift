import Foundation

/// 网络层：三条通道对应贴吧的三套协议。
/// - `getJSON`      旧版 form 通道（带 MD5 sign），吧页列表
/// - `postProtobuf` 新版 multipart + protobuf 通道，帖子正文
public struct TiebaTransport: Sendable {
    public var userAgent: String
    public var timeout: TimeInterval

    public init(userAgent: String = "tieba/12.52.1.0", timeout: TimeInterval = 20) {
        self.userAgent = userAgent
        self.timeout = timeout
    }

    func getJSON(
        host: String,
        path: String,
        query: [String: String],
        signed: Bool,
        userAgent: String? = nil,
        cookie: String? = nil
    ) async throws -> Data {
        var items = query
        if signed {
            items["sign"] = TiebaSigner.sign(items)
        }
        guard var components = URLComponents(string: host + path) else {
            throw TiebaError.badResponse
        }
        components.queryItems = items.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components.url else { throw TiebaError.badResponse }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(userAgent ?? self.userAgent, forHTTPHeaderField: "User-Agent")
        if let cookie, !cookie.isEmpty {
            request.setValue(cookie, forHTTPHeaderField: "Cookie")
        }
        return try await send(request)
    }

    func postForm(
        host: String,
        path: String,
        fields: [String: String],
        headers: [String: String] = [:],
        signing: Bool = false
    ) async throws -> Data {
        var allFields = fields
        if signing {
            allFields["sign"] = TiebaSigner.sign(allFields)
        }
        guard let url = URL(string: host + path) else {
            throw TiebaError.badResponse
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }

        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?")
        func escape(_ value: String) -> String {
            value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
        }
        request.httpBody = allFields
            .map { "\(escape($0.key))=\(escape($0.value))" }
            .joined(separator: "&")
            .data(using: .utf8)
        return try await send(request)
    }

    func postProtobuf(
        host: String,
        path: String,
        query: [String: String],
        payload: Data,
        stoken: String?,
        cookie: String? = nil,
        headers: [String: String] = [:]
    ) async throws -> Data {
        guard var components = URLComponents(string: host + path) else {
            throw TiebaError.badResponse
        }
        components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components.url else { throw TiebaError.badResponse }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(TiebaMultipart.boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if let cookie, !cookie.isEmpty {
            request.setValue(cookie, forHTTPHeaderField: "Cookie")
        }
        headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        request.httpBody = TiebaMultipart.body(payload: payload, stoken: stoken)
        return try await send(request)
    }

    private func send(_ request: URLRequest) async throws -> Data {
        var request = request
        request.timeoutInterval = timeout
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw TiebaError.badResponse
            }
            guard (200..<300).contains(http.statusCode) else {
                throw TiebaError.http(http.statusCode)
            }
            return data
        } catch let error as TiebaError {
            throw error
        } catch {
            throw TiebaError.transport(error.localizedDescription)
        }
    }
}

enum TiebaMultipart {
    /// 官方客户端用的边界，服务端认这个格式；换成随机值也能过，但没必要冒险。
    static let boundary = "--------7da3d81520810*"

    static func body(payload: Data, stoken: String?) -> Data {
        var body = Data()
        func append(_ text: String) {
            body.append(Data(text.utf8))
        }

        if let stoken, !stoken.isEmpty {
            append("--\(boundary)\r\n")
            append("Content-Disposition: form-data; name=\"stoken\"\r\n\r\n")
            append("\(stoken)\r\n")
        }

        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"data\"; filename=\"file\"\r\n")
        append("Content-Type: application/octet-stream\r\n\r\n")
        body.append(payload)
        append("\r\n")
        append("--\(boundary)--\r\n")
        return body
    }
}
