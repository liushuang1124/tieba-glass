import SwiftUI
import UIKit

/// 屏幕中间右滑返回：window 级 pan，只处理非左缘起手，
/// 左缘交给系统 interactivePopGestureRecognizer 做跟手拖动。
final class SwipeBackInstaller: NSObject {
    static let shared = SwipeBackInstaller()

    private var pan: UIPanGestureRecognizer?
    private weak var installedWindow: UIWindow?
    private weak var startTop: UIViewController?
    private var isHorizontalSwipe = false
    private let edgeZone: CGFloat = 24

    private override init() {
        super.init()
    }

    func installIfNeeded() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first,
            let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first
        else {
            return
        }

        if pan != nil, installedWindow === window {
            return
        }

        remove()

        let gesture = UIPanGestureRecognizer(target: self, action: #selector(handle(_:)))
        gesture.cancelsTouchesInView = false
        gesture.maximumNumberOfTouches = 1
        gesture.delegate = self
        window.addGestureRecognizer(gesture)

        pan = gesture
        installedWindow = window
    }

    private func remove() {
        if let pan, let installedWindow {
            installedWindow.removeGestureRecognizer(pan)
        }
        pan = nil
        installedWindow = nil
    }

    @objc private func handle(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            isHorizontalSwipe = false
            startTop = topNavigationController()?.topViewController

        case .changed:
            let translation = gesture.translation(in: gesture.view)
            if translation.x > 0, abs(translation.x) > abs(translation.y) * 1.2 {
                isHorizontalSwipe = true
            }

        case .ended:
            guard isHorizontalSwipe else { return }
            let translation = gesture.translation(in: gesture.view)
            let velocity = gesture.velocity(in: gesture.view)
            guard translation.x > 80 || velocity.x > 500 else { return }
            guard let nav = topNavigationController(), nav.viewControllers.count > 1 else { return }
            if let startTop, nav.topViewController !== startTop {
                return
            }
            nav.popViewController(animated: true)

        default:
            break
        }
    }

    private func topNavigationController() -> UINavigationController? {
        guard let root = installedWindow?.rootViewController else { return nil }
        return Self.findNavigationController(from: root)
    }

    private static func findNavigationController(from controller: UIViewController?) -> UINavigationController? {
        guard let controller else { return nil }

        if let presented = controller.presentedViewController,
           let found = findNavigationController(from: presented) {
            return found
        }
        if let nav = controller as? UINavigationController {
            if let top = nav.topViewController,
               let found = findNavigationController(from: top) {
                return found
            }
            return nav
        }
        if let tab = controller as? UITabBarController,
           let found = findNavigationController(from: tab.selectedViewController) {
            return found
        }
        for child in controller.children.reversed() {
            if let found = findNavigationController(from: child) {
                return found
            }
        }
        return nil
    }
}

extension SwipeBackInstaller: UIGestureRecognizerDelegate {
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let window = installedWindow else { return false }

        // 左缘留给系统跟手返回。
        let point = touch.location(in: window)
        if point.x <= edgeZone {
            return false
        }

        // 横向滚动的子视图（图片浏览、分类条）不抢手势。
        var view = touch.view
        while let current = view {
            if let scroll = current as? UIScrollView,
               scroll.contentSize.width > scroll.bounds.width + 1 {
                return false
            }
            view = current.superview
        }

        // 有 modal（图片查看器、登录页）时不触发。
        if let nav = topNavigationController(), nav.presentedViewController != nil {
            return false
        }
        return true
    }
}
