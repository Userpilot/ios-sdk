//
//  UPExperienceTooltipPassthroughView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The two views that decide which touches a tooltip claims.
//
//  A tooltip's card is a rectangle whose *visible* shape is not — it is a
//  rounded box with a pointer sticking out of one edge. Left alone, UIKit would
//  hand it every touch inside that rectangle, including the transparent corners
//  and the strip beside the pointer. These two types narrow that down to the
//  shape the user can actually see, and let everything else fall through to the
//  backdrop behind.
//

import UIKit

// MARK: - Passthrough Wrapper

/// A view that never claims a touch for itself — only its subviews can.
///
/// Wraps the masked card, so a tap the card's outline rejected falls through to
/// the backdrop instead of being absorbed by the shadow wrapper's rectangle.
/// Without it the mask produces dead zones rather than passthrough.
internal final class UPExperienceTooltipPassthroughView: UIView {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let result = super.hitTest(point, with: event)
        return result === self ? nil : result
    }
}
