//
//  FormDatePickerField.swift
//  AppSeed
//
//  Created by Codex on 28.02.2026.
//

import UIKit
import SnapKit

final class FormDatePickerField: UIView {

    // MARK: - UI
    private lazy var rowView: FormRowView = {
        let view = FormRowView(symbol: Symbols.calendar.symbolName, title: title)
        view.onTap = { [weak self] in self?.presentPicker() }
        return view
    }()

    // MARK: - Properties
    private var selectedDate: Date?
    private let title: String
    private let placeholder: String?
    var range: ClosedRange<Date> = .distantPast ... .distantFuture
    var pickerStyle: DatePickerViewController.Style = .calendar

    // MARK: - Closure
    var onDateChange: AnyClosure<Date>?

    // MARK: - Init
    init(title: String, placeholder: String? = nil, date: Date? = nil) {
        self.selectedDate = date
        self.title = title
        self.placeholder = placeholder
        super.init(frame: .zero)
        updateDateLabel()
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Public
    func setDate(_ date: Date?) {
        selectedDate = date
        updateDateLabel()
    }

    // MARK: - Actions
    private func presentPicker() {
        guard let vc = findViewController() else { return }

        let pickerVC = DatePickerViewController(style: pickerStyle, date: selectedDate, range: range) { [weak self] date in
            guard let self else { return }
            self.selectedDate = date
            self.updateDateLabel()
            self.onDateChange?(date)
        }

        if let sheet = pickerVC.sheetPresentationController {
            let height = pickerStyle.sheetHeight
            let detent = UISheetPresentationController.Detent.custom { _ in height }
            sheet.detents = [detent]
            sheet.prefersGrabberVisible = true
            sheet.prefersEdgeAttachedInCompactHeight = true
        }

        vc.present(pickerVC, animated: true)
    }

    // MARK: - Private
    private func updateDateLabel() {
        if let date = selectedDate {
            rowView.setValue(DateHelper.shared.dateString(from: date, format: .dayMonthYear, locale: .current))
        } else {
            rowView.setValue(placeholder, isPlaceholder: true)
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
extension FormDatePickerField {
    private func draw() {
        addSubview(rowView)
        rowView.snp.makeConstraints { $0.edges.equalToSuperview() }
    }
}
