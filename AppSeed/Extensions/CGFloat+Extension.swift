//
//  CGFloat+Extension.swift
//  AppSeed
//
//  Created by Claude on 19.01.2025.
//

import Foundation
import UIKit

extension CGFloat {

    static let maxContentWidth: CGFloat = 500
    static let widestPhoneWidth: CGFloat = 440
    // A column or pane is never narrower than the screen it was designed on.
    static let narrowestPhoneWidth: CGFloat = 375
    // Between a tab's last card and the tab bar, on every tab.
    static let scrollBottomInset: CGFloat = 8

    func clamped(min: CGFloat, max: CGFloat) -> CGFloat {
        return Swift.min(Swift.max(self, min), max)
    }

    func lerp(to: CGFloat, progress: CGFloat) -> CGFloat {
        return self + (to - self) * progress
    }
}

extension Double {

    func clamped(min: Double, max: Double) -> Double {
        return Swift.min(Swift.max(self, min), max)
    }
}

extension Float {

    func clamped(min: Float, max: Float) -> Float {
        return Swift.min(Swift.max(self, min), max)
    }
}
