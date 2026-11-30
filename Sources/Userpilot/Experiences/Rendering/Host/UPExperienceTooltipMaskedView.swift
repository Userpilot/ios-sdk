//
//  UPExperienceTooltipMaskedView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The two views that decide which touches a tooltip claims.
//
//  A tooltip's card is a rectangle whose *visible* shape is not — it is a
//  rounded box. Left alone, UIKit would hand it every touch inside that
//  rectangle, including the transparent corners. These two types narrow that
//  down to the shape the user can actually see, and let everything else fall
//  through to the backdrop behind.
//

import UIKit

// MARK: - Masked Hit Testing

/// A view whose touchable area is its rounded outline, not its bounds.
///
/// The card's bounds are a rectangle, but its visible shape is clipped to its
/// rounded corners — so without this the transparent corners would still
/// swallow taps meant for the backdrop behind them.
internal final class UPExperienceTooltipMaskedView: UIView {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let outline = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius)
        return outline.contains(point) ? super.hitTest(point, with: event) : nil
    }
}
