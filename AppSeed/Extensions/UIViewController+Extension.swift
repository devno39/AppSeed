//
//  UIViewController+Extension.swift
//  AppSeed
//
//  Created by tunay alver on 26.08.2024.
//

import UIKit

public extension UIViewController {
    func topMostViewController() -> UIViewController {
        if let presented = presentedViewController {
            return presented.topMostViewController()
        }
        if let navigation = self as? UINavigationController {
            return navigation.visibleViewController?.topMostViewController() ?? navigation
        }
        if let tab = self as? UITabBarController {
            return tab.selectedViewController?.topMostViewController() ?? tab
        }
        return self
    }

    func totalTopBarHeight() -> CGFloat {
        let statusBarHeight = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.statusBarManager?.statusBarFrame.height ?? 0

        let navBarHeight = self.navigationController?.navigationBar.frame.height ?? 44

        return statusBarHeight + navBarHeight
    }
}

// MARK: - Fitted Sheet
// The system sheet, as tall as its content: the grabber, the dimming, the swipe and the keyboard all
// come from iOS. `height` is measured above the bottom safe area, which the sheet adds on its own.
extension UIViewController {
    func prepareFittedSheet(delegate: UIAdaptivePresentationControllerDelegate, height: @escaping () -> CGFloat?) {
        modalPresentationStyle = .pageSheet
        presentationController?.delegate = delegate
        sheetPresentationController?.prefersGrabberVisible = true
        sheetPresentationController?.detents = [
            .custom(identifier: .fitted) { context in
                height().map { min($0, context.maximumDetentValue) }
            }
        ]
    }

    func refitSheet() {
        sheetPresentationController?.animateChanges {
            sheetPresentationController?.invalidateDetents()
        }
    }
}

extension UISheetPresentationController.Detent.Identifier {
    static let fitted = Self("fitted")
}
