//
//  ResizingFlowLayout.swift
//  AppSeed
//
//  Created by Claude on 17.10.2026.
//

import UIKit

// A flow layout that asks its delegate for item sizes again when the collection changes size (a fold,
// a turn, a resized card). The stock one keeps the sizes it already has.
final class ResizingFlowLayout: UICollectionViewFlowLayout {
    override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        isResize(to: newBounds) || super.shouldInvalidateLayout(forBoundsChange: newBounds)
    }

    override func invalidationContext(forBoundsChange newBounds: CGRect) -> UICollectionViewLayoutInvalidationContext {
        let context = super.invalidationContext(forBoundsChange: newBounds)
        if isResize(to: newBounds), let flowContext = context as? UICollectionViewFlowLayoutInvalidationContext {
            flowContext.invalidateFlowLayoutDelegateMetrics = true
        }
        return context
    }

    private func isResize(to newBounds: CGRect) -> Bool {
        guard let collectionView else { return false }
        return newBounds.size != collectionView.bounds.size
    }
}
