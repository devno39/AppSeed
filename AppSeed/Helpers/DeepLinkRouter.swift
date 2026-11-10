//
//  DeepLinkRouter.swift
//  AppSeed
//
//  Created by Claude on 25.07.2026.
//

import UIKit
import UserNotifications

// Template deep-link router: guards the app's URL scheme, maps an allowlist
// of hosts to tab indices, and survives the cold-launch race (capture the URL
// before the tab bar is root, drain it once setToWindow installs the tab bar).
// Extend DeepLinkHost per app; keep the scheme in sync with Info.plist's
// CFBundleURLTypes.
final class DeepLinkRouter {
    static let shared = DeepLinkRouter()
    private init() {}

    private static let scheme = "appseed"

    // Cold-launch URL captured before the tab bar is root; drained once the tab
    // bar takes over. Consume-on-read (drain nils it before routing) so a URL
    // cannot leak across sign-out boundaries.
    private var pendingURL: URL?

    // Allowlist — unknown hosts are logged + dropped (defense in depth).
    private enum DeepLinkHost: String {
        case home
        case items
        case paywall

        var tabIndex: Int {
            switch self {
            case .home, .paywall: return 0
            case .items:          return 1
            }
        }
    }

    // MARK: - Capture (cold launch)
    func capture(from options: UIScene.ConnectionOptions) {
        if let url = options.urlContexts.first?.url {
            pendingURL = url
        } else if let response = options.notificationResponse,
                  let url = Self.url(for: response.notification.request) {
            // Fallback: a cold-launch banner tap can reach the notification delegate with no response.
            pendingURL = url
        }
        log(.info, .general, "DeepLinkRouter capture — pending host=\(pendingURL?.host ?? "nil")")
    }

    // MARK: - Push payload
    // "t" is the host; "id" travels as `?id=` for the scene that owns the host to read.
    static func url(for request: UNNotificationRequest) -> URL? {
        let userInfo = request.content.userInfo
        guard let type = userInfo["t"] as? String,
              var components = URLComponents(string: "\(scheme)://\(type)") else { return nil }
        if let id = userInfo["id"] as? String {
            components.queryItems = [URLQueryItem(name: "id", value: id)]
        }
        return components.url
    }

    // MARK: - Handle (warm)
    func handle(url: URL) {
        route(url: url)
    }

    // MARK: - Drain (after window swap to tab bar)
    func drainPending() {
        guard let url = pendingURL else { return }
        pendingURL = nil
        log(.info, .general, "DeepLinkRouter drain: routing \(url.host ?? "-")")
        route(url: url)
    }

    // MARK: - Route
    private func route(url: URL) {
        guard url.scheme == Self.scheme, let hostString = url.host else { return }

        guard let host = DeepLinkHost(rawValue: hostString) else {
            log(.warning, .general, "DeepLinkRouter dropped — unknown host: \(hostString)")
            return
        }

        // Splash still root on cold-launch — hold until setToWindow drains.
        guard let tabBar = UIApplication.shared.sceneDelegate?.window?.rootViewController as? UITabBarController else {
            log(.info, .general, "DeepLinkRouter: tab bar not yet root, deferring \(hostString)")
            pendingURL = url
            return
        }

        log(.info, .general, "DeepLinkRouter routing: \(hostString)")
        tabBar.selectedIndex = host.tabIndex

        guard host == .paywall else { return }
        // Async so the tab switch commits before the sheet presents.
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: .openPaywallRequested, object: nil)
        }
    }
}
