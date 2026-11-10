//
//  ProfileFieldsTests.swift
//  AppSeedTests
//
//  Created by Claude on 10.11.2026.
//

import XCTest
import Supabase
@testable import AppSeed

final class ProfileFieldsTests: XCTestCase {

    // MARK: - Cleared Fields
    func testAClearedFieldIsSentAsNull() {
        let json = SupabaseUserService.json(from: ["display_name": "Ada", "birth_date": nil])

        XCTAssertEqual(json["display_name"], .string("Ada"))
        XCTAssertEqual(json["birth_date"], .null)
    }
}
