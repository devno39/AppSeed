//
//  LanguageHelper.swift
//  AppSeed
//
//  Created by tunay alver on 13.07.2025.
//

import UIKit

// Case order = language sheet order: alphabetical by endonym (neutral, no perceived ranking)
enum AppLanguage: String, CaseIterable {
    case german = "de"
    case english = "en"
    case spanish = "es"
    case french = "fr"
    case italian = "it"
    case turkish = "tr"

    var speechCode: String {
        switch self {
        case .german: return "de-DE"
        case .english: return "en-US"
        case .spanish: return "es-ES"
        case .french: return "fr-FR"
        case .italian: return "it-IT"
        case .turkish: return "tr-TR"
        }
    }

    var displayTitle: String {
        switch self {
        case .german: return "🇩🇪  Deutsch"
        case .english: return "🇬🇧  English"
        case .spanish: return "🇪🇸  Español"
        case .french: return "🇫🇷  Français"
        case .italian: return "🇮🇹  Italiano"
        case .turkish: return "🇹🇷  Türkçe"
        }
    }

    static var current: AppLanguage {
        AppLanguage(rawValue: LanguageHelper.selectedLanguage) ?? .english
    }
}

final class LanguageHelper {

    // AppleLanguages is the only source: iOS Settings' per-app language writes it, and so does an
    // in-app pick. A second stored choice, written back on every launch, froze the first language
    // and overrode whatever the user later picked in Settings.
    static var selectedLanguage: String {
        let preferred = UserDefaults.standard.stringArray(forKey: "AppleLanguages")?.first
            ?? Locale.preferredLanguages.first ?? "en"
        return supportedCode(for: preferred)
    }

    static func supportedCode(for preferred: String) -> String {
        AppLanguage.allCases.map(\.rawValue).first { preferred.hasPrefix($0) } ?? "en"
    }

    // Only on an in-app pick.
    static func setAppLanguage(_ code: String) {
        UserDefaults.standard.set([code], forKey: "AppleLanguages")
    }

    static func changeLanguage(to language: String) {
        guard language != selectedLanguage else { return }

        setAppLanguage(language)
        restartApp()
    }

    private static func restartApp() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let sceneDelegate = scene.delegate as? SceneDelegate
        else { return }

        let newWindow = UIWindow(windowScene: scene)
        let splashViewController = SplashBuilder().build()

        newWindow.rootViewController = splashViewController
        sceneDelegate.window = newWindow
        newWindow.makeKeyAndVisible()

        UIView.transition(with: newWindow, duration: 0.5, options: .transitionCrossDissolve, animations: {}, completion: nil)
    }
}
