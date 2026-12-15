import Foundation
import ImageIO
import SwiftUI
import UIKit

/// 图片管线：内存缓存 + URLCache 磁盘缓存 + 同一 URL 合并请求 + 按显示尺寸降采样。
/// 原来的 AsyncImage 每次进页面都重新解码，列表滚动会明显卡。
actor ImagePipeline {
    static let shared = ImagePipeline()

    private let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 250
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    private var inflight: [String: Task<UIImage?, Never>] = [:]
    private let session: URLSession
    private let diskCache: URLCache
    // 统一按 3x 取像素上限：iPhone 主流是 3x，2x 设备只是多解一点，换取离屏读取的线程安全。
    private let scale: CGFloat = 3.0

    init() {
        let configuration = URLSessionConfiguration.default
        let cache = URLCache(
            memoryCapacity: 32 * 1024 * 1024,
            diskCapacity: 256 * 1024 * 1024,
            diskPath: "tieba-image-cache"
        )
        diskCache = cache
        configuration.urlCache = cache
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.timeoutIntervalForRequest = 20
        // 限制单域名并发，避免列表快速滚动时一次性拉起太多连接
        configuration.httpMaximumConnectionsPerHost = 4
        session = URLSession(configuration: configuration)
    }

    func image(for url: URL?, targetSize: CGSize?) async -> UIImage? {
        guard let url else { return nil }
        let key = cacheKey(url: url, size: targetSize)

        if let cached = memory.object(forKey: key as NSString) {
            return cached
        }
        if let existing = inflight[key] {
            return await existing.value
        }

        let session = self.session
        let scale = self.scale
        let task = Task<UIImage?, Never> {
            do {
                let (data, _) = try await session.data(from: url)
                return Self.downsample(data, targetSize: targetSize, scale: scale)
            } catch {
                return nil
            }
        }
        inflight[key] = task

        let result = await task.value
        inflight[key] = nil

        if let result {
            let cost = Int(result.size.width * result.size.height * result.scale * result.scale * 4)
            memory.setObject(result, forKey: key as NSString, cost: cost)
        }
        return result
    }

    /// 列表加载完后预热首屏图片，滚动时命中率更高。
    /// 低电量模式下直接跳过，省流量也省电。
    /// 去重后限制 12 张、最多 4 路并发，避免滚动时后台解码抢 CPU 掉帧。
    func prefetch(_ urls: [URL], targetSize: CGSize?) {
        guard !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
        var seen = Set<String>()
        let unique = urls.filter { seen.insert($0.absoluteString).inserted }
        let limited = Array(unique.prefix(12))
        guard !limited.isEmpty else { return }

        Task {
            await withTaskGroup(of: Void.self) { group in
                var iterator = limited.makeIterator()
                for _ in 0..<min(4, limited.count) {
                    if let url = iterator.next() {
                        group.addTask { _ = await self.image(for: url, targetSize: targetSize) }
                    }
                }
                while await group.next() != nil {
                    if let url = iterator.next() {
                        group.addTask { _ = await self.image(for: url, targetSize: targetSize) }
                    }
                }
            }
        }
    }

    func clearMemory() {
        memory.removeAllObjects()
    }

    /// 清空内存 + 磁盘图片缓存。
    func clearCache() {
        memory.removeAllObjects()
        diskCache.removeAllCachedResponses()
        inflight.removeAll()
    }

    /// 磁盘缓存占用（字节）。
    func cacheDiskBytes() -> Int {
        diskCache.currentDiskUsage
    }

    private func cacheKey(url: URL, size: CGSize?) -> String {
        guard let size else { return url.absoluteString }
        return url.absoluteString + "#\(Int(size.width))x\(Int(size.height))"
    }

    private nonisolated static func downsample(_ data: Data, targetSize: CGSize?, scale: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(
            data as CFData,
            [kCGImageSourceShouldCache: false] as CFDictionary
        ) else {
            return nil
        }

        guard let targetSize, targetSize.width > 0, targetSize.height > 0 else {
            guard let cgImage = CGImageSourceCreateImageAtIndex(
                source,
                0,
                [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
            ) else {
                return nil
            }
            return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
        }

        let maxPixel = max(targetSize.width, targetSize.height) * scale
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
    }
}

/// 和 `AsyncImage` 同样的 phase 接口，但走 ImagePipeline。
struct CachedAsyncImage<Content: View>: View {
    let url: URL?
    var targetSize: CGSize?
    let content: (AsyncImagePhase) -> Content

    @State private var phase: AsyncImagePhase = .empty

    init(
        url: URL?,
        targetSize: CGSize? = nil,
        @ViewBuilder content: @escaping (AsyncImagePhase) -> Content
    ) {
        self.url = url
        self.targetSize = targetSize
        self.content = content
    }

    var body: some View {
        content(phase)
            .task(id: url) {
                guard let url else {
                    phase = .empty
                    return
                }
                if let image = await ImagePipeline.shared.image(for: url, targetSize: targetSize) {
                    phase = .success(Image(uiImage: image))
                } else {
                    phase = .failure(URLError(.cannotLoadFromNetwork))
                }
            }
    }
}
