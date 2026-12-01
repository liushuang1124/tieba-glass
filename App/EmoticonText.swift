import Foundation
import SwiftUI
import UIKit

/// 贴吧正文里的表情是 `image_emoticon33` 这种编码，直接当文字渲染就是乱码。
/// 这里把它拆出来，换成 tb2 的官方表情图，图片没加载完就先不显示编码。
struct EmoticonText: View {
    let text: String
    let font: Font
    var lineSpacing: CGFloat = 0

    @State private var images: [String: UIImage] = [:]

    private enum Token {
        case text(String)
        case emoticon(String)
    }

    var body: some View {
        composed
            .font(font)
            .lineSpacing(lineSpacing)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .task(id: text) {
                await loadEmoticons()
            }
    }

    private var composed: Text {
        Self.parse(text).reduce(Text("")) { partial, token in
            switch token {
            case let .text(value):
                return partial + Text(value)
            case let .emoticon(code):
                if let image = images[code] {
                    return partial + Text(Image(uiImage: image))
                }
                return partial
            }
        }
    }

    private func loadEmoticons() async {
        let codes = Set(Self.parse(text).compactMap { token -> String? in
            if case let .emoticon(code) = token {
                return code
            }
            return nil
        })
        guard !codes.isEmpty else { return }

        var loaded = images
        for code in codes where loaded[code] == nil {
            guard let url = URL(string: "https://tb2.bdstatic.com/tb/editor/images/client/image_emoticon\(code).png") else {
                continue
            }
            if let image = await ImagePipeline.shared.image(for: url, targetSize: CGSize(width: 22, height: 22)) {
                loaded[code] = image
            }
        }
        images = loaded
    }

    private static func parse(_ text: String) -> [Token] {
        guard let regex = try? NSRegularExpression(pattern: "image_emoticon(\\d+)") else {
            return [.text(text)]
        }
        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        guard !matches.isEmpty else { return [.text(text)] }

        var tokens: [Token] = []
        var cursor = 0
        for match in matches {
            if match.range.location > cursor {
                let plain = nsText.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
                tokens.append(.text(plain))
            }
            tokens.append(.emoticon(nsText.substring(with: match.range(at: 1))))
            cursor = match.range.location + match.range.length
        }
        if cursor < nsText.length {
            tokens.append(.text(nsText.substring(from: cursor)))
        }
        return tokens
    }
}
