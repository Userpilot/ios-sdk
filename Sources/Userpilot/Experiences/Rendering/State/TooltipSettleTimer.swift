//
//  TooltipSettleTimer.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import Foundation

/// Gates step actions on main after a reveal or glide. The wait also applies under Reduce Motion,
/// so a double tap cannot advance past a step whose animation finished immediately.
internal final class TooltipSettleTimer {

    private(set) var isRunning = false

    /// Runs `work` on main after a delay in seconds; replaceable in tests.
    var schedule: (TimeInterval, @escaping () -> Void) -> Void = { delay, work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// Counts starts and cancels, so only the latest wait can end the timer.
    private var run = 0

    /// Restarts the full wait even when the previous transition is still settling.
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
