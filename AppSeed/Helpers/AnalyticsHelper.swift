//
//  AnalyticsHelper.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import Foundation
import FirebaseAnalytics
import Supabase

// The failures a user feels and the steps a funnel counts; reasons are error codes, never user content.
enum AnalyticsHelper {

    // MARK: - Review Prompt
    enum ReviewPromptStep: String {
        case shown
        case yes
        case later
    }

    // One event name per step: a parameter shows in reports only once registered as a custom dimension.
    static func reviewPrompt(_ step: ReviewPromptStep) {
        Analytics.logEvent("review_prompt_\(step.rawValue)", parameters: nil)
    }

    // MARK: - Funnel
    enum FunnelStep: String {
        case appleSignInTap = "apple_tap"
        case appleSignInCancel = "apple_cancel"
    }

    static func funnel(_ step: FunnelStep) {
        Analytics.logEvent("funnel_\(step.rawValue)", parameters: nil)
    }

    // MARK: - Failure
    enum FailedFlow: String {
        case login
        case purchase
    }

    static func failure(_ flow: FailedFlow, _ error: Error) {
        failure(flow, reason: reason(for: error))
    }

    static func failure(_ flow: FailedFlow, reason: String) {
        Analytics.logEvent("flow_failed", parameters: [
            "flow": flow.rawValue,
            "reason": String(reason.prefix(100))
        ])
    }

    // MARK: - Private
    private static func reason(for error: Error) -> String {
        if let postgrest = error as? PostgrestError { return postgrest.code ?? "postgrest" }
        let mirror = Mirror(reflecting: error)
        if mirror.displayStyle == .enum { return mirror.children.first?.label ?? String(describing: error) }
        let nsError = error as NSError
        return "\(nsError.domain):\(nsError.code)"
    }
}
