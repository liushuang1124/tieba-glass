import SwiftUI
import UIKit

/// 顶部全宽原生动态模糊：UIBlurEffect(.regular)，无色调、无遮罩。
struct StatusBarBlur: UIViewRepresentable {
    func makeUIView(context: Context) -> UIVisualEffectView {
        let view = UIVisualEffectView(effect: UIBlurEffect(style: .regular))
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.clipsToBounds = true
        return view
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: .regular)
    }
}

/// 最外层铺一层全屏宽度的模糊：GeometryReader 取宽度，从屏幕最顶部开始覆盖 62pt。
struct StatusBarBlurLayer: View {
    var height: CGFloat = 62

    var body: some View {
        GeometryReader { proxy in
            StatusBarBlur()
                .frame(width: proxy.size.width, height: height)
                .position(x: proxy.size.width / 2, y: height / 2)
        }
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}
