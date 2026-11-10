//
//  DatePickerViewController.swift
//  AppSeed
//
//  Created by Codex on 28.02.2026.
//

import UIKit
import SnapKit

final class DatePickerViewController: UIViewController {

    // MARK: - UI
    private lazy var wheelPicker: UIDatePicker = {
        let picker = UIDatePicker()
        picker.datePickerMode = .date
        picker.preferredDatePickerStyle = .wheels
        picker.locale = LanguageManager.shared.appLocale
        picker.minimumDate = range.lowerBound
        picker.maximumDate = range.upperBound
        picker.date = initialDate ?? Date()
        return picker
    }()

    private lazy var calendarView: UICalendarView = {
        let view = UICalendarView()
        view.tintColor = Palette.palette1.color
        view.locale = .current
        view.delegate = self
        view.selectionBehavior = selection
        view.availableDateRange = DateInterval(start: range.lowerBound, end: range.upperBound)
        return view
    }()

    private lazy var doneButton: BaseButton = {
        let button = BaseButton(style: .accent)
        button.setTitle(Localizable.ok, for: .normal)
        button.isEnabled = style == .wheels
        button.addTarget(self, action: #selector(doneTapped), for: .touchUpInside)
        return button
    }()

    // MARK: - Properties
    private let style: Style
    private let initialDate: Date?
    private let range: ClosedRange<Date>
    private let onSelect: (Date) -> Void
    private lazy var selection = UICalendarSelectionSingleDate(delegate: self)
    private var selectedDate: Date?

    // MARK: - Init
    init(style: Style, date: Date? = nil, range: ClosedRange<Date> = .distantPast ... .distantFuture,
         onSelect: @escaping (Date) -> Void) {
        self.style = style
        self.initialDate = date
        self.range = range
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Life Cycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ColorBackground.backgroundPrimary.color
        draw()
        if style == .calendar {
            preselectInitialDate()
        }
    }

    // MARK: - Private
    private func preselectInitialDate() {
        guard let initialDate else { return }
        let components = Calendar.current.dateComponents([.year, .month, .day], from: initialDate)
        selection.setSelected(components, animated: false)
        selectedDate = initialDate
        doneButton.isEnabled = true
    }

    // MARK: - Actions
    @objc private func doneTapped() {
        let date = style == .wheels ? wheelPicker.date : selectedDate
        guard let date else { return }
        onSelect(date)
        dismiss(animated: true)
    }
}

// MARK: - Style
extension DatePickerViewController {
    enum Style {
        case wheels
        case calendar

        var sheetHeight: CGFloat {
            switch self {
            case .wheels: 360
            case .calendar: 480
            }
        }
    }
}

// MARK: - UICalendarViewDelegate
extension DatePickerViewController: UICalendarViewDelegate {
    func calendarView(_ calendarView: UICalendarView, didChangeVisibleDateComponentsFrom previousDateComponents: DateComponents) {
        guard let selected = selection.selectedDate else {
            doneButton.isEnabled = false
            return
        }
        let visible = calendarView.visibleDateComponents
        let sameMonth = selected.year == visible.year && selected.month == visible.month
        doneButton.isEnabled = sameMonth
    }
}

// MARK: - UICalendarSelectionSingleDateDelegate
extension DatePickerViewController: UICalendarSelectionSingleDateDelegate {
    func dateSelection(_ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?) {
        guard let components = dateComponents,
              let date = Calendar.current.date(from: components) else {
            selectedDate = nil
            doneButton.isEnabled = false
            return
        }
        selectedDate = date
        doneButton.isEnabled = true
    }
}

// MARK: - Draw
extension DatePickerViewController {
    private func draw() {
        view.addSubview(doneButton)
        doneButton.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(16)
            $0.trailing.equalToSuperview().offset(-16)
            $0.bottom.equalTo(view.safeAreaLayoutGuide).offset(-16)
            $0.height.equalTo(50)
        }

        switch style {
        case .wheels:
            view.addSubview(wheelPicker)
            wheelPicker.snp.makeConstraints {
                $0.top.equalToSuperview().offset(24)
                $0.leading.trailing.equalToSuperview().inset(16)
                $0.bottom.equalTo(doneButton.snp.top).offset(-16)
            }
        case .calendar:
            view.addSubview(calendarView)
            calendarView.snp.makeConstraints {
                $0.top.equalToSuperview().offset(20)
                $0.leading.equalToSuperview().offset(16)
                $0.trailing.equalToSuperview().offset(-16)
                $0.bottom.lessThanOrEqualTo(doneButton.snp.top).offset(-16)
            }
        }
    }
}
