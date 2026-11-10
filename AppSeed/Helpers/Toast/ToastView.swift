//
//  ToastView.swift
//  AppSeed
//
//  Created by Claude on 30.03.2026.
//

import UIKit
import SnapKit

final class ToastView: UIView {

    // MARK: - UI
    // Opaque accent: a toast lands on photos, maps and plain pages alike and must read the same on each.
    private lazy var accentView = AccentSurfaceView(cornerRadius: cornerRadius)

    private lazy var iconGlass = GlassView(cornerRadius: cornerRadius - inset, tint: GlassView.mediaTint)

    private lazy var symbolView: UIImageView = {
        let view = UIImageView()
        view.contentMode = .center
        view.tintColor = ColorText.onAccent.color
        return view
    }()

    private lazy var titleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 14, fontWeight: .heavy, textColor: ColorText.onAccent.color)
        label.numberOfLines = 0
        return label
    }()

    private lazy var subtitleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 12, fontWeight: .bold, textColor: ColorText.onAccent.color.withAlphaComponent(0.85))
        label.numberOfLines = 0
        return label
    }()

    private lazy var labelStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        stack.axis = .vertical
        stack.spacing = 2
        return stack
    }()

    private lazy var stackView: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [iconGlass, labelStack])
        stack.axis = .horizontal
        stack.spacing = 12
        stack.alignment = .center
        return stack
    }()

    // MARK: - Constants
    private let cornerRadius: CGFloat = 22
    private let iconSize: CGFloat = 40
    private let inset: CGFloat = 11

    // MARK: - Init
    init(icon: Symbols?, title: String, subtitle: String?) {
        super.init(frame: .zero)
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.3
        layer.shadowRadius = 12
        layer.shadowOffset = .zero
        configure(icon: icon, title: title, subtitle: subtitle)
        draw()
        setupPanDismiss()
        observePaletteChanges()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layout
    // Nested stack views don't reliably hand a wrap width to multiline labels on the first pass — pin it here so long text wraps instead of truncating.
    override func layoutSubviews() {
        super.layoutSubviews()
        let wrapWidth = labelStack.bounds.width
        guard wrapWidth > 0 else { return }
        titleLabel.preferredMaxLayoutWidth = wrapWidth
        subtitleLabel.preferredMaxLayoutWidth = wrapWidth
    }

    // MARK: - Appearance
    // Self-observes palette — global toasts attach to the key window, bypassing BaseViewController's traversal.
    private func observePaletteChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updatePaletteColors),
            name: .paletteDidChange,
            object: nil
        )
    }

    // MARK: - Configure
    private func configure(icon: Symbols?, title: String, subtitle: String?) {
        titleLabel.text = title
        subtitleLabel.text = subtitle
        subtitleLabel.isHidden = subtitle == nil
        iconGlass.isHidden = icon == nil
        let config = UIImage.SymbolConfiguration(pointSize: 17, weight: .bold)
        symbolView.image = icon.flatMap { UIImage(systemName: $0.symbolName, withConfiguration: config) }
    }

    // MARK: - Gesture
    private func setupPanDismiss() {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        addGestureRecognizer(pan)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: self)

        switch gesture.state {
        case .changed:
            guard translation.y < 0 else { return }
            transform = CGAffineTransform(translationX: 0, y: translation.y)
        case .ended:
            let velocity = gesture.velocity(in: self)
            if translation.y < -30 || velocity.y < -500 {
                ToastHelper.dismissByUser()
            } else {
                UIView.animate(withDuration: 0.2) {
                    self.transform = .identity
                }
            }
        default:
            break
        }
    }
}

// MARK: - PaletteUpdatable
extension ToastView: PaletteUpdatable {
    @objc dynamic func updatePaletteColors() {
        accentView.updatePaletteColors()
    }
}

// MARK: - Draw
extension ToastView {
    private func draw() {
        addSubview(accentView)
        addSubview(stackView)
        iconGlass.contentView.addSubview(symbolView)

        accentView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        stackView.snp.makeConstraints {
            $0.top.bottom.leading.equalToSuperview().inset(inset)
            $0.trailing.equalToSuperview().inset(16)
        }
        iconGlass.snp.makeConstraints {
            $0.size.equalTo(iconSize)
        }
        symbolView.snp.makeConstraints {
            $0.center.equalTo(iconGlass)
        }
    }
}
