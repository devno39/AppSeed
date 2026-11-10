//
//  BottomSheetViewController.swift
//  AppSeed
//
//  Created by Codex on 22.02.2026.
//

import UIKit
import SnapKit

class BottomSheetViewController<V: BottomSheetViewModelProtocol, R: BottomSheetRouter>: BaseViewController<V, R>, UIAdaptivePresentationControllerDelegate {

    // MARK: - UI
    private lazy var scrollView: UIScrollView = {
        let view = UIScrollView()
        view.alwaysBounceVertical = false
        view.showsVerticalScrollIndicator = false
        return view
    }()

    private lazy var contentStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .fill
        return stack
    }()

    private lazy var titleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 18, fontWeight: .bold, textColor: ColorText.textPrimary.color)
        label.textAlignment = .center
        return label
    }()

    private lazy var titleContainer: UIView = {
        let container = UIView()
        container.addSubview(titleLabel)
        titleLabel.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(24)
        }
        return container
    }()

    private lazy var subtitleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 14, fontWeight: .regular, textColor: ColorText.textSecondary.color)
        label.textAlignment = .center
        return label
    }()

    private lazy var subtitleContainer: UIView = {
        let container = UIView()
        container.addSubview(subtitleLabel)
        subtitleLabel.snp.makeConstraints {
            $0.top.equalToSuperview().offset(4)
            $0.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(24)
        }
        return container
    }()

    private lazy var actionButton: BaseButton = {
        let button = BaseButton()
        button.addTarget(self, action: #selector(actionButtonTapped), for: .touchUpInside)
        return button
    }()

    private lazy var buttonContainer: UIView = {
        let container = UIView()
        container.addSubview(actionButton)
        actionButton.snp.makeConstraints {
            $0.top.equalToSuperview().offset(8)
            $0.leading.trailing.equalToSuperview().inset(16)
            $0.bottom.equalToSuperview()
            $0.height.equalTo(50)
        }
        return container
    }()

    // MARK: - Constants
    private let bottomInset: CGFloat = 16

    // MARK: - Properties
    private var actionViews: [BottomSheetActionView] = []
    private var fittedHeight: CGFloat = 0

    // MARK: - Init
    required init(viewModel: V, router: R) {
        super.init(viewModel: viewModel, router: router)
        prepareFittedSheet(delegate: self) { [weak self] in self?.contentHeight }
        isModalInPresentation = !viewModel.dismissesOnSwipe
        sheetPresentationController?.prefersGrabberVisible = viewModel.dismissesOnSwipe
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
    // A sheet can close itself, close on a tap, or be swiped away; every way out reports once.
    override func dismiss(animated flag: Bool, completion: (() -> Void)? = nil) {
        guard presentedViewController == nil else {
            super.dismiss(animated: flag, completion: completion)
            return
        }
        let onDismiss = viewModel?.onDismiss
        super.dismiss(animated: flag) {
            completion?()
            onDismiss?()
        }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        viewModel?.onDismiss?()
    }

    // MARK: - Actions
    // A second tap during the dismiss animation would run the handler and onDismiss again.
    @objc private func actionButtonTapped() {
        guard !isBeingDismissed else { return }
        dismiss(animated: true, completion: viewModel?.button?.handler)
    }

    func reloadActions(_ actions: [BottomSheetAction]) {
        viewModel?.actions = actions
        for (index, action) in actions.enumerated() where index < actionViews.count {
            actionViews[index].configure(with: action)
        }
    }

    private func actionViewTapped(_ action: BottomSheetAction) {
        guard action.isEnabled, !isBeingDismissed else { return }
        if viewModel?.dismissesOnActionTap == true {
            dismiss(animated: true, completion: action.handler)
        } else {
            action.handler?()
        }
    }

    // MARK: - Private
    private var contentHeight: CGFloat {
        let width = min(view.bounds.width - view.safeAreaInsets.left - view.safeAreaInsets.right, .maxContentWidth)
        let size = contentStack.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        return size.height + bottomInset
    }
}

// MARK: - Draw
extension BottomSheetViewController {
    private func draw() {
        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)

        let column = view.addContentColumn()
        scrollView.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.trailing.equalTo(column)
        }
        contentStack.snp.makeConstraints {
            $0.edges.equalTo(scrollView.contentLayoutGuide)
            $0.width.equalTo(scrollView.frameLayoutGuide)
        }

        contentStack.isLayoutMarginsRelativeArrangement = true
        contentStack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 28, leading: 0, bottom: 0, trailing: 0)

        if let title = viewModel?.sheetTitle {
            titleLabel.text = title
            contentStack.addArrangedSubview(titleContainer)
        }

        if let subtitle = viewModel?.sheetSubtitle {
            subtitleLabel.text = subtitle
            contentStack.addArrangedSubview(subtitleContainer)
            contentStack.setCustomSpacing(16, after: subtitleContainer)
        } else if viewModel?.sheetTitle != nil {
            contentStack.setCustomSpacing(16, after: titleContainer)
        }

        if let customView = viewModel?.customView {
            let wrapper = UIView()
            wrapper.addSubview(customView)
            customView.snp.makeConstraints {
                $0.top.equalToSuperview().offset(8)
                $0.leading.trailing.equalToSuperview().inset(16)
                $0.bottom.equalToSuperview().offset(-5)
            }
            contentStack.addArrangedSubview(wrapper)
        }

        for action in viewModel?.actions ?? [] {
            let actionView = BottomSheetActionView()
            actionView.configure(with: action)
            actionView.onTap = { [weak self] in
                self?.actionViewTapped(action)
            }
            contentStack.addArrangedSubview(actionView)
            actionViews.append(actionView)
        }

        if let buttonModel = viewModel?.button {
            actionButton.setTitle(buttonModel.title, for: .normal)
            actionButton.style = buttonModel.style
            actionButton.applyStyle()
            contentStack.addArrangedSubview(buttonContainer)
        }
    }
}

