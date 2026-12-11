import SwiftUI
import UIKit

/// 全屏跟手右滑返回：window 级 pan + UIPercentDrivenInteractiveTransition。
/// 手指移动多少，页面就右移多少；松手按进度决定完成或取消。
final class SwipeBackInteractive: NSObject, UINavigationControllerDelegate {
    static let shared = SwipeBackInteractive()

    private weak var installedWindow: UIWindow?
    private var pan: UIPanGestureRecognizer?
    private weak var nav: UINavigationController?
    private var interaction: UIPercentDrivenInteractiveTransition?
    private let animator = SwipeBackAnimator()
    private var isActive = false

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
        if pan != nil, installedWindow === window { return }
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
            beginIfPossible(gesture)
        case .changed:
            update(gesture)
        case .ended, .cancelled, .failed:
            finish(gesture)
        default:
            break
        }
    }

    private func beginIfPossible(_ gesture: UIPanGestureRecognizer) {
        guard !isActive,
              let nav = topNavigationController(),
              nav.viewControllers.count > 1,
              nav.presentedViewController == nil
        else {
            return
        }

        let translation = gesture.translation(in: gesture.view)
        guard translation.x > 0, abs(translation.x) > abs(translation.y) else { return }

        isActive = true
        self.nav = nav
        nav.delegate = self
        nav.interactivePopGestureRecognizer?.isEnabled = false

        let interaction = UIPercentDrivenInteractiveTransition()
        interaction.completionCurve = .easeOut
        self.interaction = interaction

        nav.popViewController(animated: true)
    }

    private func update(_ gesture: UIPanGestureRecognizer) {
        guard isActive, let interaction, let nav else { return }
        let width = max(1, nav.view.bounds.width)
        let translation = gesture.translation(in: gesture.view)
        interaction.update(min(1, max(0, translation.x / width)))
    }

    private func finish(_ gesture: UIPanGestureRecognizer) {
        guard isActive, let interaction, let nav else { return }
        let width = max(1, nav.view.bounds.width)
        let translation = gesture.translation(in: gesture.view)
        let velocity = gesture.velocity(in: gesture.view)

        if translation.x > width * 0.35 || velocity.x > 500 {
            interaction.finish()
        } else {
            interaction.cancel()
        }

        isActive = false
        self.interaction = nil
        nav.delegate = nil
        self.nav = nil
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

    func navigationController(
        _ navigationController: UINavigationController,
        animationControllerFor operation: UINavigationController.Operation,
        from fromVC: UIViewController,
        to toVC: UIViewController
    ) -> UIViewControllerAnimatedTransitioning? {
        guard operation == .pop, isActive else { return nil }
        return animator
    }

    func navigationController(
        _ navigationController: UINavigationController,
        interactionControllerFor animationController: UIViewControllerAnimatedTransitioning
    ) -> UIViewControllerInteractiveTransitioning? {
        isActive ? interaction : nil
    }
}

extension SwipeBackInteractive: UIGestureRecognizerDelegate {
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var view = touch.view
        while let current = view {
            if let scroll = current as? UIScrollView,
               scroll.contentSize.width > scroll.bounds.width + 1 {
                return false
            }
            view = current.superview
        }
        if let nav = topNavigationController(), nav.presentedViewController != nil {
            return false
        }
        return true
    }
}

/// pop 时把当前页面整体右移，露出下面的页面。
final class SwipeBackAnimator: NSObject, UIViewControllerAnimatedTransitioning {
    func transitionDuration(using transitionContext: UIViewControllerContextTransitioning?) -> TimeInterval {
        0.32
    }

    func animateTransition(using transitionContext: UIViewControllerContextTransitioning) {
        guard let fromView = transitionContext.view(forKey: .from),
              let toView = transitionContext.view(forKey: .to)
        else {
            transitionContext.completeTransition(false)
            return
        }

        let container = transitionContext.containerView
        if toView.superview == nil {
            container.insertSubview(toView, belowSubview: fromView)
        }
        toView.frame = container.bounds

        fromView.layer.shadowColor = UIColor.black.cgColor
        fromView.layer.shadowOpacity = 0.15
        fromView.layer.shadowRadius = 10
        fromView.layer.shadowOffset = CGSize(width: -3, height: 0)

        UIView.animate(
            withDuration: transitionDuration(using: transitionContext),
            delay: 0,
            options: [.curveEaseOut, .allowUserInteraction]
        ) {
            fromView.transform = CGAffineTransform(translationX: container.bounds.width, y: 0)
        } completion: { _ in
            fromView.transform = .identity
            fromView.layer.shadowOpacity = 0
            transitionContext.completeTransition(!transitionContext.transitionWasCancelled)
        }
    }
}
