//
//  UIButton+Extensions.swift
//  Userpilot SDK
//
//  Created by Userpilot on 23/01/2025.
//  Copyright © 2024 Userpilot. All rights reserved.
//

import UIKit

extension UIButton {

    /// Keeps the plain and attributed titles in sync for the normal state.
    func config(with title: String, and color: UIColor) {
        let attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .foregroundColor: color
            ]
        )

        self.setAttributedTitle(attributedTitle, for: .normal)
        self.setTitle(title, for: .normal)
        self.setTitleColor(color, for: .normal)
    }
}
