//
//  PaywallRouter.swift
//  AppSeed
//
//  Created by Claude on 25.07.2026.
//

import UIKit

// MARK: - Route Protocol
protocol PaywallRoute {
    func presentPaywall()
}

extension PaywallRoute where Self: BaseRouter {
    // While the lifetime offer runs, every way into the paywall opens the offer instead.
    func presentPaywall() {
        guard OneTimeOfferManager.remaining != nil else {
            viewController?.present(PaywallBuilder().build(), animated: true)
            return
        }
        IAPHelper.shared.getOfferings { [weak self] offerings in
            let mode = OneTimeOfferManager.offer(from: offerings).map { PaywallMode.oneTimeOffer($0) } ?? .standard
            self?.viewController?.present(PaywallBuilder(mode: mode).build(), animated: true)
        }
    }
}

protocol PaywallDismissRoute {
    func dismissPaywall(followUp: PaywallFollowUp)
    func presentAllPlans()
}

extension PaywallDismissRoute where Self: BaseRouter {
    // The paywall is gone once dismissed, so the follow-up hangs off the screen it covered.
    func dismissPaywall(followUp: PaywallFollowUp) {
        let presenter = viewController?.presentingViewController
        viewController?.dismiss(animated: true) {
            guard let presenter else { return }
            switch followUp {
            case .none:
                break
            case .ask(let offer):
                let reasonSheet = PaywallReasonSheetBuilder(onAnswer: { [weak presenter] in
                    guard let offer else { return }
                    presenter?.present(PaywallBuilder(mode: .oneTimeOffer(offer)).build(), animated: true)
                }).build()
                presenter.present(reasonSheet, animated: true)
            case .offer(let offer):
                presenter.present(PaywallBuilder(mode: .oneTimeOffer(offer)).build(), animated: true)
            }
        }
    }

    // From the offer to the regular plans, without the offer taking the screen over again.
    func presentAllPlans() {
        let presenter = viewController?.presentingViewController
        viewController?.dismiss(animated: true) {
            presenter?.present(PaywallBuilder(mode: .standard).build(), animated: true)
        }
    }
}

// MARK: - Router
final class PaywallRouter: BaseRouter, PaywallDismissRoute { }
