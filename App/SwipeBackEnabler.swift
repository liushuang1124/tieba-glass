import SwiftUI
import UIKit

/// 恢复系统交互式右滑返回：启用 interactivePopGestureRecognizer 并清掉 delegate。
struct SwipeBackEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        Controller()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    final class Controller: UIViewController {
        private weak var installedNavigationController: UINavigationController?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            enable()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            restoreDelegateIfNeeded()
        }

        private func enable() {
            guard let navigationController,
                  navigationController.viewControllers.count > 1,
                  let gesture = navigationController.interactivePopGestureRecognizer else {
                return
            }
            gesture.delegate = nil
            gesture.isEnabled = true
            installedNavigationController = navigationController
        }

        private func restoreDelegateIfNeeded() {
            guard let nav = installedNavigationController else { return }
            nav.interactivePopGestureRecognizer?.delegate = nil
        }
    }
}
