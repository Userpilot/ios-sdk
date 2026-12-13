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
    ///
    /// With the close button, the first text row, the title or else the first paragraph, shares its line and
    /// wraps before it.
    func bindContent(_ content: TooltipContent, theme: ExperienceTheme, sharesCloseButtonLine: Bool) {
        var rows: [UIView] = []
        hasActionButton = content.button != nil
        firstTextRow = nil
        if let title = content.title {
            let view = UPTextView()
            view.setupView(line: title, theme: theme)
            firstTextRow = view
            rows.append(sharesCloseButtonLine ? reservingCloseButtonSpace(view) : view)
        }
        if !content.body.isEmpty {
            let view = UPTextContainerView()
            view.setupView(lines: content.body, theme: theme)
            if firstTextRow == nil, let paragraph = view.arrangedSubviews.first as? UPTextView {
                firstTextRow = paragraph
                if sharesCloseButtonLine {
                    view.removeArrangedSubview(paragraph)
                    view.insertArrangedSubview(reservingCloseButtonSpace(paragraph), at: 0)
                }
            }
            rows.append(view)
        }
        if let line = content.button {
            let button = UPButtonView()
            button.setupViews(line: line, action: content.buttonAction, theme: theme) { [weak self] action in
                self?.onAction?(action)
            }
            rows.append(button)
        }
        rows.forEach(sectionsStackView.addArrangedSubview)
        if content.button != nil, rows.count > 1 {
            sectionsStackView.setCustomSpacing(Constants.Theme.tooltipActionSpacing, after: rows[rows.count - 2])
        }
    }

    private func reservingCloseButtonSpace(_ row: UPTextView) -> UIView {
        let container = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(row)
        // At 999 for the same `width == 0` measuring pass as the progress row's pins.
        let trailing = row.trailingAnchor.constraint(
            equalTo: container.trailingAnchor, constant: -Constants.Theme.tooltipCloseButtonTextReserve)
        trailing.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: container.topAnchor),
            row.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            trailing
        ])
        return container
    }
}
