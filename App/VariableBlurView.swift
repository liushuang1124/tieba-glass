import ObjectiveC
import SwiftUI
import UIKit

/// 私有 API：CAFilter("variableBlur") + 灰度渐变遮罩。
/// 公开 API 没有「指定高度 + 指定最大半径」的渐进模糊能力。
enum VariableBlurDirection {
    case top
    case bottom
}

struct VariableBlurView: UIViewRepresentable {
    var maxBlurRadius: CGFloat
    var direction: VariableBlurDirection

    func makeUIView(context: Context) -> VariableBlurUIView {
        VariableBlurUIView(maxBlurRadius: maxBlurRadius, direction: direction)
    }

    func updateUIView(_ uiView: VariableBlurUIView, context: Context) {
        uiView.configure(maxBlurRadius: maxBlurRadius, direction: direction)
    }
}

final class VariableBlurUIView: UIVisualEffectView {
    private var maxBlurRadius: CGFloat
    private var direction: VariableBlurDirection
    private var variableFilter: NSObject?

    init(maxBlurRadius: CGFloat, direction: VariableBlurDirection) {
        self.maxBlurRadius = maxBlurRadius
        self.direction = direction
        super.init(effect: UIBlurEffect(style: .regular))
        isUserInteractionEnabled = false
        configure(maxBlurRadius: maxBlurRadius, direction: direction)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateMask()
    }

    func configure(maxBlurRadius: CGFloat, direction: VariableBlurDirection) {
        self.maxBlurRadius = maxBlurRadius
        self.direction = direction
        guard let filter = Self.makeVariableBlurFilter(radius: maxBlurRadius) else { return }
        variableFilter = filter
        // CALayer.filters 在 iOS 上没有公开声明，用 KVC 写入。
        layer.setValue([filter], forKey: "filters")
        updateMask()
    }

    private func updateMask() {
        guard let variableFilter, bounds.width > 0, bounds.height > 0 else { return }
        guard let image = Self.makeMaskImage(size: bounds.size, direction: direction) else { return }
        variableFilter.setValue(image, forKey: "inputMaskImage")
    }

    private static func makeVariableBlurFilter(radius: CGFloat) -> NSObject? {
        guard let cls = NSClassFromString("CAFilter") else { return nil }
        let selector = NSSelectorFromString("filterWithType:")
        guard let method = class_getClassMethod(cls, selector) else { return nil }
        typealias Function = @convention(c) (AnyObject, Selector, NSString) -> AnyObject?
        let function = unsafeBitCast(method_getImplementation(method), to: Function.self)
        guard let filter = function(cls, selector, "variableBlur" as NSString) as? NSObject else {
            return nil
        }
        filter.setValue(radius, forKey: "inputRadius")
        filter.setValue(true, forKey: "inputNormalizeEdges")
        return filter
    }

    /// 白色 = 最大模糊，黑色 = 完全清晰。
    private static func makeMaskImage(size: CGSize, direction: VariableBlurDirection) -> CGImage? {
        let width = max(1, Int(size.width))
        let height = max(1, Int(size.height))
        let colorSpace = CGColorSpaceCreateDeviceGray()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else {
            return nil
        }
        let colors = [UIColor.white.cgColor, UIColor.black.cgColor] as CFArray
        guard let gradient = CGGradient(
            colorsSpace: colorSpace,
            colors: colors,
            locations: [0, 1]
        ) else {
            return nil
        }
        // CoreGraphics 原点在左下角：bottom 方向时白色在顶部。
        let start = CGPoint(x: 0, y: direction == .bottom ? CGFloat(height) : 0)
        let end = CGPoint(x: 0, y: direction == .bottom ? 0 : CGFloat(height))
        context.drawLinearGradient(gradient, start: start, end: end, options: [])
        return context.makeImage()
    }
}

/// 顶部 160pt 渐进模糊 + 状态栏高度单独 10pt 模糊。
struct VariableBlurTopBar: View {
    var height: CGFloat = 160
    var maxBlurRadius: CGFloat = 20
    var safeAreaBlurRadius: CGFloat = 10
    var safeAreaHeight: CGFloat = 59

    var body: some View {
        ZStack(alignment: .top) {
            VariableBlurView(maxBlurRadius: maxBlurRadius, direction: .bottom)
                .frame(height: height)
            VariableBlurView(maxBlurRadius: safeAreaBlurRadius, direction: .bottom)
                .frame(height: safeAreaHeight)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .allowsHitTesting(false)
    }
}
