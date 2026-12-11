import SwiftUI
import UIKit

/// 右滑返回兜底：系统 interactivePopGesture 在隐藏导航栏后经常失效，
/// 这里装一个左边缘 screen-edge pan，直接 pop。
struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        Controller()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        private weak var installedView: UIView?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            installEdgePan()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if isMovingFromParent || navigationController == nil {
                removeEdgePan()
            }
        }

        private func installEdgePan() {
            guard let nav = navigationController else { return }
            // 系统手势在导航栏隐藏时不可靠，直接关掉，避免和兜底手势双触发。
            nav.interactivePopGestureRecognizer?.isEnabled = false

            guard installedView !== nav.view else { return }
            removeEdgePan()

            let pan = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleEdgePan(_:)))
            pan.edges = .left
            pan.delegate = self
            pan.name = "swipeBackFallback"
            nav.view.addGestureRecognizer(pan)
            installedView = nav.view
        }

        private func removeEdgePan() {
            guard let view = installedView else { return }
            view.gestureRecognizers?
                .filter { $0.name == "swipeBackFallback" }
                .forEach { view.removeGestureRecognizer($0) }
            installedView = nil
        }

        @objc private func handleEdgePan(_ gesture: UIScreenEdgePanGestureRecognizer) {
            guard gesture.state == .ended else { return }
            let translation = gesture.translation(in: gesture.view)
            let velocity = gesture.velocity(in: gesture.view)
            guard translation.x > 60 || velocity.x > 450 else { return }
            navigationController?.popViewController(animated: true)
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}
