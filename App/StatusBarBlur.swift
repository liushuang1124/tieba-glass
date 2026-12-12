import SwiftUI
import UIKit

/// 顶部 50pt 原生渐进模糊。
/// 关键点：Alpha 遮罩直接挂在 UIVisualEffectView.layer.mask 上，
/// 让模糊输出本身按 Alpha 渐隐，而不是给整层降 opacity 或盖颜色。
struct StatusBarBlur: UIViewRepresentable {
    func makeUIView(context: Context) -> StatusBarBlurUIView {
        StatusBarBlurUIView()
    }

    func updateUIView(_ uiView: StatusBarBlurUIView, context: Context) {}
}

final class StatusBarBlurUIView: UIView {
    private let effectView = UIVisualEffectView(effect: UIBlurEffect(style: .light))
    private let alphaMask = CAGradientLayer()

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

        // 真正的 Alpha 渐变：只有透明度变化，没有额外颜色。
        alphaMask.colors = [
            UIColor.black.withAlphaComponent(1.00).cgColor,
            UIColor.black.withAlphaComponent(1.00).cgColor,
            UIColor.black.withAlphaComponent(0.80).cgColor,
            UIColor.black.withAlphaComponent(0.40).cgColor,
            UIColor.black.withAlphaComponent(0.15).cgColor,
            UIColor.black.withAlphaComponent(0.00).cgColor
        ]
        alphaMask.locations = [0, 0.50, 0.65, 0.80, 0.90, 1]
        alphaMask.startPoint = CGPoint(x: 0.5, y: 0)
        alphaMask.endPoint = CGPoint(x: 0.5, y: 1)
        alphaMask.type = .axial

        effectView.layer.mask = alphaMask
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        alphaMask.frame = effectView.bounds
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
