//
//  WhatsNewManagerTests.swift
//  AppSeedTests
//
//  Created by Claude on 10.11.2026.
//

import XCTest
@testable import AppSeed

final class WhatsNewManagerTests: XCTestCase {

    // MARK: - Minor Version
    func testPatchReleaseSharesTheMinorVersion() {
        XCTAssertEqual(WhatsNewManager.minorVersion("1.2.0"), WhatsNewManager.minorVersion("1.2.1"))
    }

    func testMinorReleaseIsNew() {
        XCTAssertNotEqual(WhatsNewManager.minorVersion("1.1.4"), WhatsNewManager.minorVersion("1.2.0"))
    }

    func testFirstInstallIsNew() {
        XCTAssertNotEqual(WhatsNewManager.minorVersion(""), WhatsNewManager.minorVersion("1.2.0"))
    }
}
