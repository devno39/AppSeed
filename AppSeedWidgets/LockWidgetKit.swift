//
//  LockWidgetKit.swift
//  AppSeedWidgets
//
//  Created by Claude on 10.11.2026.
//

import SwiftUI
import WidgetKit

// MARK: - Type
// The Lock Screen draws one colour at a few opacities, so hierarchy comes through in type alone.
enum LockType {
    static func number(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black, design: .rounded)
    }

    static let label = Font.system(size: 12, weight: .heavy, design: .rounded)
    static let caption = Font.system(size: 11, weight: .bold, design: .rounded)
    static let unit = Font.system(size: 9, weight: .heavy, design: .rounded)
}

// MARK: - Ring
struct LockRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(.tertiary, lineWidth: 4.5)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(.primary, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(3)
    }
}

// MARK: - Glass Emoji
// The Lock Screen greys emoji; that is the system's call.
struct LockGlassEmoji: View {
    let emoji: String
    var size: CGFloat = 18

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.6))
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .frame(width: size, height: size)
            .background(Circle().fill(.tertiary))
    }
}

// MARK: - Locked
// Premium accessory kinds render this for a free user; vibrant monochrome, so no WidgetColors.
struct LockedAccessoryWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let title: String

    var body: some View {
        if family == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text(title)
                        .font(LockType.label)
                        .lineLimit(1)
                }
                Text(WidgetLocalizable.pro)
                    .font(LockType.number(17))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(WidgetLocalizable.tapToUnlock)
                    .font(LockType.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 2) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 14, weight: .bold))
                    Text(WidgetLocalizable.pro)
                        .font(LockType.unit)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(4)
            }
        }
    }
}
