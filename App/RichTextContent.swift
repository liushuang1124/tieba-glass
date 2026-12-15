import Foundation
import SwiftUI
import TiebaKit

/// 正文渲染：普通文本（含贴吧表情）和代码块分开处理。
struct RichTextContent: View {
    let text: String
    let font: Font
    var lineSpacing: CGFloat = 0

    private enum Segment {
        case text(String)
        case code(String)
    }

    private let segments: [Segment]
    private static let codeRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: "(?s)```[a-zA-Z0-9_+\\-]*\\n?(.*?)```|\\[code\\](.*?)\\[/code\\]|<pre[^>]*>(.*?)</pre>"
    )

    init(text: String, font: Font, lineSpacing: CGFloat = 0) {
        self.text = text
        self.font = font
        self.lineSpacing = lineSpacing
        self.segments = Self.parse(text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(segments.indices, id: \.self) { index in
                switch segments[index] {
                case let .text(value):
                    if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
                        EmoticonText(text: value, font: font, lineSpacing: lineSpacing)
                    }
                case let .code(value):
                    codeBlock(value)
                }
            }
        }
    }

    private func codeBlock(_ code: String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(code)
                .font(.system(size: 13, design: .monospaced))
                .textSelection(.enabled)
                .padding(10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.black.opacity(0.22),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
    }

    private static func parse(_ text: String) -> [Segment] {
        guard let regex = codeRegex else {
            return [.text(text)]
        }
        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        guard !matches.isEmpty else { return [.text(text)] }

        var segments: [Segment] = []
        var cursor = 0
        for match in matches {
            if match.range.location > cursor {
                segments.append(.text(nsText.substring(with: NSRange(
                    location: cursor,
                    length: match.range.location - cursor
                ))))
            }
            for group in 1...3 where match.range(at: group).location != NSNotFound {
                let raw = nsText.substring(with: match.range(at: group))
                segments.append(.code(decodeEntities(raw)))
                break
            }
            cursor = match.range.location + match.range.length
        }
        if cursor < nsText.length {
            segments.append(.text(nsText.substring(from: cursor)))
        }
        return segments
    }

    private static func decodeEntities(_ value: String) -> String {
        value
            .replacingOccurrences(of: "<br/>", with: "\n")
            .replacingOccurrences(of: "<br>", with: "\n")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .newlines)
    }
}
