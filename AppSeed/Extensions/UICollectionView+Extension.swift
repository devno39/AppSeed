//
//  UICollectionView+Extension.swift
//  AppSeed
//
//  Created by tunay alver on 15.09.2023.
//

import UIKit

extension UICollectionView {
    func register<T: UICollectionViewCell>(_: T.Type) where T: BaseCollectionViewCell {
        register(T.self, forCellWithReuseIdentifier: T.identifier)
    }

    func dequeueReusableCell<T: UICollectionViewCell>(for indexPath: IndexPath) -> T where T: ReusableView {
        guard let cell = dequeueReusableCell(withReuseIdentifier: T.identifier, for: indexPath) as? T else {
            fatalError("Could not dequeue cell with identifier: \(T.identifier)")
        }
        return cell
    }

    func dequeueReusableCell<T: UICollectionReusableView>(ofKind: String, for indexPath: IndexPath) -> T where T: ReusableView {
        guard let cell = dequeueReusableSupplementaryView(ofKind: ofKind, withReuseIdentifier: T.identifier, for: indexPath) as? T else {
            fatalError("Could not dequeue cell with identifier: \(T.identifier)")
        }
        return cell
    }

    func registerHeader<T: UICollectionReusableView>(_: T.Type) where T: ReusableView {
        register(T.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader, withReuseIdentifier: T.identifier)
    }

    func registerFooter<T: UICollectionReusableView>(_: T.Type) where T: ReusableView {
        register(T.self, forSupplementaryViewOfKind: UICollectionView.elementKindSectionFooter, withReuseIdentifier: T.identifier)
    }

    func isValid(indexPath: IndexPath) -> Bool {
        guard indexPath.section < numberOfSections,
              indexPath.row < numberOfItems(inSection: indexPath.section)
        else { return false }
        return true
    }
}

// MARK: - Grid
extension UICollectionView {
    // Inside the safe area: the phone's column count, and more once an item would outgrow its size on the widest phone.
    func gridItemWidth(spacing: CGFloat, phoneColumns: Int) -> CGFloat {
        let width = bounds.width - safeAreaInsets.left - safeAreaInsets.right
        let widestPhoneItem = (.widestPhoneWidth - spacing * CGFloat(phoneColumns + 1)) / CGFloat(phoneColumns)
        let fitting = ((width - spacing) / (widestPhoneItem + spacing) - 0.01).rounded(.up)
        let columns = max(CGFloat(phoneColumns), fitting)
        return ((width - spacing * (columns + 1)) / columns).rounded(.down)
    }
}
