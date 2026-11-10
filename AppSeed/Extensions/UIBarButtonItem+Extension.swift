//
//  UIBarButtonItem+Extension.swift
//  AppSeed
//
//  Created by Claude on 6.10.2026.
//

import UIKit

extension UIBarButtonItem {
    // A symbol in its own glass circle: iOS 26 would otherwise merge neighbours into one capsule.
    convenience init(symbol: Symbols, target: Any?, action: Selector) {
        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        self.init(image: UIImage(systemName: symbol.symbolName, withConfiguration: config),
                  style: .plain, target: target, action: action)
        tintColor = ColorText.textPrimary.color
        sharesBackground = false
    }
}
