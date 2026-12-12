import BlurUIKit
import SwiftUI

/// 直接用 BlurUIKit 的 VariableBlurView：
/// 它把 variableBlur CAFilter 装在 UIVisualEffectView 的 backdrop 子视图上，
/// 这是真正能对实时背景做渐变模糊的实现。
struct BlurUIKitTopBar: UIViewRepresentable {
    var maximumBlurRadius: CGFloat = 4

    func makeUIView(context: Context) -> VariableBlurView {
        let view = VariableBlurView()
        view.direction = .down
        view.minimumBlurRadius = 0
        view.maximumBlurRadius = maximumBlurRadius
        // 前 50% 保持满模糊，之后线性渐隐到 0（BlurUIKit 的公开渐变能力）。
        view.blurMaximumRadiusInset = .relative(fraction: 0.5)
        // 不要任何着色渐变，只要模糊。
        view.dimmingTintColor = nil
        view.dimmingAlpha = nil
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: VariableBlurView, context: Context) {}
}

/// 50pt 高、全屏宽、从屏幕顶部开始。
struct BlurUIKitTopBarLayer: View {
    var height: CGFloat = 50

    var body: some View {
        GeometryReader { proxy in
            BlurUIKitTopBar()
                .frame(width: proxy.size.width, height: height)
                .position(x: proxy.size.width / 2, y: height / 2)
        }
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}
