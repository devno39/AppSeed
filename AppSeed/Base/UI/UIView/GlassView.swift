//
//  GlassView.swift
//  AppSeed
//
//  Created by Claude on 2.10.2026.
//

import UIKit
import SnapKit

// Glass pane for white content over a colourful background — over a plain light one, clear glass and white
// content both vanish, so pass a tint there. Set up like FloatingActionButton's: only the effect view clips,
// so the rim light survives, and content goes into `contentView` for the system's vibrant treatment.
final class GlassView: UIView {

    // MARK: - UI
    private lazy var effectView: UIVisualEffectView = {
        let view = UIVisualEffectView()
        view.clipsToBounds = true
        view.layer.cornerCurve = .continuous
        return view
    }()

    // MARK: - Constants
    // For white content over light media (paper, map, photo), where clear glass would wash out.
    static let mediaTint = UIColor.black.withAlphaComponent(0.25)

    // MARK: - Properties
    var contentView: UIView {
        effectView.contentView
    }

    // MARK: - Init
    init(cornerRadius: CGFloat, tint: UIColor? = nil) {
        super.init(frame: .zero)
        effectView.layer.cornerRadius = cornerRadius
        let effect = UIGlassEffect(style: .clear)
        effect.tintColor = tint
        effectView.effect = effect
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - Draw
extension GlassView {
    private func draw() {
        addSubview(effectView)
        effectView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }
}
