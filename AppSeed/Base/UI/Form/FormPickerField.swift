//
//  FormPickerField.swift
//  AppSeed
//
//  Created by Claude on 30.04.2026.
//

import UIKit
import SnapKit

// One chooser row: name and symbol on the leading edge, current value trailing, the whole row
// tappable. Options and time open the same PickerSheetViewController. Place it in a FormGroupView.
final class FormPickerField: UIView {

    // MARK: - Content
    private enum Content {
        case options
        case time
    }

    // MARK: - UI
    private lazy var rowView: FormRowView = {
        let view = FormRowView(symbol: icon, title: header)
        view.onTap = { [weak self] in self?.presentPicker() }
        return view
    }()

    // MARK: - Properties
    private let content: Content
    private let header: String
    private let icon: String
    private var options: [String]
    private(set) var selectedIndex: Int
    private let emptyIndex: Int?
    private var minutesFromMidnight: Int

    // MARK: - Closure
    var onSelectionChange: AnyClosure<Int>?
    var onTimeChange: AnyClosure<Int>?

    // MARK: - Init
    init(header: String, icon: String, options: [String], selectedIndex: Int, emptyIndex: Int? = nil) {
        self.content = .options
        self.emptyIndex = emptyIndex
        self.header = header
        self.icon = icon
        self.options = options
        self.selectedIndex = max(0, min(selectedIndex, options.count - 1))
        self.minutesFromMidnight = 0
        super.init(frame: .zero)
        draw()
        updateValueLabel()
    }

    init(header: String, icon: String, minutesFromMidnight: Int) {
        self.content = .time
        self.emptyIndex = nil
        self.header = header
        self.icon = icon
        self.options = []
        self.selectedIndex = 0
        self.minutesFromMidnight = minutesFromMidnight
        super.init(frame: .zero)
        draw()
        updateValueLabel()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public
    func setSelectedIndex(_ index: Int) {
        guard index >= 0, index < options.count else { return }
        selectedIndex = index
        updateValueLabel()
    }

    func setOptions(_ options: [String], selectedIndex: Int) {
        self.options = options
        self.selectedIndex = max(0, min(selectedIndex, options.count - 1))
        updateValueLabel()
    }

    func setTime(minutesFromMidnight: Int) {
        self.minutesFromMidnight = minutesFromMidnight
        updateValueLabel()
    }

    // MARK: - Actions
    private func presentPicker() {
        guard let vc = findViewController() else { return }

        let mode: PickerSheetViewController.Mode = switch content {
        case .options: .options(options, selectedIndex: selectedIndex)
        case .time: .time(minutesFromMidnight: minutesFromMidnight)
        }

        let pickerVC = PickerSheetViewController(mode: mode) { [weak self] value in
            guard let self else { return }
            switch self.content {
            case .options:
                self.selectedIndex = value
                self.updateValueLabel()
                self.onSelectionChange?(value)
            case .time:
                self.minutesFromMidnight = value
                self.updateValueLabel()
                self.onTimeChange?(value)
            }
        }

        if let sheet = pickerVC.sheetPresentationController {
            let detent = UISheetPresentationController.Detent.custom { _ in 320 }
            sheet.detents = [detent]
            sheet.prefersGrabberVisible = true
            sheet.prefersEdgeAttachedInCompactHeight = true
        }

        vc.present(pickerVC, animated: true)
    }

    // MARK: - Private
    private func updateValueLabel() {
        switch content {
        case .options:
            rowView.setValue(options.indices.contains(selectedIndex) ? options[selectedIndex] : nil,
                             isPlaceholder: selectedIndex == emptyIndex)
        case .time:
            var components = DateComponents()
            components.hour = minutesFromMidnight / 60
            components.minute = minutesFromMidnight % 60
            let date = Calendar.current.date(from: components) ?? Date()
            let formatter = DateFormatter()
            formatter.locale = .current
            formatter.timeStyle = .short
            rowView.setValue(formatter.string(from: date))
        }
    }

    private func findViewController() -> UIViewController? {
        var responder: UIResponder? = self
        while let next = responder?.next {
            if let vc = next as? UIViewController { return vc }
            responder = next
        }
        return nil
    }
}

// MARK: - Draw
extension FormPickerField {
    private func draw() {
        addSubview(rowView)
        rowView.snp.makeConstraints { $0.edges.equalToSuperview() }
    }
}
