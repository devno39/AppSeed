//
//  GlassLockBadgeView.swift
//  AppSeed
//
//  Created by Claude on 7.10.2026.
//

import UIKit
import SnapKit

final class GlassLockBadgeView: UIView {

    // MARK: - UI
    private lazy var glassView = GlassView(cornerRadius: size / 2, tint: GlassView.mediaTint)

    private lazy var iconView: UIImageView = {
        let config = UIImage.SymbolConfiguration(pointSize: 8, weight: .bold)
        let view = UIImageView(image: UIImage(systemName: Symbols.lock_fill.symbolName, withConfiguration: config))
        view.tintColor = .white
        return view
    }()

    // MARK: - Constants
    private let size: CGFloat = 18

    // MARK: - Init
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - Draw
extension GlassLockBadgeView {
    private func draw() {
        addSubview(glassView)
        addSubview(iconView)

        glassView.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.size.equalTo(size)
        }
        iconView.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
    }
}
