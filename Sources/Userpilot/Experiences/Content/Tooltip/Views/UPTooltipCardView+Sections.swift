//
//  UPTooltipCardView+Sections.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Builds the fixed tooltip body using the shared experience components.
//

import UIKit

internal extension UPTooltipCardView {
    /// Keeps title/body/action in a stable order and never creates media or extra CTA rows.
    /// With a close button, the first row ends short of it rather than sitting under it.
    func bindContent(_ content: TooltipContent, theme: ExperienceTheme, clearsCloseButton: Bool) {
        var rows: [UIView] = []
        if let title = content.title {
            let view = UPTextView()
            view.setupView(line: title, theme: theme)
            rows.append(view)
        }
        if !content.body.isEmpty {
            let view = UPTextContainerView()
            view.setupView(lines: content.body, theme: theme)
            rows.append(view)
        }
        if let line = content.button {
            let button = UPButtonView()
            button.setupViews(line: line, action: content.buttonAction, theme: theme) { [weak self] action in
                self?.onAction?(action)
            }
            rows.append(button)
        }
        if clearsCloseButton, let first = rows.first {
            rows[0] = rowClearingCloseButton(first)
        }
        rows.forEach(sectionsStackView.addArrangedSubview)
        if content.button != nil, rows.count > 1 {
            sectionsStackView.setCustomSpacing(Constants.Theme.tooltipActionSpacing, after: rows[rows.count - 2])
        }
    }

    private func rowClearingCloseButton(_ view: UIView) -> UIView {
        let row = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(view)
        let trailing = view.trailingAnchor.constraint(
            equalTo: row.trailingAnchor, constant: -Constants.Theme.tooltipCloseButtonClearance)
        // At 999 for the card's `width == 0` measuring pass, where the clearance cannot fit.
        trailing.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: row.topAnchor),
            view.bottomAnchor.constraint(equalTo: row.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            trailing
        ])
        return row
    }
}
