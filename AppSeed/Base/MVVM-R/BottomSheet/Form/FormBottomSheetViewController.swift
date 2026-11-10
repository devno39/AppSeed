//
//  FormBottomSheetViewController.swift
//  AppSeed
//
//  Created by Codex on 28.02.2026.
//

import UIKit
import SnapKit

class FormBottomSheetViewController<V: FormBottomSheetViewModelProtocol, R: BaseRouterProtocol>: BaseViewController<V, R>, UIAdaptivePresentationControllerDelegate {

    // MARK: - UI
    private lazy var titleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 18, fontWeight: .bold, textColor: ColorText.textPrimary.color)
        label.textAlignment = .center
        return label
    }()

    private lazy var subtitleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 14, fontWeight: .regular, textColor: ColorText.textSecondary.color)
        label.textAlignment = .center
        return label
    }()

    private lazy var headerStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        stack.axis = .vertical
        stack.spacing = 4
        return stack
    }()

    private lazy var scrollView: UIScrollView = {
        let view = UIScrollView()
        view.showsVerticalScrollIndicator = false
        view.keyboardDismissMode = .interactive
        return view
    }()

    lazy var contentStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.clipsToBounds = false
        return stack
    }()

    lazy var saveButton: BaseButton = {
        let button = BaseButton(style: .accent)
        button.isEnabled = false
        button.addTarget(self, action: #selector(saveButtonTapped), for: .touchUpInside)
        return button
    }()

    // MARK: - Constants
    private let headerTop: CGFloat = 28
    private let contentSpacing: CGFloat = 20
    private let buttonHeight: CGFloat = 50
    private let inset: CGFloat = 16

    // MARK: - Properties
    override var adjustsScrollForKeyboard: Bool { false }
    var placesSaveButtonInContent: Bool { false }
    private var fittedHeight: CGFloat = 0

    // MARK: - Init
    required init(viewModel: V, router: R) {
        super.init(viewModel: viewModel, router: router)
        prepareFittedSheet(delegate: self) { [weak self] in self?.contentHeight }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Life Cycle
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let height = contentHeight
        guard abs(height - fittedHeight) > 1 else { return }
        fittedHeight = height
        refitSheet()
    }

    // MARK: - Prepare
    override func prepare() {
        super.prepare()
        draw()
    }

    // MARK: - Dismiss
    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        guard presentedViewController == nil else {
            super.dismiss(animated: flag, completion: completion)
            return
        }
        view.endEditing(true)
        let onDismiss = viewModel?.onDismiss
        super.dismiss(animated: flag) {
            completion?()
            onDismiss?()
        }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        viewModel?.onDismiss?()
    }

    // MARK: - Public
    func addFormItem(_ view: UIView) {
        contentStack.addArrangedSubview(view)
    }

    func updateSaveButton(enabled: Bool) {
        saveButton.isEnabled = enabled
    }

    // MARK: - Actions
    @objc private func saveButtonTapped() {
        view.endEditing(true)
        viewModel?.onSave?()
    }

    // MARK: - Private
    private var contentHeight: CGFloat {
        let width = min(view.bounds.width - view.safeAreaInsets.left - view.safeAreaInsets.right, .maxContentWidth)
        let header = headerStack.systemLayoutSizeFitting(
            CGSize(width: width - 48, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        let content = contentStack.systemLayoutSizeFitting(
            CGSize(width: width - inset * 2, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        let button = placesSaveButtonInContent ? 0 : buttonHeight + inset
        return headerTop + header + contentSpacing + content + button + inset
    }
}

// MARK: - Draw
extension FormBottomSheetViewController {
    private func draw() {
        view.addSubview(headerStack)
        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)

        let column = view.addContentColumn()
        headerStack.snp.makeConstraints {
            $0.top.equalToSuperview().offset(headerTop)
            $0.leading.trailing.equalTo(column).inset(24)
        }
        scrollView.snp.makeConstraints {
            $0.top.equalTo(headerStack.snp.bottom)
            $0.leading.trailing.equalTo(column)
        }
        if placesSaveButtonInContent {
            view.keyboardLayoutGuide.usesBottomSafeArea = false
            scrollView.snp.makeConstraints { $0.bottom.equalTo(view.keyboardLayoutGuide.snp.top) }
        } else {
            view.addSubview(saveButton)
            saveButton.snp.makeConstraints {
                $0.leading.trailing.equalTo(column).inset(inset)
                $0.bottom.equalTo(view.keyboardLayoutGuide.snp.top).offset(-inset)
                $0.height.equalTo(buttonHeight)
            }
            scrollView.snp.makeConstraints { $0.bottom.equalTo(saveButton.snp.top) }
        }
        contentStack.snp.makeConstraints {
            $0.edges.equalTo(scrollView.contentLayoutGuide).inset(UIEdgeInsets(top: contentSpacing, left: inset, bottom: inset, right: inset))
            $0.width.equalTo(scrollView.frameLayoutGuide).offset(-inset * 2)
        }

        titleLabel.text = viewModel?.sheetTitle
        subtitleLabel.text = viewModel?.sheetSubtitle
        titleLabel.isHidden = viewModel?.sheetTitle == nil
        subtitleLabel.isHidden = viewModel?.sheetSubtitle == nil
        saveButton.setTitle(viewModel?.saveTitle, for: .normal)
    }
}
