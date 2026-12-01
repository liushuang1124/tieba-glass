import SwiftUI
import UIKit

/// SwiftUI 的 NavigationStack 在自定义转场/隐藏导航栏底色后，
/// 边缘右滑返回有时会不灵敏。这里把底层 UINavigationController 的
/// interactivePopGestureRecognizer 强制启用，并清掉 delegate 限制。
struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        Controller()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    final class Controller: UIViewController {
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            enable()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            enable()
        }

        private func enable() {
            guard let navigationController,
                  navigationController.viewControllers.count > 1,
                  let gesture = navigationController.interactivePopGestureRecognizer else {
                return
            }
            // 只启用，不改 delegate：系统 delegate 负责和滚动视图协调，
            // 置空反而会让边缘手势在列表上时灵时不灵。
            gesture.isEnabled = true
        }
    }
}
