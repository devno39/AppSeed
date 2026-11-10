//
//  FloatingActionButton.swift
//  AppSeed
//
//  Created by Claude on 01.03.2026.
//

import UIKit
import SnapKit

final class FloatingActionButton: UIView {

    // MARK: - Constants
    static let size: CGFloat = 48
    static let bottomPadding: CGFloat = 8
    static let contentPaddingAboveFAB: CGFloat = -8
    static let contentBottomInset: CGFloat = size + contentPaddingAboveFAB

    // MARK: - UI
    // Nav bar parity: clear interactive glass, brighter than regular.
    private lazy var glassView: UIVisualEffectView = {
        let effect = UIGlassEffect(style: .clear)
        effect.isInteractive = true
        let view = UIVisualEffectView(effect: effect)
        view.clipsToBounds = true
        view.layer.cornerRadius = FloatingActionButton.size / 2
        return view
    }()

    private lazy var iconView: UIImageView = {
        let view = UIImageView()
        view.contentMode = .center
        return view
    }()

    private lazy var button: UIButton = {
        let button = UIButton(type: .custom)
        button.addTarget(self, action: #selector(tapped), for: .touchUpInside)
        return button
    }()

    // MARK: - Closure
    var onTap: EmptyClosure?

    // MARK: - Init
    override init(frame: CGRect) {
        super.init(frame: frame)
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: FloatingActionButton.size, height: FloatingActionButton.size)
    }

    // MARK: - Public
    func setIcon(name: String, color: UIColor) {
        // Match nav bar button glyphs — 16 medium for visual parity.
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        iconView.image = UIImage(systemName: name, withConfiguration: symbolConfig)?
            .withRenderingMode(.alwaysTemplate)
        iconView.tintColor = color
    }

    func animateIcon(to name: String, color: UIColor) {
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        guard let image = UIImage(systemName: name, withConfiguration: symbolConfig) else { return }
        iconView.setSymbolImage(image.withRenderingMode(.alwaysTemplate), contentTransition: .replace.downUp)
        iconView.tintColor = color
    }

    // MARK: - Actions
    @objc private func tapped() {
        UIView.animate(withDuration: 0.12, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.8, options: .curveEaseInOut) {
            self.transform = CGAffineTransform(scaleX: 0.88, y: 0.88)
        } completion: { _ in
            UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.6) {
                self.transform = .identity
            }
        }
        onTap?()
    }
}

// MARK: - Draw
extension FloatingActionButton {
    private func draw() {
        addSubview(glassView)
        // Icon inside contentView picks up the system vibrant foreground treatment.
        glassView.contentView.addSubview(iconView)
        addSubview(button)

        glassView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }

        iconView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }

        button.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.width.height.equalTo(FloatingActionButton.size)
        }
    }
}
