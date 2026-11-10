//
//  PaywallBuilder.swift
//  AppSeed
//
//  Created by Claude on 25.07.2026.
//

import UIKit

final class PaywallBuilder: BaseBuilder {

    // MARK: - Properties
    private let mode: PaywallMode

    // MARK: - Init
    init(mode: PaywallMode = .standard) {
        self.mode = mode
    }

    // MARK: - Build
    func build() -> UIViewController {
        let router = PaywallRouter()
        let viewModel = PaywallViewModel(mode: mode)
        let viewController = PaywallViewController(viewModel: viewModel, router: router)
        viewController.modalPresentationStyle = .fullScreen
        viewController.modalTransitionStyle = .coverVertical
        return viewController
    }
}
