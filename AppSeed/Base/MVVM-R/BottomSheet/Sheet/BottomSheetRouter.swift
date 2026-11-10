//
//  BottomSheetRouter.swift
//  AppSeed
//
//  Created by Codex on 22.02.2026.
//

import UIKit

// MARK: - Route Protocol
protocol BottomSheetRoute {
    func presentBottomSheet(
        title: String?,
        subtitle: String?,
        actions: [BottomSheetAction],
        button: BottomSheetButton?,
        customView: UIView?,
        onDismiss: EmptyClosure?
    )
}

extension BottomSheetRoute where Self: BaseRouter {
    func presentBottomSheet(
        title: String? = nil,
        subtitle: String? = nil,
        actions: [BottomSheetAction] = [],
        button: BottomSheetButton? = nil,
        customView: UIView? = nil,
        onDismiss: EmptyClosure? = nil
    ) {
        let vc = BottomSheetBuilder(
            title: title,
            subtitle: subtitle,
            actions: actions,
            button: button,
            customView: customView,
            onDismiss: onDismiss
        ).build()
        viewController?.present(vc, animated: true)
    }
}

// MARK: - Router
class BottomSheetRouter: BaseRouter, BottomSheetRoute {}
