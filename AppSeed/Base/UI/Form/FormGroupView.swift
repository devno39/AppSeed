//
//  FormGroupView.swift
//  AppSeed
//
//  Created by Claude on 6.10.2026.
//

import UIKit
import SnapKit

// MARK: - FormGroupView
// Rows stacked on one surface with hairlines between them, the way iOS groups settings.
final class FormGroupView: UIView {

    // MARK: - UI
    private lazy var surfaceView = FormSurfaceView(tone: .control)

    private lazy var stackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        return stack
    }()

    // MARK: - Constants
    private let separatorInset: CGFloat = 56

    // MARK: - Init
    init(rows: [UIView]) {
        super.init(frame: .zero)
        draw(rows: rows)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

// MARK: - Draw
extension FormGroupView {
    private func draw(rows: [UIView]) {
        addSubview(surfaceView)
        surfaceView.addSubview(stackView)
        surfaceView.snp.makeConstraints { $0.edges.equalToSuperview() }
        stackView.snp.makeConstraints { $0.edges.equalToSuperview() }

        for (index, row) in rows.enumerated() {
            if index > 0 {
                let separator = UIView()
                let line = UIView()
                line.backgroundColor = ColorText.textPrimary.color.withAlphaComponent(0.07)
                separator.addSubview(line)
                line.snp.makeConstraints {
                    $0.top.bottom.trailing.equalToSuperview()
                    $0.leading.equalToSuperview().offset(separatorInset)
                    $0.height.equalTo(1 / UIScreen.main.scale)
                }
                stackView.addArrangedSubview(separator)
            }
            stackView.addArrangedSubview(row)
        }
    }
}

// MARK: - FormRowView
// A small accent square with the row's symbol, its name, and the current value on the trailing edge.
final class FormRowView: UIView {

    // MARK: - UI
    private lazy var iconTile = AccentSurfaceView(cornerRadius: FormSurfaceView.cornerRadius - (height - tileSize) / 2)

    private lazy var iconView: UIImageView = {
        let view = UIImageView()
        view.tintColor = ColorText.onAccent.color
        view.contentMode = .center
        return view
    }()

    private lazy var titleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 15, fontWeight: .bold, textColor: ColorText.textPrimary.color)
        label.numberOfLines = 1
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        return label
    }()

    private lazy var valueLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 15, fontWeight: .semibold, textColor: ColorText.textPrimary.color)
        label.numberOfLines = 1
        label.textAlignment = .right
        return label
    }()

    private lazy var valueImageView: UIImageView = {
        let view = UIImageView()
        view.contentMode = .scaleAspectFit
        return view
    }()

    private lazy var chevronView: UIImageView = {
        let config = UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
        let view = UIImageView(image: UIImage(systemName: Symbols.chevron_right.symbolName, withConfiguration: config))
        view.tintColor = ColorText.textSecondary.color.withAlphaComponent(0.5)
        view.setContentHuggingPriority(.required, for: .horizontal)
        return view
    }()

    // MARK: - Constants
    private let height: CGFloat = 50
    private let tileSize: CGFloat = 30
    private let inset: CGFloat = 14
    private let valueImageHeight: CGFloat = 14

    // MARK: - Properties
    private var valueImageWidth: Constraint?

    // MARK: - Closure
    var onTap: EmptyClosure?

    // MARK: - Init
    init(symbol: String, title: String, isTappable: Bool = true, showsChevron: Bool = true) {
        super.init(frame: .zero)
        let config = UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        iconView.image = UIImage(systemName: symbol, withConfiguration: config)
        titleLabel.text = title
        chevronView.isHidden = !(isTappable && showsChevron)
        draw()
        if isTappable {
            addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Configure
    func setValue(_ value: String?, isPlaceholder: Bool = false) {
        valueLabel.text = value
        valueLabel.textColor = isPlaceholder
            ? ColorText.textSecondary.color.withAlphaComponent(0.6)
            : ColorText.textPrimary.color
    }

    func setValueImage(_ image: UIImage) {
        valueImageView.image = image
        valueImageWidth?.update(offset: valueImageHeight * image.size.width / max(image.size.height, 1))
    }

    // MARK: - Actions
    @objc private func handleTap() {
        onTap?()
    }
}

// MARK: - FormRowView Draw
extension FormRowView {
    private func draw() {
        addSubview(iconTile)
        iconTile.addSubview(iconView)
        addSubview(titleLabel)
        addSubview(valueLabel)
        addSubview(valueImageView)
        addSubview(chevronView)

        snp.makeConstraints { $0.height.equalTo(height) }
        iconTile.snp.makeConstraints {
            $0.leading.equalToSuperview().inset(inset)
            $0.centerY.equalToSuperview()
            $0.size.equalTo(tileSize)
        }
        iconView.snp.makeConstraints { $0.center.equalToSuperview() }
        titleLabel.snp.makeConstraints {
            $0.leading.equalTo(iconTile.snp.trailing).offset(12)
            $0.centerY.equalToSuperview()
        }
        chevronView.snp.makeConstraints {
            $0.trailing.equalToSuperview().inset(inset)
            $0.centerY.equalToSuperview()
            if chevronView.isHidden { $0.width.equalTo(0) }
        }
        valueLabel.snp.makeConstraints {
            $0.trailing.equalTo(chevronView.snp.leading).offset(chevronView.isHidden ? 0 : -8)
            $0.leading.greaterThanOrEqualTo(titleLabel.snp.trailing).offset(12)
            $0.centerY.equalToSuperview()
        }
        valueImageView.snp.makeConstraints {
            $0.trailing.equalTo(valueLabel)
            $0.leading.greaterThanOrEqualTo(titleLabel.snp.trailing).offset(12)
            $0.centerY.equalToSuperview()
            $0.height.equalTo(valueImageHeight)
            valueImageWidth = $0.width.equalTo(0).constraint
        }
    }
}
