//
//  AddItemSheetViewController.swift
//  AppSeed
//
//  Created by Claude on 29.07.2026.
//

import UIKit

final class AddItemSheetViewController: FormBottomSheetViewController<AddItemSheetViewModel, AddItemSheetRouter> {

    // MARK: - UI
    private lazy var emojiField = FormEmojiField()

    private lazy var noteField = FormTextView(placeholder: ItemsLocalizable.add_note_placeholder, isInCard: true)

    private lazy var heroCard: FormHeroCard = {
        let card = FormHeroCard(header: emojiField, placeholder: ItemsLocalizable.add_name_placeholder)
        card.addAccessory(noteField)
        return card
    }()

    // MARK: - Prepare
    override func prepare() {
        super.prepare()
        addFormItem(heroCard)
        updateSaveButton(enabled: false)
    }

    // MARK: - Bind
    override func bindViewModel() {
        super.bindViewModel()

        viewModel?.onSave = { [weak self] in
            guard let self, let viewModel = self.viewModel else { return }
            let model = viewModel.buildModel()
            self.dismiss(animated: true) {
                viewModel.onSubmit?(model)
            }
        }

        viewModel?.validationDidChange = { [weak self] in
            guard let self else { return }
            self.updateSaveButton(enabled: self.viewModel?.isSaveEnabled ?? false)
        }

        heroCard.onTitleChange = { [weak self] text in
            self?.viewModel?.title = text
        }

        emojiField.onEmojiChange = { [weak self] emoji in
            self?.viewModel?.emoji = emoji
        }

        noteField.onTextChange = { [weak self] text in
            self?.viewModel?.note = text
        }
    }
}
