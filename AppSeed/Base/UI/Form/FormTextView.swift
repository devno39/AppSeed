//
//  FormTextView.swift
//  AppSeed
//
//  Created by Codex on 28.02.2026.
//

import UIKit
import SnapKit

final class FormTextView: UIView {

    // MARK: - UI
    private lazy var textView: UITextView = {
        let view = UITextView()
        if let descriptor = UIFont.systemFont(ofSize: 16, weight: .regular).fontDescriptor.withDesign(.rounded) {
            view.font = UIFont(descriptor: descriptor, size: 16)
        } else {
            view.font = .systemFont(ofSize: 16, weight: .regular)
        }
        view.textColor = ColorText.textPrimary.color
        view.tintColor = Palette.palette1.color
        view.backgroundColor = .clear
        view.textContainer.lineFragmentPadding = 0
        view.delegate = self
        view.isScrollEnabled = false
        view.inputAccessoryView = KeyboardDoneAccessory { [weak view] in
            view?.resignFirstResponder()
        }
        return view
    }()

    private lazy var backgroundView: UIView = isInCard
        ? FormGlassView(cornerRadius: FormHeroCard.innerCornerRadius)
        : FormSurfaceView(tone: .control)

    private lazy var placeholderLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 16, fontWeight: .regular, textColor: ColorText.textSecondary.color.withAlphaComponent(0.6))
        label.isUserInteractionEnabled = false
        return label
    }()

    // MARK: - Constants
    private let textInset: CGFloat = 12

    // MARK: - Properties
    private let isInCard: Bool

    // MARK: - Closure
    var onTextChange: AnyClosure<String>?

    // MARK: - Init
    init(placeholder: String = "", isInCard: Bool = false, showsToolbar: Bool = false) {
        self.isInCard = isInCard
        super.init(frame: .zero)
        placeholderLabel.text = placeholder
        if !showsToolbar {
            textView.inputAccessoryView = nil
        }
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public
    func setText(_ text: String?) {
        textView.text = text
        placeholderLabel.isHidden = !(text?.isEmpty ?? true)
    }
}

// MARK: - UITextViewDelegate
extension FormTextView: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        placeholderLabel.isHidden = !textView.text.isEmpty
        onTextChange?(textView.text)
        invalidateIntrinsicContentSize()
    }
}

// MARK: - PaletteUpdatable
extension FormTextView: PaletteUpdatable {
    @objc dynamic func updatePaletteColors() {
        textView.tintColor = Palette.palette1.color
    }
}

// MARK: - Draw
extension FormTextView {
    private func draw() {
        textView.textContainerInset = UIEdgeInsets(top: textInset, left: textInset, bottom: textInset, right: textInset)
        addSubview(backgroundView)
        addSubview(textView)
        backgroundView.snp.makeConstraints { $0.edges.equalToSuperview() }
        textView.addSubview(placeholderLabel)

        textView.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.height.greaterThanOrEqualTo(80)
        }
        placeholderLabel.snp.makeConstraints {
            $0.top.leading.equalToSuperview().offset(textInset)
            $0.width.equalToSuperview().offset(-textInset * 2)
        }
    }
}
