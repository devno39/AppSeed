import Foundation
import os

enum LogLevel: String {
    case debug   = "🔍"
    case success = "✅"
    case info    = "ℹ️"
    case warning = "⚠️"
    case error   = "❌"
}

// Public: messages carry ids and states, never user content — that goes in `.debug`, which shows
// in Xcode's console while attached and is not persisted. Everything else is kept for `log show`.
struct Logger {
    enum LogType: String {
        case general      = "GENERAL"
        case lifecycle    = "LIFECYCLE"
        case iap          = "IAP"
        case network      = "NETWORK"
        case remoteConfig = "RemoteConfig"
        case firestore    = "Firestore"
        case keychain     = "Keychain"
        case notification = "Notification"
        case tracking     = "Tracking"
        case location     = "Location"
        case supabase     = "Supabase"
        case push         = "Push"
        case widget       = "Widget"
    }

    static var enabledTypes: Set<LogType> = [.general, .lifecycle, .iap, .network, .remoteConfig, .supabase, .push, .location, .widget]

    private static let subsystem = Bundle.main.bundleIdentifier ?? "AppSeed"

    static func log(
        _ level: LogLevel = .info,
        _ type: LogType = .general,
        _ message: String,
        file: String = #fileID,
        line: Int = #line,
        function: String = #function
    ) {
        guard enabledTypes.contains(type) else { return }

        let filename = (file as NSString).lastPathComponent
        let text = "\(level.rawValue) \(message) (\(filename):\(line)) -> \(function)"
        let logger = os.Logger(subsystem: subsystem, category: type.rawValue)

        switch level {
        case .debug: logger.debug("\(text, privacy: .public)")
        case .error: logger.error("\(text, privacy: .public)")
        case .warning: logger.warning("\(text, privacy: .public)")
        case .info, .success: logger.notice("\(text, privacy: .public)")
        }
    }
}

@inline(__always)
func log(
    _ level: LogLevel = .info,
    _ type: Logger.LogType = .general,
    _ message: String,
    file: String = #fileID,
    line: Int = #line,
    function: String = #function
) {
    Logger.log(level, type, message, file: file, line: line, function: function)
}
