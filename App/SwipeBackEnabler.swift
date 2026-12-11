import SwiftUI
import UIKit

/// 启用 iOS 26 的系统全屏返回手势。
/// - `interactivePopGestureRecognizer`：老的左缘手势
/// - `interactiveContentPopGestureRecognizer`：iOS 26 新增，可从屏幕任意位置起手
struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        Controller()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    final class Controller: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            enable()
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            enable()
        }

        private func enable() {
            guard let navigationController else { return }

            navigationController.interactivePopGestureRecognizer?.delegate = nil
            navigationController.interactivePopGestureRecognizer?.isEnabled = true

            let selector = NSSelectorFromString("interactiveContentPopGestureRecognizer")
            if navigationController.responds(to: selector),
               let unmanaged = navigationController.perform(selector),
               let gesture = unmanaged.takeUnretainedValue() as? UIGestureRecognizer {
                gesture.delegate = nil
                gesture.isEnabled = true
            }
        }
    }
}
