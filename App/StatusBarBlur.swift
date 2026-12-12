import SwiftUI
import UIKit

/// 顶部 50pt 原生渐进模糊。
/// 注意：mask 必须挂在“容器”上，而不是 UIVisualEffectView 自己身上。
/// UIVisualEffectView 的 backdrop 是独立图层，给它自身设 mask 经常不生效，
/// 容器 mask 会先合成模糊结果，再按 Alpha 渐隐。
struct StatusBarBlur: UIViewRepresentable {
    func makeUIView(context: Context) -> StatusBarBlurUIView {
        StatusBarBlurUIView()
    }

    func updateUIView(_ uiView: StatusBarBlurUIView, context: Context) {}
}

final class StatusBarBlurUIView: UIView {
    private let effectView = UIVisualEffectView(effect: UIBlurEffect(style: .regular))
    private let alphaMask = CAGradientLayer()
    private var blurAnimator: UIViewPropertyAnimator?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true

        effectView.translatesAutoresizingMaskIntoConstraints = false
        effectView.isUserInteractionEnabled = false
        effectView.backgroundColor = .clear
        addSubview(effectView)
        NSLayoutConstraint.activate([
            effectView.leadingAnchor.constraint(equalTo: leadingAnchor),
            effectView.trailingAnchor.constraint(equalTo: trailingAnchor),
            effectView.topAnchor.constraint(equalTo: topAnchor),
            effectView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        // 纯 Alpha 遮罩：颜色始终是黑色，只改变透明度。
        alphaMask.colors = [
            UIColor.black.cgColor,                              // alpha 1.0
            UIColor.black.cgColor,                              // alpha 1.0
            UIColor.black.withAlphaComponent(0.75).cgColor,     // alpha 0.75
            UIColor.black.withAlphaComponent(0.25).cgColor,     // alpha 0.25
            UIColor.clear.cgColor                               // alpha 0.0
        ]
        alphaMask.locations = [0, 0.60, 0.75, 0.90, 1]
        alphaMask.startPoint = CGPoint(x: 0.5, y: 0)
        alphaMask.endPoint = CGPoint(x: 0.5, y: 1)
        alphaMask.type = .axial

        // 关键：挂在容器 layer 上，而不是 effectView.layer。
        layer.mask = alphaMask

        // fractionComplete 控制模糊强度（0 = 完整，1 = 无模糊），不是透明度。
        let animator = UIViewPropertyAnimator(duration: 1, curve: .linear) { [weak effectView] in
            effectView?.effect = nil
        }
        animator.startAnimation()
        animator.pauseAnimation()
        animator.fractionComplete = 0.42
        animator.pausesOnCompletion = true
        blurAnimator = animator
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        alphaMask.frame = bounds
        CATransaction.commit()
    }
}

/// 最外层全宽模糊层：50pt 高，从屏幕最顶部开始。
struct StatusBarBlurLayer: View {
    var height: CGFloat = 50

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
