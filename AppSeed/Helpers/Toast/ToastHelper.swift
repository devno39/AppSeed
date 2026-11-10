//
//  ToastHelper.swift
//  AppSeed
//
//  Created by Claude on 30.03.2026.
//

import UIKit
import SnapKit

enum ToastHelper {

    // MARK: - Properties
    private static weak var currentToast: ToastView?
    private static var dismissWorkItem: DispatchWorkItem?
    private static var userDismissHandler: EmptyClosure?

    // MARK: - Show (Window — global)
    static func show(
        icon: Symbols? = nil,
        title: String,
        subtitle: String? = nil,
        autoDismiss: Bool = true,
        duration: TimeInterval = 3.0,
        onUserDismiss: EmptyClosure? = nil
    ) {
        guard let window = UIApplication.shared.keyWindow() else { return }
        show(in: window, icon: icon, title: title, subtitle: subtitle, autoDismiss: autoDismiss, duration: duration, onUserDismiss: onUserDismiss)
    }

    // MARK: - Show (ViewController — local)
    static func show(
        on viewController: UIViewController,
        icon: Symbols? = nil,
        title: String,
        subtitle: String? = nil,
        autoDismiss: Bool = true,
        duration: TimeInterval = 3.0,
        onUserDismiss: EmptyClosure? = nil
    ) {
        let targetView = viewController.navigationController?.view ?? viewController.view!
        show(in: targetView, icon: icon, title: title, subtitle: subtitle, autoDismiss: autoDismiss, duration: duration, onUserDismiss: onUserDismiss)
    }

    // MARK: - Dismiss
    // Swiping the toast away is the only dismissal the caller hears about: a toast replaced by the next
    // one, or timed out, was never acted on, so a "seen it" count must not move for it.
    static func dismissByUser() {
        let handler = userDismissHandler
        dismiss()
        handler?()
    }

    static func dismiss() {
        dismissWorkItem?.cancel()
        dismissWorkItem = nil
        userDismissHandler = nil

        guard let toast = currentToast else { return }
        currentToast = nil

        let clearance = toast.bounds.height + (toast.superview?.safeAreaInsets.top ?? 0) + 24

        UIView.animate(withDuration: 0.3, animations: {
            toast.transform = CGAffineTransform(translationX: 0, y: -clearance)
            toast.alpha = 0
        }) { _ in
            toast.removeFromSuperview()
        }
    }

    // MARK: - Show (View — direct)
    static func show(
        in view: UIView,
        icon: Symbols?,
        title: String,
        subtitle: String?,
        autoDismiss: Bool,
        duration: TimeInterval,
        onUserDismiss: EmptyClosure? = nil
    ) {
        dismiss()
        userDismissHandler = onUserDismiss

        let toast = ToastView(icon: icon, title: title, subtitle: subtitle)
        view.addSubview(toast)

        toast.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide).offset(8)
            $0.leading.greaterThanOrEqualTo(view.safeAreaLayoutGuide).offset(16)
            $0.trailing.lessThanOrEqualTo(view.safeAreaLayoutGuide).offset(-16)
            $0.width.equalTo(view.safeAreaLayoutGuide).offset(-32).priority(760)
            $0.width.lessThanOrEqualTo(CGFloat.maxContentWidth - 32)
            $0.centerX.equalToSuperview().priority(.high)
        }

        view.layoutIfNeeded()
        currentToast = toast

        let offScreen = toast.bounds.height + view.safeAreaInsets.top + 8
        toast.transform = CGAffineTransform(translationX: 0, y: -offScreen)

        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5) {
            toast.transform = .identity
        }

        guard autoDismiss else { return }

        let workItem = DispatchWorkItem { dismiss() }
        dismissWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: workItem)
    }
}
