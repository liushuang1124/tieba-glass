import BlurSwiftUI
import SwiftUI

/// 直接用 BlurUIKit 自带的 SwiftUI 组件 VariableBlur，参数全部默认。
struct BlurUIKitTopBarLayer: View {
    var height: CGFloat = 50

    var body: some View {
        VariableBlur(direction: .down)
            // 默认 dimming 是 systemBackground 0.5/0.25，会发白；关掉它，其余保持默认。
            .dimmingTintColor(nil)
            .dimmingAlpha(nil)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)
    }
}