// MARK: - BottomSheetActionView
final class BottomSheetActionView: UIView {

    // MARK: - UI
    private lazy var surfaceView = FormSurfaceView(cornerRadius: cornerRadius)

    private lazy var iconContainer = AccentSurfaceView(cornerRadius: cornerRadius - padding)

    private lazy var iconImageView: UIImageView = {
        let view = UIImageView()
        view.contentMode = .center
        view.tintColor = ColorText.onAccent.color
        return view
    }()

    private lazy var iconEmojiLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 20)
        label.textAlignment = .center
        return label
    }()

    private lazy var titleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 15, fontWeight: .heavy, textColor: ColorText.textPrimary.color)
        label.numberOfLines = 1
        return label
    }()

    private lazy var subtitleLabel: BaseLabel = {
        let label = BaseLabel(fontSize: 12.5, fontWeight: .semibold, textColor: ColorText.textSecondary.color)
        label.numberOfLines = 1
        return label
    }()

    private lazy var labelStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        stack.axis = .vertical
        stack.spacing = 2
        return stack
    }()

    private lazy var checkmarkView: UIImageView = {
        let config = UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)
        let view = UIImageView(image: UIImage(systemName: Symbols.checkmark.symbolName, withConfiguration: config))
        view.tintColor = ColorText.textPrimary.color
        view.contentMode = .center
        view.setContentHuggingPriority(.required, for: .horizontal)
        return view
    }()

    private lazy var proBadge = ProBadgeView(filled: false)

    private lazy var rowStack: UIStackView = {
        let stack = UIStackView(arrangedSubviews: [iconContainer, labelStack, checkmarkView])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 12
        return stack
    }()

    // MARK: - Constants
    private let cornerRadius: CGFloat = 20
    private let padding: CGFloat = 10
    private let iconSize: CGFloat = 40
    private let textInset: CGFloat = 16

    // MARK: - Properties
    private var rowLeading: Constraint?

    // MARK: - Closure
    var onTap: EmptyClosure?

    // MARK: - Init
    override init(frame: CGRect) {
        super.init(frame: frame)
        draw()
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Configure
    func configure(with action: BottomSheetAction) {
        titleLabel.text = action.title
        subtitleLabel.text = action.subtitle
        subtitleLabel.isHidden = action.subtitle == nil

        let config = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        iconImageView.image = action.icon.flatMap { UIImage(systemName: $0, withConfiguration: config) }
        iconEmojiLabel.text = action.emoji
        iconImageView.isHidden = action.emoji != nil
        iconContainer.isHidden = action.icon == nil && action.emoji == nil
        rowLeading?.update(inset: iconContainer.isHidden ? textInset : padding)

        let isInfo = action.style == .info
        surfaceView.isHidden = isInfo
        titleLabel.numberOfLines = isInfo ? 0 : 1

        checkmarkView.isHidden = !(action.style == .selectable && action.isSelected)
        proBadge.isHidden = !action.isPro

        alpha = action.isEnabled ? 1 : 0.4
        isUserInteractionEnabled = action.isEnabled && !isInfo
    }

    // MARK: - Gesture
    @objc private func handleTap() {
        UIView.animate(withDuration: 0.1, animations: {
            self.transform = CGAffineTransform(scaleX: 0.97, y: 0.97)
        }) { _ in
            UIView.animate(withDuration: 0.1) {
                self.transform = .identity
            }
        }
        onTap?()
    }
}

// MARK: - BottomSheetActionView Draw
extension BottomSheetActionView {
    private func draw() {
        addSubview(surfaceView)
        addSubview(rowStack)
        addSubview(proBadge)
        iconContainer.addSubview(iconImageView)
        iconContainer.addSubview(iconEmojiLabel)

        surfaceView.snp.makeConstraints {
            $0.top.bottom.equalToSuperview().inset(5)
            $0.leading.trailing.equalToSuperview().inset(16)
        }
        rowStack.snp.makeConstraints {
            $0.top.bottom.equalTo(surfaceView).inset(padding)
            $0.trailing.equalTo(surfaceView).inset(textInset)
            rowLeading = $0.leading.equalTo(surfaceView).inset(padding).constraint
            $0.height.greaterThanOrEqualTo(iconSize)
        }
        iconContainer.snp.makeConstraints {
            $0.size.equalTo(iconSize)
        }
        proBadge.snp.makeConstraints {
            $0.top.trailing.equalTo(surfaceView).inset(padding)
        }
        iconImageView.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
        iconEmojiLabel.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
    }
}
