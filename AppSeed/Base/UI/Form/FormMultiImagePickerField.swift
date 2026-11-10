//
//  FormMultiImagePickerField.swift
//  AppSeed
//
//  Created by Claude on 27.03.2026.
//

import UIKit
import SnapKit

final class FormMultiImagePickerField: UIView {

    // MARK: - UI
    private lazy var scrollView: UIScrollView = {
        let sv = UIScrollView()
        sv.showsHorizontalScrollIndicator = false
        return sv
    }()

    private lazy var stackView: UIStackView = {
        let sv = UIStackView()
        sv.axis = .horizontal
        sv.spacing = 8
        sv.alignment = .center
        return sv
    }()

    private lazy var addButton: UIView = {
        let container = UIView()
        let glass = FormGlassView(cornerRadius: FormHeroCard.innerCornerRadius)
        container.addSubview(glass)
        glass.snp.makeConstraints { $0.edges.equalToSuperview() }

        let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)
        let icon = UIImageView(image: UIImage(systemName: Symbols.plus.symbolName, withConfiguration: config))
        icon.tintColor = ColorText.textSecondary.color
        icon.contentMode = .center
        container.addSubview(icon)
        icon.snp.makeConstraints { $0.center.equalToSuperview() }

        let tap = UITapGestureRecognizer(target: self, action: #selector(addTapped))
        container.addGestureRecognizer(tap)
        return container
    }()

    // MARK: - Constants
    private let thumbnailSize: CGFloat = 96
    private let deleteButtonSize: CGFloat = 24
    private let maxImages: Int

    // MARK: - Item
    // A photo already saved stays a URL: re-uploading it would risk losing it on a bad connection.
    enum Item: Equatable {
        case existing(String)
        case new(UIImage)
    }

    // MARK: - Properties
    private(set) var items: [Item] = []

    // MARK: - Closure
    var onTap: EmptyClosure?
    var onItemsChanged: AnyClosure<[Item]>?

    // MARK: - Init
    init(maxImages: Int = 5) {
        self.maxImages = maxImages
        super.init(frame: .zero)
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public
    func setExisting(_ urls: [String]) {
        items = Array(urls.prefix(maxImages)).map(Item.existing)
        rebuildThumbnails()
        onItemsChanged?(items)
    }

    func addImages(_ newImages: [UIImage]) {
        let remaining = maxImages - items.count
        guard remaining > 0 else { return }
        items.append(contentsOf: newImages.prefix(remaining).map(Item.new))
        rebuildThumbnails()
        onItemsChanged?(items)
    }

    // MARK: - Actions
    @objc private func addTapped() {
        onTap?()
    }

    // MARK: - Private
    private func rebuildThumbnails() {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for (index, item) in items.enumerated() {
            let container = UIView()
            container.snp.makeConstraints { $0.width.height.equalTo(thumbnailSize) }

            let iv = UIImageView()
            switch item {
            case .existing(let url): iv.setImage(with: url)
            case .new(let image): iv.image = image
            }
            iv.contentMode = .scaleAspectFill
            iv.clipsToBounds = true
            iv.layer.cornerRadius = FormHeroCard.innerCornerRadius
            iv.layer.cornerCurve = .continuous
            container.addSubview(iv)
            iv.snp.makeConstraints { $0.edges.equalToSuperview() }

            let deleteButton = UIButton(type: .system)
            let config = UIImage.SymbolConfiguration(pointSize: 10, weight: .bold)
            deleteButton.setImage(UIImage(systemName: Symbols.minus.symbolName, withConfiguration: config), for: .normal)
            deleteButton.tintColor = .white
            let deleteGlass = GlassView(cornerRadius: deleteButtonSize / 2, tint: GlassView.mediaTint)
            deleteGlass.isUserInteractionEnabled = false
            deleteButton.insertSubview(deleteGlass, at: 0)
            deleteGlass.snp.makeConstraints { $0.edges.equalToSuperview() }
            deleteButton.tag = index
            deleteButton.addTarget(self, action: #selector(deleteTapped(_:)), for: .touchUpInside)
            container.addSubview(deleteButton)
            deleteButton.snp.makeConstraints {
                $0.top.trailing.equalToSuperview().inset(4)
                $0.width.height.equalTo(deleteButtonSize)
            }

            stackView.addArrangedSubview(container)
        }

        addButton.isHidden = items.count >= maxImages
        if !addButton.isHidden {
            stackView.addArrangedSubview(addButton)
        }
    }

    @objc private func deleteTapped(_ sender: UIButton) {
        let index = sender.tag
        guard index < items.count else { return }
        items.remove(at: index)
        rebuildThumbnails()
        onItemsChanged?(items)
    }
}

// MARK: - Draw
extension FormMultiImagePickerField {
    private func draw() {
        addSubview(scrollView)
        scrollView.addSubview(stackView)

        scrollView.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.height.equalTo(thumbnailSize)
        }

        stackView.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.height.equalToSuperview()
        }

        addButton.snp.makeConstraints {
            $0.width.height.equalTo(thumbnailSize)
        }

        stackView.addArrangedSubview(addButton)
    }
}
