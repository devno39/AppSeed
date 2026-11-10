//
//  GlassPageControl.swift
//  AppSeed
//
//  Created by Claude on 6.10.2026.
//

import UIKit
import SnapKit

final class GlassPageControl: UIView {

    // MARK: - UI
    private lazy var glassView = GlassView(cornerRadius: height / 2, tint: GlassView.mediaTint)

    private lazy var pageControl: UIPageControl = {
        let control = UIPageControl()
        control.currentPageIndicatorTintColor = .white
        control.pageIndicatorTintColor = UIColor.white.withAlphaComponent(0.4)
        control.hidesForSinglePage = false
        control.isUserInteractionEnabled = false
        control.backgroundStyle = .minimal
        return control
    }()

    // MARK: - Properties
    private let height: CGFloat
    private let horizontalInset: CGFloat

    // MARK: - Init
    init(height: CGFloat = 24, horizontalInset: CGFloat = 6) {
        self.height = height
        self.horizontalInset = horizontalInset
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        draw()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Configure
    func configure(numberOfPages: Int, currentPage: Int) {
        pageControl.numberOfPages = numberOfPages
        pageControl.currentPage = currentPage
    }

    func setCurrentPage(_ page: Int) {
        pageControl.currentPage = page
    }
}

// MARK: - Draw
extension GlassPageControl {
    private func draw() {
        addSubview(glassView)
        glassView.contentView.addSubview(pageControl)

        glassView.snp.makeConstraints {
            $0.edges.equalToSuperview()
            $0.height.equalTo(height)
        }
        pageControl.snp.makeConstraints {
            $0.centerY.equalTo(glassView)
            $0.leading.trailing.equalTo(glassView).inset(horizontalInset)
        }
    }
}
