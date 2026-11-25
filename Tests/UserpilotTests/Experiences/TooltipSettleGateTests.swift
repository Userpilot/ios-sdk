//
//  TooltipSettleGateTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

final class TooltipSettleGateTests: XCTestCase {

    func testBeginTransition_unsettlesTheStepUntilItsDurationHasPassed() {
        let gate = TooltipSettleGate()
        let settles = DeferredSettles()
        gate.schedule = settles.schedule
        XCTAssertTrue(gate.isSettled)

        gate.beginTransition(duration: 0.3)

        XCTAssertFalse(gate.isSettled)
        XCTAssertEqual(settles.delays, [0.3])
        settles.runAll()
        XCTAssertTrue(gate.isSettled)
    }

    func testOlderWaitEnding_leavesANewerTransitionUnsettled() {
        let gate = TooltipSettleGate()
        var waits: [() -> Void] = []
        gate.schedule = { _, work in waits.append(work) }

        gate.beginTransition(duration: 0.25)
        gate.beginTransition(duration: 0.3)
        waits[0]()

        XCTAssertFalse(gate.isSettled)
        waits[1]()
        XCTAssertTrue(gate.isSettled)
    }
}
