import SwiftUI
import UIKit

/// 顶部 50pt 原生模糊：systemUltraThinMaterial，底部最后 10pt 渐隐。
struct StatusBarBlur: UIViewRepresentable {
    func makeUIView(context: Context) -> StatusBarBlurUIView {
        StatusBarBlurUIView()
    }

    func updateUIView(_ uiView: StatusBarBlurUIView, context: Context) {}
}

final class StatusBarBlurUIView: UIView {
    private let effectView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    private let fadeMask = CAGradientLayer()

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

        // 只让底部 10pt（50pt 的 80%→100%）渐隐，其余保持完整模糊。
        fadeMask.colors = [
            UIColor.black.cgColor,
            UIColor.black.cgColor,
            UIColor.clear.cgColor
        ]
        fadeMask.locations = [0, 0.80, 1]
        fadeMask.startPoint = CGPoint(x: 0.5, y: 0)
        fadeMask.endPoint = CGPoint(x: 0.5, y: 1)
        layer.mask = fadeMask
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fadeMask.frame = bounds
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
