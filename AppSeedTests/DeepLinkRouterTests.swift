//
//  DeepLinkRouterTests.swift
//  AppSeedTests
//
//  Created by Claude on 10.11.2026.
//

import UserNotifications
import XCTest
@testable import AppSeed

final class DeepLinkRouterTests: XCTestCase {

    // MARK: - Push Payload
    func testTypeBecomesTheHost() {
        let url = DeepLinkRouter.url(for: request(["t": "items"]))
        XCTAssertEqual(url?.absoluteString, "appseed://items")
    }

    func testIdTravelsAsQuery() {
        let url = DeepLinkRouter.url(for: request(["t": "items", "id": "42"]))
        XCTAssertEqual(url?.host, "items")
        XCTAssertEqual(URLComponents(url: url!, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value, "42")
    }

    func testPayloadWithoutTypeHasNoURL() {
        XCTAssertNil(DeepLinkRouter.url(for: request(["id": "42"])))
    }

    // MARK: - Private
    private func request(_ userInfo: [AnyHashable: Any]) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.userInfo = userInfo
        return UNNotificationRequest(identifier: "test", content: content, trigger: nil)
    }
}
