//
//  GlassLoadingView.swift
//  AppSeed
//
//  Created by Claude on 4.10.2026.
//

import UIKit
import SnapKit

// Three white dots breathing in a small glass capsule. Shaped like UIActivityIndicatorView — place it
// where the content will appear, start, stop. Over a light background pass a strong tint (HudView: the accent).
final class GlassLoadingView: UIView {

    // MARK: - UI
    private lazy var glassView: GlassView = {
        let view = GlassView(cornerRadius: height / 2, tint: tint)
        view.isUserInteractionEnabled = false
        return view
    }()

    private lazy var dots: [UIView] = (0..<3).map { _ in
        let dot = UIView()
        dot.backgroundColor = .white
        dot.layer.cornerRadius = dotSize / 2
        return dot
    }

    private lazy var dotsStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: dots)
        stack.spacing = 6
        stack.alignment = .center
        return stack
    }()

    // MARK: - Constants
    private let height: CGFloat = 32
    private let dotSize: CGFloat = 7
    private let pulseDuration: CFTimeInterval = 0.9
    private let pulseKey = "pulse"

    // MARK: - Properties
    private let tint: UIColor

    // MARK: - Init
    init(tint: UIColor = GlassView.mediaTint) {
        self.tint = tint
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        alpha = 0
        isHidden = true
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public
    func startAnimating() {
        isHidden = false
        for (offset, dot) in dots.enumerated() {
            dot.layer.removeAnimation(forKey: pulseKey)
            dot.layer.add(pulse(delay: Double(offset) * pulseDuration / 4), forKey: pulseKey)
        }
        UIView.animate(withDuration: 0.2) { self.alpha = 1 }
    }

    func stopAnimating() {
        UIView.animate(withDuration: 0.2) {
            self.alpha = 0
        } completion: { _ in
            guard self.alpha == 0 else { return }
            self.isHidden = true
            self.dots.forEach { $0.layer.removeAnimation(forKey: self.pulseKey) }
        }
    }

    // MARK: - Private
    private func pulse(delay: CFTimeInterval) -> CAAnimationGroup {
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.6
        scale.toValue = 1
        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = 0.4
        opacity.toValue = 1

        let group = CAAnimationGroup()
        group.animations = [scale, opacity]
        group.duration = pulseDuration / 2
        group.autoreverses = true
        group.repeatCount = .infinity
        group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        group.beginTime = CACurrentMediaTime() + delay
        group.fillMode = .backwards
        return group
    }
}

// MARK: - Draw
extension GlassLoadingView {
    private func draw() {
        addSubview(glassView)
        glassView.contentView.addSubview(dotsStack)

        glassView.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.height.equalTo(height)
        }
        dotsStack.snp.makeConstraints {
            $0.center.equalToSuperview()
            $0.leading.equalToSuperview().offset(14)
            $0.trailing.equalToSuperview().offset(-14)
        }
        dots.forEach { dot in
            dot.snp.makeConstraints { $0.size.equalTo(dotSize) }
        }
    }
}
