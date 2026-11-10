//
//  GlassActionButton.swift
//  AppSeed
//
//  Created by Claude on 4.10.2026.
//

import UIKit
import SnapKit

final class GlassActionButton: UIControl {

    // MARK: - UI
    private lazy var glassView: GlassView = {
        let view = GlassView(cornerRadius: size / 2, tint: GlassView.mediaTint)
        view.isUserInteractionEnabled = false
        return view
    }()

    private lazy var iconView: UIImageView = {
        let view = UIImageView()
        view.tintColor = .white
        view.contentMode = .center
        return view
    }()

    // MARK: - Constants
    private let size: CGFloat = 48

    // MARK: - Init
    init(symbol: Symbols) {
        super.init(frame: .zero)
        setSymbol(symbol)
        addTarget(self, action: #selector(pressed), for: [.touchDown, .touchDragEnter])
        addTarget(self, action: #selector(released), for: [.touchUpInside, .touchUpOutside, .touchDragExit, .touchCancel])
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Configure
    func setSymbol(_ symbol: Symbols) {
        iconView.image = symbol.symbol(size: 18, weight: .semibold)
    }

    // MARK: - Actions
    @objc private func pressed() {
        UIView.animate(withDuration: 0.15) { self.transform = CGAffineTransform(scaleX: 0.9, y: 0.9) }
    }

    @objc private func released() {
        UIView.animate(withDuration: 0.2) { self.transform = .identity }
    }
}

// MARK: - Draw
extension GlassActionButton {
    private func draw() {
        addSubview(glassView)
        glassView.contentView.addSubview(iconView)
        snp.makeConstraints { $0.size.equalTo(size) }
        glassView.snp.makeConstraints { $0.edges.equalToSuperview() }
        iconView.snp.makeConstraints { $0.edges.equalToSuperview() }
    }
}
