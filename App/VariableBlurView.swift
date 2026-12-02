import ObjectiveC
import SwiftUI
import UIKit

/// 私有 CAFilter("variableBlur")：可控高度 + 可控最大半径的渐变模糊。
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
    private var direction: VariableBlurDirection = .bottom
    private var variableFilter: NSObject?

    init(maxBlurRadius: CGFloat, direction: VariableBlurDirection) {
        super.init(effect: nil)
        isUserInteractionEnabled = false
        backgroundColor = .clear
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
        self.direction = direction
        guard let filter = Self.makeVariableBlurFilter(radius: maxBlurRadius) else { return }
        variableFilter = filter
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
        let colors = [UIColor.white.cgColor, UIColor.white.cgColor, UIColor.black.cgColor] as CFArray
        guard let gradient = CGGradient(
            colorsSpace: colorSpace,
            colors: colors,
            locations: [0, 0.55, 1]
        ) else {
            return nil
        }
        let start = CGPoint(x: 0, y: direction == .bottom ? CGFloat(height) : 0)
        let end = CGPoint(x: 0, y: direction == .bottom ? 0 : CGFloat(height))
        context.drawLinearGradient(gradient, start: start, end: end, options: [])
        return context.makeImage()
    }
}

/// 顶部 54pt 渐变模糊：前 55% 保持最大模糊，后段渐隐，接近系统 soft 效果。
struct TopGradientBlur: View {
    var height: CGFloat = 54
    var maxBlurRadius: CGFloat = 16

    var body: some View {
        VariableBlurView(maxBlurRadius: maxBlurRadius, direction: .bottom)
            .frame(height: height)
            .frame(maxWidth: .infinity, alignment: .top)
            .allowsHitTesting(false)
    }
}
