//
//  AccentSurfaceView.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import UIKit

// The accent as a surface for white content (ColorText.onAccent): the palette's primary, deepening
// toward the bottom so white still reads on the pale presets.
final class AccentSurfaceView: UIView {

    // MARK: - Constants
    private let depth: CGFloat = 0.18

    // MARK: - UI
    private lazy var gradientLayer = CAGradientLayer()

    // MARK: - Init
    init(cornerRadius: CGFloat) {
        super.init(frame: .zero)
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        clipsToBounds = true
        layer.addSublayer(gradientLayer)
        paint()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layout
    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradientLayer.frame = bounds
        CATransaction.commit()
    }

    // MARK: - Private
    private func paint() {
        let accent = Palette.palette1.color
        gradientLayer.colors = [accent.cgColor, accent.blended(with: .black, amount: depth).cgColor]
    }
}

// MARK: - PaletteUpdatable
extension AccentSurfaceView: PaletteUpdatable {
    @objc dynamic func updatePaletteColors() {
        paint()
    }
}
