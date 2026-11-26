//
//  TooltipRecoveryLadderTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 26/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Runs the shipped 300/600/900/1,200 ms retry ladder on a virtual clock: the attempt
//  times, the stop on success and the stop on teardown.
//

import XCTest
@testable import Userpilot

final class TooltipRecoveryLadderTests: XCTestCase {

    private var clock: LadderClock!

    override func setUp() {
        super.setUp()
        clock = LadderClock()
    }

    override func tearDown() {
        clock = nil
        super.tearDown()
    }

    func testRetryLadder_attemptsAtEachRungInOrderThenParks_forAMissingTarget() {
        var attemptTimes: [Int] = []
        var parkedAfter: [Int] = []
        let recovery = makeRecovery { completion in
            attemptTimes.append(self.clock.now)
            completion(.notFound)
        }
        recovery.onSearchFailed = { _, attempts in parkedAfter.append(attempts) }
        addTeardownBlock { recovery.cancel() }

        recovery.attemptNow()
        clock.advance(by: 10_000)

        XCTAssertEqual(Constants.Theme.tooltipRetryIntervals, [300, 600, 900, 1_200])
        XCTAssertEqual(attemptTimes, [0, 300, 900, 1_800, 3_000])
        XCTAssertEqual(parkedAfter, [5], "Only the last search of the ladder is reported")
        XCTAssertEqual(clock.pendingCount, 0, "A parked ladder schedules nothing")
    }

    func testRetryLadder_noRetryRunsBeforeItsRungIsDue_forAMissingTarget() {
        let recovery = makeRecovery { $0(.notFound) }
        addTeardownBlock { recovery.cancel() }

        recovery.attemptNow()
        clock.advance(by: 299)
        XCTAssertEqual(recovery.attemptCount, 1)
        clock.advance(by: 1)
        XCTAssertEqual(recovery.attemptCount, 2)
        clock.advance(by: 599)
        XCTAssertEqual(recovery.attemptCount, 2)
        clock.advance(by: 1)
        XCTAssertEqual(recovery.attemptCount, 3)
    }

    func testRetryLadder_stopsOnSuccess_forATargetFoundOnTheThirdAttempt() {
        var attemptTimes: [Int] = []
        var parked = 0
        let recovery = makeRecovery { completion in
            attemptTimes.append(self.clock.now)
            completion(attemptTimes.count < 3 ? .notFound : nil)
        }
        recovery.onSearchFailed = { _, _ in parked += 1 }
        addTeardownBlock { recovery.cancel() }

        recovery.attemptNow()
        clock.advance(by: 10_000)

        XCTAssertEqual(attemptTimes, [0, 300, 900])
        XCTAssertEqual(parked, 0)
        XCTAssertEqual(clock.pendingCount, 0)
    }

    func testRetryLadder_stopsOnTeardown_forACancelBetweenRungs() {
        var attemptTimes: [Int] = []
        let recovery = makeRecovery { completion in
            attemptTimes.append(self.clock.now)
            completion(.notFound)
        }
        recovery.onSearchFailed = { _, _ in XCTFail("A cancelled ladder must not park") }

        recovery.attemptNow()
        clock.advance(by: 400)
        recovery.cancel()
        clock.advance(by: 10_000)

        XCTAssertEqual(attemptTimes, [0, 300])
        XCTAssertEqual(clock.pendingCount, 0)
    }

    // MARK: Helpers

    private func makeRecovery(attempt: @escaping TooltipRecoveryController.Attempt) -> TooltipRecoveryController {
        TooltipRecoveryController(
            retryIntervals: Constants.Theme.tooltipRetryIntervals,
            schedule: clock.schedule,
            attempt: attempt
        )
    }
}

/// Virtual time for the retry ladder: work runs only when the test advances past its due time.
private final class LadderClock {
    private struct Entry {
        let due: Int
        let order: Int
        let work: DispatchWorkItem
    }

    private(set) var now = 0
    private var entries: [Entry] = []
    private var scheduled = 0

    /// Work that is scheduled and neither run nor cancelled.
    var pendingCount: Int { entries.filter { !$0.work.isCancelled }.count }

    func schedule(_ delayMilliseconds: Int, _ work: DispatchWorkItem) {
        scheduled += 1
        entries.append(Entry(due: now + delayMilliseconds, order: scheduled, work: work))
    }

    /// Moves time forward, running due work in time order, including work scheduled while advancing.
    func advance(by milliseconds: Int) {
        let target = now + milliseconds
        while let next = entries.filter({ $0.due <= target }).min(by: { ($0.due, $0.order) < ($1.due, $1.order) }) {
            entries.removeAll { $0.order == next.order }
            now = next.due
            if !next.work.isCancelled { next.work.perform() }
        }
        now = target
    }
}
