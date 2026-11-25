//
//  TooltipPagingTests+DoubleTap.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

/// A step action counts only once the step is revealed and settled, so a double tap never pages twice.
extension TooltipPagingTests {

    func testSecondTapWhileTheNextStepGlidesIn_isIgnored() {
        let sut = makeRevealedController(stepCount: 3)
        let settles = DeferredSettles()
        sut.settleGate.schedule = settles.schedule

        sut.handleAction(nil)
        sut.handleAction(nil)   // back-to-back: the user has not read step 1

        XCTAssertEqual(sut.viewModel.currentStepIndex, 1)
        XCTAssertEqual(stepEvents, ["seen_mobile_content_step 0", "completed_mobile_content_step 0",
                                    "seen_mobile_content_step 1"])
        XCTAssertEqual(settles.delays, [CALayer.userpilotTooltipGlideDuration])
    }

    func testTapOnceTheStepHasSettled_isAccepted() {
        // Guards the guard: it must not be satisfiable by breaking advancement.
        let sut = makeRevealedController(stepCount: 3)
        let settles = DeferredSettles()
        sut.settleGate.schedule = settles.schedule

        sut.handleAction(nil)
        settles.runAll()
        sut.handleAction(nil)

        XCTAssertEqual(sut.viewModel.currentStepIndex, 2)
    }

    func testSecondTapUnderReduceMotion_waitsForTheGlidesNormalDuration() {
        // The glide is instant, but the step still settles only after the glide's own duration.
        let sut = makeRevealedController(stepCount: 3)
        sut.wrapperView.isReduceMotionEnabled = { true }
        let settles = DeferredSettles()
        sut.settleGate.schedule = settles.schedule

        sut.handleAction(nil)
        sut.handleAction(nil)

        XCTAssertEqual(sut.viewModel.currentStepIndex, 1)
        XCTAssertEqual(settles.delays, [CALayer.userpilotTooltipGlideDuration])
        settles.runAll()
        sut.handleAction(nil)
        XCTAssertEqual(sut.viewModel.currentStepIndex, 2)
    }

    func testSecondTapWhileTheLastStepGlidesIn_doesNotCompleteIt() {
        let sut = makeRevealedController(stepCount: 2)
        let settles = DeferredSettles()
        sut.settleGate.schedule = settles.schedule

        sut.handleAction(nil)   // 0 -> 1, the Flow's last step
        sut.handleAction(nil)

        XCTAssertFalse(sut.hasReachedTerminalState)
        XCTAssertEqual(sut.viewModel.currentStepIndex, 1)
    }

    func testTapWhileTheFirstStepIsRevealing_isIgnored() {
        let settles = DeferredSettles()
        let sut = makeController(stepCount: 2, resolvable: ["tooltip-target-0", "tooltip-target-1"])
        sut.settleGate.schedule = settles.schedule
        present(sut)
        sut.targetCoordinator.start(retryIntervals: sut.retryIntervals)

        sut.handleAction(nil)

        XCTAssertEqual(sut.viewModel.currentStepIndex, 0)
        XCTAssertEqual(settles.delays, [UPExperienceTooltipWrapper.revealDuration])
    }
}

/// Holds each wait the settle gate schedules until the test runs it, standing in for a transition's real time.
final class DeferredSettles {
    private(set) var delays: [TimeInterval] = []
    private var pending: [() -> Void] = []

    var schedule: (TimeInterval, @escaping () -> Void) -> Void {
        { [weak self] delay, work in
            self?.delays.append(delay)
            self?.pending.append(work)
        }
    }

    /// Ends every wait scheduled so far, as their time passing would.
    func runAll() {
        let waits = pending
        pending.removeAll()
        waits.forEach { $0() }
    }
}
