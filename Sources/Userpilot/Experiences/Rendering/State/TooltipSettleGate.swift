//
//  TooltipSettleGate.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Whether a tooltip step's card has finished arriving, so a step action can tell a tap on the step the user
//  saw from a double tap that would page past it.
//

import Foundation

/// Tracks whether the tooltip's current step has settled: its card finished arriving, by a reveal or a glide
/// from the previous step, for that transition's normal duration. Reduce Motion makes the transition instant
/// but not shorter here, so a double tap never pages twice. Main thread only.
internal final class TooltipSettleGate {

    /// False from the start of a card's transition until its normal duration has passed.
    private(set) var isSettled = true

    /// Runs `work` on main after a delay in seconds; replaceable in tests.
    var schedule: (TimeInterval, @escaping () -> Void) -> Void = { delay, work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Counts transitions, so only the latest one's wait can settle the step.
    private var transition = 0

    /// A card started arriving: the step is unsettled for `duration`, the transition's normal duration. A newer
    /// transition restarts the wait.
    func beginTransition(duration: TimeInterval) {
        transition += 1
        let current = transition
        isSettled = false
        schedule(duration) { [weak self] in
            guard let self, self.transition == current else { return }
            self.isSettled = true
        }
    }
}
