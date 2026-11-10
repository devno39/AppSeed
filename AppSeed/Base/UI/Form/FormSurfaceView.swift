//
//  FormSurfaceView.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import UIKit
import SnapKit

// MARK: - FormSurfaceView
final class FormSurfaceView: UIView {

    static let cornerRadius: CGFloat = 20

    // MARK: - Init
    init(cornerRadius: CGFloat = FormSurfaceView.cornerRadius, tone: ColorBackground = .surface) {
        super.init(frame: .zero)
        backgroundColor = tone.color
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        clipsToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - FormGlassView
// Clear glass for the pieces inside a control-tone card (title, emoji tiles, photo slot).
final class FormGlassView: UIView {

    // MARK: - Init
    init(cornerRadius: CGFloat) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        let glass = UIVisualEffectView(effect: UIGlassEffect(style: .clear))
        glass.clipsToBounds = true
        glass.layer.cornerRadius = cornerRadius
        glass.layer.cornerCurve = .continuous
        addSubview(glass)
        glass.snp.makeConstraints { $0.edges.equalToSuperview() }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
