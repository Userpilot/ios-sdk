//
//  TooltipHitTestingViews.swift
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
internal final class TooltipPassthroughView: UIView {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let result = super.hitTest(point, with: event)
        return result === self ? nil : result
    }
}

// MARK: - Masked Hit Testing

/// A view whose touchable area is its mask, not its bounds.
///
/// The card's bounds are a rectangle, but its visible shape is the tooltip
/// outline — so without this the transparent corners beside the pointer would
/// still swallow taps meant for the backdrop behind them.
internal final class TooltipMaskedView: UIView {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let maskPath = (layer.mask as? CAShapeLayer)?.path else {
            return super.hitTest(point, with: event)
        }
        return maskPath.contains(point) ? super.hitTest(point, with: event) : nil
    }
}

// MARK: - Target Passthrough

/// A touch on the target belongs to the app, which runs the target's own action. The card sits above the target
/// and keeps every touch on it, so its close button and text never act as the target where the two overlap.
/// A card without a close button on a step a target tap advances yields the target instead: it has no control of
/// its own, and when no side has room it can cover the whole target, the step's only exit.
extension TooltipWrapperView: OverlayTouchPassthrough {

    func passesTouch(at point: CGPoint) -> Bool {
        guard !isHidden else { return false }
        let yieldsTarget = backdropView.onTargetTapped != nil && !cardView.hasCloseButton
        if !yieldsTarget, shadowWrappingView.hitTest(convert(point, to: shadowWrappingView), with: nil) != nil {
            return false
        }
        return backdropView.passesTouch(at: convert(point, to: backdropView))
    }
}
