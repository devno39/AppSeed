//
//  HudView.swift
//  AppSeed
//
//  Created by tunay alver on 4.01.2024.
//

import UIKit
import SnapKit

final class HudView: UIView {

    // MARK: - UI
    private lazy var loadingView = GlassLoadingView(tint: Palette.palette1.color)

    // MARK: - Init
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = ColorBackground.backgroundPrimary.color.withAlphaComponent(0.5)
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            loadingView.startAnimating()
        }
    }
}

// MARK: - Draw
extension HudView {
    private func draw() {
        addSubview(loadingView)
        loadingView.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
    }
}
