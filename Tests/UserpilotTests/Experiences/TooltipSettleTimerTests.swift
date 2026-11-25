//
//  TooltipSettleTimerTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

final class TooltipSettleTimerTests: XCTestCase {

    func testStart_runsUntilItsWaitEnds() {
        let timer = TooltipSettleTimer()
        let settles = DeferredSettles()
        timer.schedule = settles.schedule
        XCTAssertFalse(timer.isRunning)

        timer.start(duration: 0.3)

        XCTAssertTrue(timer.isRunning)
        XCTAssertEqual(settles.delays, [0.3])
        settles.runAll()
        XCTAssertFalse(timer.isRunning)
    }

    func testOlderWaitEnding_leavesARestartedTimerRunning() {
        let timer = TooltipSettleTimer()
        var waits: [() -> Void] = []
        timer.schedule = { _, work in waits.append(work) }

        timer.start(duration: 0.3)
        timer.start(duration: 0.3)
        waits[0]()

        XCTAssertTrue(timer.isRunning)
        waits[1]()
        XCTAssertFalse(timer.isRunning)
    }

    func testCancel_stopsTheTimerAndItsPendingWait() {
        let timer = TooltipSettleTimer()
        var waits: [() -> Void] = []
        timer.schedule = { _, work in waits.append(work) }
        timer.start(duration: 0.3)

        timer.cancel()
        timer.start(duration: 0.3)
        waits[0]()

        XCTAssertTrue(timer.isRunning)
    }
}
