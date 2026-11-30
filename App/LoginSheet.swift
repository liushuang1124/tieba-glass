import SwiftUI
import TiebaKit
import UIKit
import WebKit

/// 登录面板：默认走百度网页登录，从 WKWebView 的 cookie 里抓 BDUSS；
/// 网页被风控/打不开时，可以切到「手动导入」，粘贴浏览器里的 BDUSS。
struct LoginSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var manualMode = false
    @State private var manualText = ""
    @State private var errorText: String?

    let onLogin: (TiebaCredentials) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if manualMode {
                    manualForm
                } else {
                    LoginWebView { credentials in
                        onLogin(credentials)
                        dismiss()
                    }
                    .ignoresSafeArea(edges: .bottom)
                }
            }
            .navigationTitle("登录贴吧")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(manualMode ? "网页登录" : "手动导入") {
                        manualMode.toggle()
                    }
                }
            }
        }
    }

    private var manualForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("在浏览器登录 tieba.baidu.com，从 Cookie 里复制 BDUSS（或整段 Cookie），粘贴到这里。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                TextField("BDUSS=...", text: $manualText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(4...8)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                HStack {
                    Button("从剪贴板粘贴") {
                        manualText = UIPasteboard.general.string ?? ""
                    }
                    Spacer()
                    Button("清除") {
                        manualText = ""
                    }
                }
                .font(.footnote)

                if let errorText {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button {
                    guard let bduss = Self.parseBDUSS(manualText) else {
                        errorText = "没识别到 BDUSS，确认复制的是 Cookie 里的 BDUSS 值"
                        return
                    }
                    onLogin(TiebaCredentials(bduss: bduss))
                    dismiss()
                } label: {
                    Text("保存并登录")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Text("BDUSS 等于账号凭证，只会存在本机 Keychain，不会上传到任何第三方服务器。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
        }
    }

    static func parseBDUSS(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let range = trimmed.range(of: "BDUSS=") {
            let rest = trimmed[range.upperBound...]
            let value = rest.split(separator: ";").first.map(String.init) ?? String(rest)
            let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return cleaned.isEmpty ? nil : cleaned
        }
        if trimmed.contains("=") {
            return nil
        }
        return trimmed
    }
}

private struct LoginWebView: UIViewRepresentable {
    let onCredentials: (TiebaCredentials) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCredentials: onCredentials)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        context.coordinator.startPolling(webView)

        if let url = URL(string: "https://wappass.baidu.com/passport/?login&u=https%3A%2F%2Ftieba.baidu.com%2F") {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.stop()
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let onCredentials: (TiebaCredentials) -> Void
        private var timer: Timer?
        private var finished = false

        init(onCredentials: @escaping (TiebaCredentials) -> Void) {
            self.onCredentials = onCredentials
        }

        func startPolling(_ webView: WKWebView) {
            timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak webView, weak self] _ in
                guard let webView, let self else { return }
                self.collect(from: webView)
            }
        }

        func stop() {
            timer?.invalidate()
            timer = nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            collect(from: webView)
        }

        private func collect(from webView: WKWebView) {
            guard !finished else { return }
            webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
                guard let self, !self.finished else { return }

                // 同名的 cookie 可能同时存在于 .baidu.com 和 .tieba.baidu.com，
                // 优先取 tieba 域下的值（STOKEN 在那边）。
                var map: [String: String] = [:]
                for cookie in cookies {
                    if map[cookie.name] == nil || cookie.domain.contains("tieba") {
                        map[cookie.name] = cookie.value
                    }
                }

                guard let bduss = map["BDUSS"], !bduss.isEmpty else { return }
                self.finished = true
                self.stop()

                let credentials = TiebaCredentials(
                    bduss: bduss,
                    stoken: map["STOKEN"] ?? "",
                    baiduid: map["BAIDUID"] ?? ""
                )
                DispatchQueue.main.async {
                    self.onCredentials(credentials)
                }
            }
        }
    }
}
