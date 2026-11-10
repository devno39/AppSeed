//
//  LanguageHelperTests.swift
//  AppSeedTests
//
//  Created by Claude on 10.11.2026.
//

import XCTest
@testable import AppSeed

final class LanguageHelperTests: XCTestCase {

    // MARK: - Supported Code
    func testRegionalVariantsMapToTheirLanguage() {
        XCTAssertEqual(LanguageHelper.supportedCode(for: "tr-TR"), "tr")
        XCTAssertEqual(LanguageHelper.supportedCode(for: "en-GB"), "en")
        XCTAssertEqual(LanguageHelper.supportedCode(for: "de"), "de")
    }

    func testUnsupportedLanguageFallsBackToEnglish() {
        XCTAssertEqual(LanguageHelper.supportedCode(for: "ja-JP"), "en")
    }

    // MARK: - Source
    // iOS Settings' per-app language lands in AppleLanguages; nothing stored may outrank it.
    func testTheSettingsLanguageWinsOverAnEarlierInAppPick() {
        let saved = UserDefaults.standard.object(forKey: "AppleLanguages")
        defer { UserDefaults.standard.set(saved, forKey: "AppleLanguages") }

        LanguageHelper.setAppLanguage("tr")
        XCTAssertEqual(LanguageHelper.selectedLanguage, "tr")

        UserDefaults.standard.set(["de-DE"], forKey: "AppleLanguages")
        XCTAssertEqual(LanguageHelper.selectedLanguage, "de")
    }
}
