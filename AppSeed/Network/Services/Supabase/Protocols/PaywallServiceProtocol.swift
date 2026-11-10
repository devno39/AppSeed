//
//  PaywallServiceProtocol.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import Foundation

protocol PaywallServiceProtocol {

    // MARK: - Decline
    func recordDecline(reason: PaywallDeclineReason, storefront: String?, appVersion: String)
}
