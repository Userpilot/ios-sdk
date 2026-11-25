//
//  CALayer+TooltipGlide.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The tooltip glide to a new target or step: the card's frame, its outline and the cutout each move from
//  what is on screen to their new value in one 300 ms linear animation, so they stay together.
//

import QuartzCore

internal extension CALayer {

    /// How long the card, its outline and the cutout take to glide to a new target or step.
    static let userpilotTooltipGlideDuration = Constants.Theme.tooltipTransitionDuration

    /// The value `keyPath` shows on screen: the presentation value once the layer has been drawn, else the model's.
    func userpilotOnScreenValue(forKeyPath keyPath: String) -> Any? {
        (presentation() ?? self).value(forKeyPath: keyPath)
    }

    /// Whether a glide of `keyPath` is still running.
    func userpilotIsGliding(_ keyPath: String) -> Bool {
        animation(forKey: Self.userpilotGlideKey(keyPath)) != nil
    }

    /// Glides `keyPath` from `value`, what was on screen, to its model value, which the caller has already set.
    /// Replaces a glide still running, so an interrupted glide continues from where it is instead of adding to it.
    func userpilotGlide(_ keyPath: String, from value: Any?) {
        let glide = CABasicAnimation(keyPath: keyPath)
        glide.fromValue = value
        glide.toValue = self.value(forKeyPath: keyPath)
        glide.duration = Self.userpilotTooltipGlideDuration
        glide.timingFunction = CAMediaTimingFunction(name: .linear)
        add(glide, forKey: Self.userpilotGlideKey(keyPath))
    }

    /// Ends a glide of `keyPath` at once, so the layer shows its model value.
    func userpilotStopGlide(_ keyPath: String) {
        removeAnimation(forKey: Self.userpilotGlideKey(keyPath))
    }

    /// The animation key of a glide of `keyPath`.
    static func userpilotGlideKey(_ keyPath: String) -> String {
        "userpilotTooltipGlide.\(keyPath)"
    }
}
