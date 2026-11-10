//
//  GlassProgressSquare.swift
//  AppSeed
//
//  Created by Claude on 3.10.2026.
//

import UIKit
import SnapKit

// The edge is drawn over the glass: Liquid Glass hides anything beneath it.
final class GlassProgressSquare: UIView {

    // MARK: - UI
    private lazy var glassView = GlassView(cornerRadius: cornerRadius)

    private lazy var emojiLabel: UILabel = {
        let label = UILabel()
        label.textAlignment = .center
        return label
    }()

    private lazy var trackLayer: CAShapeLayer = {
        let layer = CAShapeLayer()
        layer.fillColor = UIColor.clear.cgColor
        layer.strokeColor = ColorText.onAccent.color.withAlphaComponent(0.22).cgColor
        layer.lineWidth = lineWidth
        return layer
    }()

    private lazy var progressLayer: CAShapeLayer = {
        let layer = CAShapeLayer()
        layer.fillColor = UIColor.clear.cgColor
        layer.strokeColor = ColorText.onAccent.color.cgColor
        layer.lineWidth = lineWidth
        layer.lineCap = .round
        layer.strokeEnd = 0
        return layer
    }()

    private lazy var checkBadge: UIImageView = {
        let config = UIImage.SymbolConfiguration(pointSize: 11, weight: .black)
        let view = UIImageView(image: UIImage(systemName: Symbols.checkmark.symbolName, withConfiguration: config))
        view.tintColor = Palette.palette1.color
        view.backgroundColor = ColorText.onAccent.color
        view.contentMode = .center
        view.layer.cornerRadius = 9
        view.isHidden = true
        return view
    }()

    // MARK: - Constants
    private let cornerRadius: CGFloat
    private let lineWidth: CGFloat = 3
    private let progressDuration: CFTimeInterval = 0.45
    private let progressAnimationKey = "progress"

    // MARK: - Init
    init(cornerRadius: CGFloat = 12) {
        self.cornerRadius = cornerRadius
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layout
    override func layoutSubviews() {
        super.layoutSubviews()
        let rect = bounds
        let radius = cornerRadius
        let path = UIBezierPath()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addArc(withCenter: CGPoint(x: rect.maxX - radius, y: rect.minY + radius), radius: radius,
                    startAngle: -.pi / 2, endAngle: 0, clockwise: true)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addArc(withCenter: CGPoint(x: rect.maxX - radius, y: rect.maxY - radius), radius: radius,
                    startAngle: 0, endAngle: .pi / 2, clockwise: true)
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addArc(withCenter: CGPoint(x: rect.minX + radius, y: rect.maxY - radius), radius: radius,
                    startAngle: .pi / 2, endAngle: .pi, clockwise: true)
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(withCenter: CGPoint(x: rect.minX + radius, y: rect.minY + radius), radius: radius,
                    startAngle: .pi, endAngle: .pi * 1.5, clockwise: true)
        path.close()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        [trackLayer, progressLayer].forEach {
            $0.frame = bounds
            $0.path = path.cgPath
        }
        CATransaction.commit()
    }

    // MARK: - Configure
    func configure(emoji: String, fontSize: CGFloat, progress: Double?, isDone: Bool, animated: Bool = false) {
        emojiLabel.text = emoji
        emojiLabel.font = .systemFont(ofSize: fontSize)
        let value = isDone ? 1 : progress
        setRingHidden(value == nil)
        setStrokeEnd(CGFloat(value ?? 0), animated: animated && value != nil)
        checkBadge.isHidden = !isDone
    }

    func reset() {
        setRingHidden(true)
        checkBadge.isHidden = true
        setStrokeEnd(0, animated: false)
    }

    // A standalone layer fades `isHidden` by itself; a table reload reconfigures every row, so every ring would blink.
    private func setRingHidden(_ hidden: Bool) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trackLayer.isHidden = hidden
        progressLayer.isHidden = hidden
        CATransaction.commit()
    }

    private func setStrokeEnd(_ strokeEnd: CGFloat, animated: Bool) {
        let from = progressLayer.presentation()?.strokeEnd ?? progressLayer.strokeEnd
        progressLayer.removeAnimation(forKey: progressAnimationKey)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        progressLayer.strokeEnd = strokeEnd
        CATransaction.commit()
        guard animated, from != strokeEnd else { return }
        let animation = CABasicAnimation(keyPath: "strokeEnd")
        animation.fromValue = from
        animation.toValue = strokeEnd
        animation.duration = progressDuration
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        progressLayer.add(animation, forKey: progressAnimationKey)
    }
}

// MARK: - Draw
extension GlassProgressSquare {
    private func draw() {
        addSubview(glassView)
        glassView.contentView.addSubview(emojiLabel)
        layer.addSublayer(trackLayer)
        layer.addSublayer(progressLayer)
        addSubview(checkBadge)

        glassView.snp.makeConstraints { $0.edges.equalToSuperview() }
        emojiLabel.snp.makeConstraints { $0.center.equalToSuperview() }
        checkBadge.snp.makeConstraints {
            $0.size.equalTo(18)
            $0.trailing.bottom.equalToSuperview().offset(5)
        }
    }
}

// MARK: - PaletteUpdatable
extension GlassProgressSquare: PaletteUpdatable {
    func updatePaletteColors() {
        checkBadge.tintColor = Palette.palette1.color
    }
}
