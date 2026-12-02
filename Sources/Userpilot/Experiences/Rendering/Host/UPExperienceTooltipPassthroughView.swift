//
//  UPExperienceTooltipPassthroughView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import UIKit

// MARK: - Passthrough Wrapper

/// Lets touches rejected by the masked card reach the backdrop through its shadow wrapper.
internal final class UPExperienceTooltipPassthroughView: UIView {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let result = super.hitTest(point, with: event)
        return result === self ? nil : result
    }
}
