//
//  GlassCapsuleLabel.swift
//  AppSeed
//
//  Created by Claude on 5.10.2026.
//

import UIKit
import SnapKit

final class GlassCapsuleLabel: UIView {

    enum SymbolSide {
        case leading
        case trailing
    }

    // MARK: - UI
    private lazy var glassView = GlassView(cornerRadius: height / 2, tint: GlassView.mediaTint)

    private lazy var textLabel: BaseLabel = {
        let label = BaseLabel(fontSize: fontSize, fontWeight: .heavy, textColor: .white)
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return label
    }()

    private lazy var iconView: UIImageView = {
        let config = UIImage.SymbolConfiguration(pointSize: fontSize - 2, weight: .bold)
        let view = UIImageView(image: symbol.flatMap { UIImage(systemName: $0.symbolName, withConfiguration: config) })
        view.tintColor = .white
        view.contentMode = .center
        view.isHidden = symbol == nil
        return view
    }()

    private lazy var emojiLabel: BaseLabel = {
        let label = BaseLabel(fontSize: fontSize, fontWeight: .heavy, textColor: .white)
        label.isHidden = true
        return label
    }()

    private lazy var contentStack: UIStackView = {
        let views: [UIView] = symbolSide == .leading ? [iconView, emojiLabel, textLabel] : [textLabel, emojiLabel, iconView]
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 3
        return stack
    }()

    // MARK: - Properties
    private let fontSize: CGFloat
    private let height: CGFloat
    private let horizontalInset: CGFloat
    private let symbol: Symbols?
    private let symbolSide: SymbolSide

    var text: String? {
        textLabel.text
    }

    // MARK: - Init
    init(fontSize: CGFloat, height: CGFloat, horizontalInset: CGFloat = 10,
         symbol: Symbols? = nil, symbolSide: SymbolSide = .leading) {
        self.fontSize = fontSize
        self.height = height
        self.horizontalInset = horizontalInset
        self.symbol = symbol
        self.symbolSide = symbolSide
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Configure
    func configure(text: String?) {
        textLabel.text = text
    }

    // An emoji stands in for the symbol while it is set.
    func configure(text: String?, emoji: String?) {
        textLabel.text = text
        emojiLabel.text = emoji
        emojiLabel.isHidden = emoji == nil
        iconView.isHidden = symbol == nil || emoji != nil
    }
}

// MARK: - Draw
extension GlassCapsuleLabel {
    private func draw() {
        addSubview(glassView)
        glassView.contentView.addSubview(contentStack)

        glassView.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.height.equalTo(height)
        }
        contentStack.snp.makeConstraints {
            $0.centerY.equalTo(glassView)
            $0.leading.trailing.equalTo(glassView).inset(horizontalInset)
        }
    }
}
