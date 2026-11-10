//
//  PaywallReasonSheetBuilder.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import UIKit

final class PaywallReasonSheetBuilder: BaseBuilder {

    // MARK: - Properties
    private let onAnswer: EmptyClosure?

    // MARK: - Init
    init(onAnswer: EmptyClosure?) {
        self.onAnswer = onAnswer
    }

    // MARK: - Build
    func build() -> UIViewController {
        let router = PaywallReasonSheetRouter()
        let viewModel = PaywallReasonSheetViewModel()
        // Captured by the actions, not the view model: the sheet is gone by the time a handler runs.
        let service: PaywallServiceProtocol = SupabasePaywallService()
        viewModel.sheetTitle = PaywallLocalizable.reason_title
        viewModel.sheetSubtitle = PaywallLocalizable.reason_subtitle
        // An answer is the only way out, so every close leaves a reason behind.
        viewModel.dismissesOnSwipe = false
        viewModel.actions = [
            BottomSheetAction(
                title: PaywallLocalizable.reason_price,
                subtitle: PaywallLocalizable.reason_price_subtitle,
                icon: Symbols.tag.symbolName,
                handler: { [onAnswer] in Self.answer(.price, service, onAnswer) }
            ),
            BottomSheetAction(
                title: PaywallLocalizable.reason_try_first,
                subtitle: PaywallLocalizable.reason_try_first_subtitle,
                icon: Symbols.hourglass.symbolName,
                handler: { [onAnswer] in Self.answer(.tryFirst, service, onAnswer) }
            ),
            BottomSheetAction(
                title: PaywallLocalizable.reason_just_looking,
                subtitle: PaywallLocalizable.reason_just_looking_subtitle,
                icon: Symbols.xmark.symbolName,
                handler: { [onAnswer] in Self.answer(.justLooking, service, onAnswer) }
            )
        ]

        return PaywallReasonSheetViewController(viewModel: viewModel, router: router)
    }

    // MARK: - Private
    // Every answer leads to the same place, so nobody has a reason to pick one they do not mean.
    private static func answer(_ reason: PaywallDeclineReason, _ service: PaywallServiceProtocol, _ onAnswer: EmptyClosure?) {
        reason.record(with: service)
        onAnswer?()
    }
}
