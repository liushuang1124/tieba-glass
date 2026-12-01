import SwiftUI
import TiebaKit

/// 小缩略图（吧页列表用），固定 1:1，圆角比大图小。
struct MediaThumb: View {
    let image: TiebaImage
    var size: CGFloat = 64

    var body: some View {
        CachedAsyncImage(
            url: image.displayURL(highQuality: SettingsStore.shared.autoHighQuality),
            targetSize: CGSize(width: size, height: size)
        ) { phase in
            if let loaded = phase.image {
                loaded.resizable().scaledToFill()
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// 图片排版，规则对齐贴吧原版：
/// - 1 张：保留原图比例，宽度上限 268pt，超长图收进 0.62、超宽图收进 1.9
/// - 2 张：两列 1:1
/// - 3~9 张：三列 1:1 九宫格
/// - 超过 9 张：只画前 9 张，第 9 张盖 "+N"
struct TiebaMediaGrid: View {
    let images: [TiebaImage]
    let onTap: (TiebaImage) -> Void
    /// 单图最大宽度；传 nil 表示铺满容器（主帖用）。
    var maxImageWidth: CGFloat? = 268

    private var spacing: CGFloat { 5 }

    var body: some View {
        if images.count == 1, let first = images.first {
            single(first)
        } else {
            multi
        }
    }

    private func single(_ image: TiebaImage) -> some View {
        Button {
            onTap(image)
        } label: {
            Color.clear
                .aspectRatio(CGFloat(image.aspectRatio), contentMode: .fit)
                .overlay { RemoteThumb(image: image) }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .frame(maxWidth: maxImageWidth ?? .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    private var multi: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: spacing),
            count: images.count == 2 ? 2 : 3
        )
        return LazyVGrid(columns: columns, spacing: spacing) {
            ForEach(images.prefix(9).indices, id: \.self) { index in
                let image = images[index]
                Button {
                    onTap(image)
                } label: {
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay { RemoteThumb(image: image) }
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(alignment: .bottomTrailing) {
                            if index == 8, images.count > 9 {
                                Text("+\(images.count - 9)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(.black.opacity(0.55), in: Capsule())
                                    .padding(5)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// 主帖专用：单张图片整宽显示，按原始比例完整呈现（scaledToFit，不裁切）。
struct FullWidthImage: View {
    let image: TiebaImage
    let onTap: (TiebaImage) -> Void

    private var ratio: CGFloat {
        let raw = image.pixelAspectRatio ?? 4.0 / 3.0
        return CGFloat(min(max(raw, 0.4), 2.5))
    }

    var body: some View {
        Button {
            onTap(image)
        } label: {
            Color.clear
                .aspectRatio(ratio, contentMode: .fit)
                .overlay {
                    CachedAsyncImage(
                        url: image.displayURL(highQuality: SettingsStore.shared.autoHighQuality),
                        targetSize: CGSize(width: 380, height: 380)
                    ) { phase in
                        if let loaded = phase.image {
                            loaded.resizable().scaledToFit()
                        } else {
                            Rectangle().fill(.quaternary)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct RemoteThumb: View {
    let image: TiebaImage

    var body: some View {
        CachedAsyncImage(
            url: image.displayURL(highQuality: SettingsStore.shared.autoHighQuality),
            targetSize: CGSize(width: 220, height: 220)
        ) { phase in
            if let loaded = phase.image {
                loaded.resizable().scaledToFill()
            } else if phase.error != nil {
                Rectangle()
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: "photo")
                            .foregroundStyle(.secondary)
                    }
            } else {
                Rectangle().fill(.quaternary)
            }
        }
    }
}
