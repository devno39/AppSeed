//
//  PaywallViewModel.swift
//  AppSeed
//
//  Created by Claude on 25.07.2026.
//

import UIKit
import RevenueCat

// MARK: - Source
protocol PaywallViewModelDataSource {
    var mode: PaywallMode { get }
    var hasPrices: Bool { get }
    var monthlyPrice: String { get }
    var yearlyPrice: String { get }
    var yearlyDiscountBadge: String? { get }
    var yearlyCaption: String { get }
}

// MARK: - Function
protocol PaywallViewModelFunctionSource {
    func fetchOfferings()
    func ctaTitle(for plan: UserPlan) -> String
    func purchase(plan: UserPlan, completion: @escaping AnyClosure<IAPHelper.PurchaseOutcome>)
    func restore(completion: @escaping AnyClosure<IAPHelper.PurchaseOutcome>)
    func registerDismissal() -> PaywallFollowUp
    func openTerms()
    func openPrivacy()
}

// MARK: - Protocol
protocol PaywallViewModelProtocol: BaseViewModelProtocol,
                                   PaywallViewModelDataSource,
                                   PaywallViewModelFunctionSource {}

// MARK: - ViewModel
final class PaywallViewModel: BaseViewModel, PaywallViewModelProtocol {

    // MARK: - Closure
    var onPricesLoaded: EmptyClosure?
    var onTrialEligibilityResolved: EmptyClosure?

    // MARK: - Properties
    let mode: PaywallMode
    private var offerings: Offerings?
    private(set) var monthlyPrice: String = ""
    private(set) var yearlyPrice: String = ""
    private(set) var yearlyDiscountBadge: String?
    // False until StoreKit confirms: the paywall must not promise a trial it cannot deliver.
    private(set) var isTrialEligible = false
    private var trialDays = 7

    // MARK: - Init
    init(mode: PaywallMode) {
        self.mode = mode
        super.init()
        fetchOfferings()
    }

    // MARK: - DataSource
    var hasPrices: Bool {
        !monthlyPrice.isEmpty && !yearlyPrice.isEmpty
    }

    var yearlyCaption: String {
        isTrialEligible ? String(format: PaywallLocalizable.yearly_caption_trial, trialDays) : PaywallLocalizable.plan_per_year
    }

    func ctaTitle(for plan: UserPlan) -> String {
        plan == .yearly && isTrialEligible ? String(format: PaywallLocalizable.cta_trial, trialDays) : PaywallLocalizable.cta_continue
    }

    // MARK: - Offerings
    func fetchOfferings() {
        IAPHelper.shared.getOfferings { [weak self] offerings in
            guard let self, let offerings else { return }
            self.offerings = offerings

            if let monthly = offerings.current?.monthly {
                self.monthlyPrice = monthly.localizedPriceString
            }
            if let annual = offerings.current?.annual {
                self.yearlyPrice = annual.localizedPriceString
                if let days = annual.storeProduct.introductoryDiscount?.subscriptionPeriod.days {
                    self.trialDays = days
                }
            }

            self.yearlyDiscountBadge = self.calculateYearlyDiscountBadge(from: offerings)
            // Prices first; eligibility is a second round trip the paywall need not wait on.
            self.onPricesLoaded?()
            self.resolveTrialEligibility()
        }
    }

    // MARK: - Trial Eligibility
    private func resolveTrialEligibility() {
        guard let annual = offerings?.current?.annual,
              annual.storeProduct.introductoryDiscount != nil else { return }

        IAPHelper.shared.isEligibleForIntroOffer(product: annual.storeProduct) { [weak self] eligible in
            guard let self, eligible else { return }
            self.isTrialEligible = true
            self.onTrialEligibilityResolved?()
        }
    }

    // MARK: - Discount
    private func calculateYearlyDiscountBadge(from offerings: Offerings) -> String? {
        guard let monthly = offerings.current?.monthly,
              let annual = offerings.current?.annual,
              let percent = annual.storeProduct.price
                .discountPercent(against: monthly.storeProduct.price * 12) else { return nil }

        return String(format: PaywallLocalizable.plan_save, percent)
    }

    // MARK: - Purchase
    func purchase(plan: UserPlan, completion: @escaping AnyClosure<IAPHelper.PurchaseOutcome>) {
        guard let package = package(for: plan) else {
            completion(.failed)
            return
        }
        IAPHelper.shared.purchase(package: package, completion: completion)
    }

    // MARK: - Restore
    func restore(completion: @escaping AnyClosure<IAPHelper.PurchaseOutcome>) {
        IAPHelper.shared.restorePurchases(completion: completion)
    }

    // MARK: - Dismissal
    // Every close without a purchase counts; the third one asks why, and the offer follows if it is on.
    func registerDismissal() -> PaywallFollowUp {
        // Closing the offer itself is the answer; it never asks again.
        guard mode.offer == nil else { return .none }
        switch OneTimeOfferManager.registerDismissal() {
        case .none:
            return .none
        case .ask:
            OneTimeOfferManager.markAsked()
            guard OneTimeOfferManager.isOfferEnabled else { return .ask(offer: nil) }
            return .ask(offer: OneTimeOfferManager.offer(from: offerings))
        case .offerOnly:
            return OneTimeOfferManager.offer(from: offerings).map { .offer($0) } ?? .none
        }
    }

    // MARK: - Links
    func openTerms() {
        guard let url = URL(string: Configuration.termsURL) else { return }
        UIApplication.shared.open(url)
    }

    func openPrivacy() {
        guard let url = URL(string: Configuration.privacyURL) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - Private
    private func package(for plan: UserPlan) -> Package? {
        if let offer = mode.offer { return offer.package }
        switch plan {
        case .monthly: return offerings?.current?.monthly
        case .yearly:  return offerings?.current?.annual
        case .free, .lifetime: return nil
        }
    }
}
