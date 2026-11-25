//
//  TooltipSettleTimer.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The wait after a tooltip card's reveal or glide starts, so a step action can tell a tap on the step the user
//  saw from a double tap that would page past it.
//

import Foundation

/// Runs while a tooltip card's latest transition (a reveal, a glide to a step or to a moved target) has not had
/// its full time. It never reads the motion setting: under Reduce Motion the transition is instant but the wait
/// is not, so a double tap never pages twice. Main thread only.
internal final class TooltipSettleTimer {

    /// True from a transition's start until its wait ends or the timer is cancelled.
    private(set) var isRunning = false

    /// Runs `work` on main after a delay in seconds; replaceable in tests.
    var schedule: (TimeInterval, @escaping () -> Void) -> Void = { delay, work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Counts starts and cancels, so only the latest wait can end the timer.
    private var run = 0

    /// Starts, or restarts, a wait of `duration` from now.
    func start(duration: TimeInterval) {
        run += 1
        let current = run
        isRunning = true
        schedule(duration) { [weak self] in
            guard let self, self.run == current else { return }
            self.isRunning = false
        }
    }

    /// Stops the timer at teardown; a wait still pending does nothing when it ends.
    func cancel() {
        run += 1
        isRunning = false
    }
}
