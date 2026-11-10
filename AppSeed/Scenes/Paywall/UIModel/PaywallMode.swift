//
//  PaywallMode.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import Foundation

// One paywall, two jobs: the regular plan picker, and the one-time lifetime offer.
enum PaywallMode {
    case standard
    case oneTimeOffer(OneTimeOffer)

    var offer: OneTimeOffer? {
        if case .oneTimeOffer(let offer) = self { return offer }
        return nil
    }
}

// What a close without a purchase leads to: nothing, the "what held you back?" sheet (with the offer
// behind it only when the offer is switched on), or the offer alone for someone who already answered.
enum PaywallFollowUp {
    case none
    case ask(offer: OneTimeOffer?)
    case offer(OneTimeOffer)
}
