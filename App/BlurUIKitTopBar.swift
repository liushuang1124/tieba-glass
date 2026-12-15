import BlurUIKit
import SwiftUI

/// 直接用 BlurUIKit 的 VariableBlurView，参数全部使用库默认值：
/// direction .down、minimumBlurRadius 0、maximumBlurRadius 3.5、
/// blurMaximumRadiusInset nil、dimmingTintColor .systemBackground、
/// dimmingAlpha 浅色 0.5 / 深色 0.25。
struct BlurUIKitTopBar: UIViewRepresentable {
    func makeUIView(context: Context) -> VariableBlurView {
        let view = VariableBlurView()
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
