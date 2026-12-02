//
//  UPExperienceTooltipMaskedView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import UIKit

// MARK: - Masked Hit Testing

/// Lets the backdrop receive touches outside the card’s rounded outline.
internal final class UPExperienceTooltipMaskedView: UIView {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let outline = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius)
        return outline.contains(point) ? super.hitTest(point, with: event) : nil
    }
}
