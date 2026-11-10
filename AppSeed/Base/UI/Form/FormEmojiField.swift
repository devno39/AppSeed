//
//  FormEmojiField.swift
//  AppSeed
//
//  Created by Codex on 28.02.2026.
//

import UIKit
import SnapKit

final class FormEmojiField: UIView {

    // MARK: - UI
    private lazy var titleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 13, fontWeight: .semibold, textColor: ColorText.textSecondary.color)
        return label
    }()

    private lazy var stackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = tileSpacing
        stack.distribution = .fillEqually
        return stack
    }()

    private lazy var addButton: EmojiTileButton = {
        let button = EmojiTileButton()
        button.addTarget(self, action: #selector(addButtonTapped), for: .touchUpInside)
        return button
    }()

    private lazy var hiddenTextField: EmojiTextField = {
        let field = EmojiTextField()
        field.delegate = self
        field.backgroundColor = .clear
        field.tintColor = .clear
        field.textColor = .clear
        return field
    }()

    // MARK: - Constants
    private let tileSpacing: CGFloat = 6
    private let tileHeight: CGFloat = 42

    // MARK: - Properties
    private let emojis: [String]
    private var selectedIndex: Int? = 0
    private var customEmoji: String?
    private var emojiButtons: [EmojiTileButton] = []

    // MARK: - Defaults
    static let dateEmojis = ["🗓️", "❤️", "🎂", "💍", "🎉", "✈️"]
    static let taskListEmojis = ["📋", "🛒", "🍳", "🏠", "🎯", "✈️"]
    static let placeEmojis = ["📍", "🏠", "💼", "☕", "🍽️", "🌳"]
    static let missionEmojis = ["📌", "🧹", "🛒", "💰", "🏠", "📞"]

    // MARK: - Closure
    var onEmojiChange: AnyClosure<String?>?

    // MARK: - Init
    init(title: String? = nil, emojis: [String] = FormEmojiField.dateEmojis) {
        self.emojis = emojis
        super.init(frame: .zero)
        titleLabel.text = title
        titleLabel.isHidden = title == nil
        draw()
        buildEmojiButtons()
        updateSelection()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public
    func setEmoji(_ emoji: String) {
        if let index = emojis.firstIndex(of: emoji) {
            customEmoji = nil
            selectedIndex = index
        } else {
            selectedIndex = nil
            customEmoji = emoji
        }
        updateSelection()
    }

    var selectedEmoji: String? {
        if let customEmoji {
            return customEmoji
        }
        guard let selectedIndex else { return nil }
        return emojis[selectedIndex]
    }

    // MARK: - Actions
    @objc private func emojiTapped(_ sender: UIButton) {
        let index = sender.tag
        customEmoji = nil

        if selectedIndex == index {
            selectedIndex = nil
            updateSelection()
            onEmojiChange?(nil)
        } else {
            selectedIndex = index
            updateSelection()
            onEmojiChange?(emojis[index])
        }
    }

    @objc private func addButtonTapped() {
        hiddenTextField.text = ""
        hiddenTextField.becomeFirstResponder()
    }

    // MARK: - Private
    private func buildEmojiButtons() {
        for (index, emoji) in emojis.enumerated() {
            let button = EmojiTileButton()
            button.setTitle(emoji, for: .normal)
            button.tag = index
            button.addTarget(self, action: #selector(emojiTapped(_:)), for: .touchUpInside)
            stackView.addArrangedSubview(button)
            emojiButtons.append(button)
        }
        stackView.addArrangedSubview(addButton)
    }

    private func updateSelection() {
        for (index, button) in emojiButtons.enumerated() {
            button.setChosen(customEmoji == nil && index == selectedIndex)
        }
        addButton.setChosen(customEmoji != nil)
        if let customEmoji {
            addButton.setImage(nil, for: .normal)
            addButton.setTitle(customEmoji, for: .normal)
        } else {
            addButton.setTitle(nil, for: .normal)
            let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
            addButton.setImage(UIImage(systemName: Symbols.plus.symbolName, withConfiguration: config), for: .normal)
        }
    }

    private func handleEmojiInput(_ emoji: String) {
        selectedIndex = nil
        customEmoji = emoji
        updateSelection()
        onEmojiChange?(emoji)
        hiddenTextField.resignFirstResponder()
    }
}

// MARK: - UITextFieldDelegate
extension FormEmojiField: UITextFieldDelegate {
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        guard !string.isEmpty else { return false }

        if string.unicodeScalars.contains(where: { $0.properties.isEmoji && $0.properties.isEmojiPresentation }) {
            handleEmojiInput(string)
            return false
        }
        return false
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

// MARK: - EmojiTileButton
private final class EmojiTileButton: UIButton {

    // MARK: - UI
    private lazy var glassView = FormGlassView(cornerRadius: cornerRadius)

    // MARK: - Constants
    private let cornerRadius = FormHeroCard.innerCornerRadius

    // MARK: - Properties
    private var isChosen = false

    // MARK: - Init
    init() {
        super.init(frame: .zero)
        titleLabel?.font = .systemFont(ofSize: 21)
        tintColor = ColorText.textSecondary.color
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        insertSubview(glassView, at: 0)
        glassView.snp.makeConstraints { $0.edges.equalToSuperview() }
        setChosen(false)
        // Border colours are CGColors, resolved once; they follow the appearance only when set again.
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (button: EmojiTileButton, _) in
            button.setChosen(button.isChosen)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layout
    // UIButton makes its image view only when the + symbol is first set, and slips it in at the back.
    override func layoutSubviews() {
        super.layoutSubviews()
        sendSubviewToBack(glassView)
    }

    // MARK: - Configure
    func setChosen(_ chosen: Bool) {
        isChosen = chosen
        layer.borderWidth = chosen ? 2 : 0
        layer.borderColor = ColorText.textPrimary.color.cgColor
    }
}

// MARK: - Draw
extension FormEmojiField {
    private func draw() {
        addSubview(titleLabel)
        addSubview(stackView)
        addSubview(hiddenTextField)
        hiddenTextField.snp.makeConstraints { $0.size.equalTo(0); $0.leading.top.equalToSuperview() }

        titleLabel.snp.makeConstraints {
            $0.top.leading.trailing.equalToSuperview()
        }
        stackView.snp.makeConstraints {
            if titleLabel.isHidden {
                $0.top.equalToSuperview()
            } else {
                $0.top.equalTo(titleLabel.snp.bottom).offset(8)
            }
            $0.leading.trailing.bottom.equalToSuperview()
            $0.height.equalTo(tileHeight)
        }
    }
}
