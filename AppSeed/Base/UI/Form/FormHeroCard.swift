//
//  FormHeroCard.swift
//  AppSeed
//
//  Created by Claude on 6.10.2026.
//

import UIKit
import SnapKit

final class FormHeroCard: UIView {

    // MARK: - UI
    private lazy var surfaceView = FormSurfaceView(tone: .control)

    private lazy var titleGlass = FormGlassView(cornerRadius: titleHeight / 2)

    private lazy var titleField: BaseTextField = {
        let field = BaseTextField()
        if let descriptor = UIFont.systemFont(ofSize: 17, weight: .bold).fontDescriptor.withDesign(.rounded) {
            field.font = UIFont(descriptor: descriptor, size: 17)
        }
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: titleInset, height: 0))
        field.leftViewMode = .always
        field.rightView = UIView(frame: CGRect(x: 0, y: 0, width: titleInset, height: 0))
        field.rightViewMode = .always
        field.returnKeyType = .done
        field.delegate = self
        field.addTarget(self, action: #selector(titleChanged), for: .editingChanged)
        return field
    }()

    private lazy var stackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = FormHeroCard.padding
        return stack
    }()

    // MARK: - Constants
    static let padding: CGFloat = 8
    static let innerCornerRadius = FormSurfaceView.cornerRadius - padding
    private let titleInset: CGFloat = 16
    private let titleHeight: CGFloat = 44

    // MARK: - Closure
    var onTitleChange: AnyClosure<String>?
    var onReturn: EmptyClosure?

    // MARK: - Init
    init(header: UIView? = nil, placeholder: String? = nil) {
        super.init(frame: .zero)
        header.map(stackView.addArrangedSubview)
        if let placeholder {
            titleField.attributedPlaceholder = NSAttributedString(
                string: placeholder,
                attributes: [.foregroundColor: ColorText.textSecondary.color.withAlphaComponent(0.6)]
            )
            titleGlass.isUserInteractionEnabled = true
            titleGlass.addSubview(titleField)
            stackView.addArrangedSubview(titleGlass)
            titleGlass.snp.makeConstraints { $0.height.equalTo(titleHeight) }
            titleField.snp.makeConstraints { $0.edges.equalToSuperview() }
        }
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public
    @discardableResult
    override func becomeFirstResponder() -> Bool {
        titleField.becomeFirstResponder()
    }

    func setTitle(_ title: String?) {
        titleField.text = title
    }

    func addAccessory(_ view: UIView) {
        stackView.addArrangedSubview(view)
    }

    // MARK: - Actions
    @objc private func titleChanged() {
        onTitleChange?(titleField.text ?? "")
    }
}

// MARK: - UITextFieldDelegate
extension FormHeroCard: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        onReturn?()
        return true
    }
}

// MARK: - Draw
extension FormHeroCard {
    private func draw() {
        addSubview(surfaceView)
        surfaceView.addSubview(stackView)

        surfaceView.snp.makeConstraints { $0.edges.equalToSuperview() }
        stackView.snp.makeConstraints { $0.edges.equalToSuperview().inset(FormHeroCard.padding) }
    }
}

// MARK: - FormSegmentView
final class FormSegmentView: UIView {

    struct Option {
        let title: String
        let accessory: UIView?
    }

    // MARK: - UI
    private lazy var capsuleView = FormGlassView(cornerRadius: height / 2)

    private lazy var indicatorView: UIView = {
        let view = UIView()
        view.layer.borderWidth = 2
        view.layer.borderColor = ColorText.textPrimary.color.cgColor
        view.layer.cornerRadius = (height - inset * 2) / 2
        view.layer.cornerCurve = .continuous
        view.isUserInteractionEnabled = false
        return view
    }()

    private lazy var stackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = inset
        return stack
    }()

    // MARK: - Constants
    private let height: CGFloat = 42
    private let inset: CGFloat = 3

    // MARK: - Properties
    private var segments: [FormSegment] = []
    private(set) var selectedIndex = 0

    // MARK: - Closure
    var onSelectionChange: AnyClosure<Int>?

    // MARK: - Init
    init(options: [Option]) {
        super.init(frame: .zero)
        draw()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: FormSegmentView, _) in
            view.indicatorView.layer.borderColor = ColorText.textPrimary.color.cgColor
        }
        options.enumerated().forEach { index, option in
            let segment = FormSegment(option: option)
            segment.tag = index
            segment.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(segmentTapped(_:))))
            stackView.addArrangedSubview(segment)
            segments.append(segment)
        }
        setSelectedIndex(0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layout
    override func layoutSubviews() {
        super.layoutSubviews()
        placeIndicator()
    }

    // MARK: - Public
    func setSelectedIndex(_ index: Int, animated: Bool = false) {
        guard segments.indices.contains(index) else { return }
        selectedIndex = index
        segments.enumerated().forEach { $1.setChosen($0 == index) }
        guard animated else {
            setNeedsLayout()
            return
        }
        UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.4) {
            self.placeIndicator()
        }
    }

    // MARK: - Actions
    @objc private func segmentTapped(_ sender: UITapGestureRecognizer) {
        guard let index = sender.view?.tag, index != selectedIndex else { return }
        setSelectedIndex(index, animated: true)
        onSelectionChange?(index)
    }

    // MARK: - Private
    private func placeIndicator() {
        guard segments.indices.contains(selectedIndex) else { return }
        stackView.layoutIfNeeded()
        let segment = segments[selectedIndex]
        indicatorView.frame = segment.convert(segment.bounds, to: self)
    }
}

// MARK: - FormSegmentView Draw
extension FormSegmentView {
    private func draw() {
        addSubview(capsuleView)
        addSubview(indicatorView)
        addSubview(stackView)

        capsuleView.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.height.equalTo(height)
        }
        stackView.snp.makeConstraints { $0.edges.equalToSuperview().inset(inset) }
    }
}

// MARK: - FormSegment
private final class FormSegment: UIView {

    // MARK: - UI
    private lazy var titleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 13, fontWeight: .heavy, textColor: ColorText.textPrimary.color)
        label.numberOfLines = 1
        return label
    }()

    private lazy var contentStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 6
        stack.isUserInteractionEnabled = false
        return stack
    }()

    // MARK: - Init
    init(option: FormSegmentView.Option) {
        super.init(frame: .zero)
        titleLabel.text = option.title
        option.accessory.map(contentStack.addArrangedSubview)
        contentStack.addArrangedSubview(titleLabel)
        addSubview(contentStack)
        contentStack.snp.makeConstraints {
            $0.center.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview().inset(6)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Configure
    func setChosen(_ chosen: Bool) {
        titleLabel.textColor = chosen ? ColorText.textPrimary.color : ColorText.textSecondary.color
    }
}
