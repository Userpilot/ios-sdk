//
//  BuilderCaptureUploadRunTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 11/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Drives the upload retry run on virtual time and the capture-mode lifecycle around its results.
//

import XCTest
@testable import Userpilot

final class BuilderCaptureUploadRunTests: BuilderCaptureCoordinatorTestCase {

    // MARK: - Retry run

    func testTransientFailuresWaitTwoFourAndEightSecondsThenSaveOnTheFourthAttempt() throws {
        coordinator.start(session: makeLink("cap-retry"))
        try save()
        for attempt in 0..<3 {
            try finish(attempt, .failure(.transient(statusCode: 503)))
            try fireLastWait()
        }
        try finish(3, .success(()))

        XCTAssertEqual(delays, [2, 4, 8])
        XCTAssertEqual(remote.uploads.count, 4)
        XCTAssertEqual(Set(remote.uploads.map(\.upload.sessionID)), ["cap-retry"])
        XCTAssertEqual(dialogs.alerts, [.saved])
    }

    func testFourTransientFailuresShowRetryAndRetryStartsANewRun() throws {
        coordinator.start(session: makeLink())
        try save()
        for attempt in 0..<4 {
            try finish(attempt, .failure(.transient(statusCode: 503)))
            if attempt < 3 { try fireLastWait() }
        }

        XCTAssertEqual(delays, [2, 4, 8])
        XCTAssertEqual(remote.uploads.count, 4)
        XCTAssertEqual(dialogs.alerts, [.failure(.transient(statusCode: 503))])

        dialogs.tap(.retry)
        XCTAssertEqual(remote.uploads.count, 5)
        try finish(4, .failure(.transient(statusCode: 503)))
        XCTAssertEqual(delays.last, 2, "A new run starts its waits again")
    }

    func testThrottledThenSavedWaitsTenSeconds() throws {
        coordinator.start(session: makeLink())
        try save()
        try finish(0, .failure(.throttled))
        try fireLastWait()
        try finish(1, .success(()))

        XCTAssertEqual(delays, [10])
        XCTAssertEqual(dialogs.alerts, [.saved])
    }

    func testMixedFailuresStopAtFourAttempts() throws {
        coordinator.start(session: makeLink())
        try save()
        try finish(0, .failure(.transient(statusCode: 503)))
        try fireLastWait()
        try finish(1, .failure(.throttled))
        try fireLastWait()
        try finish(2, .failure(.transient(statusCode: 503)))
        try fireLastWait()
        try finish(3, .failure(.transient(statusCode: 503)))

        XCTAssertEqual(delays, [2, 10, 8])
        XCTAssertEqual(remote.uploads.count, 4)
        XCTAssertEqual(dialogs.alerts, [.failure(.transient(statusCode: 503))])
    }

    func testSecondThrottleEndsTheRun() throws {
        coordinator.start(session: makeLink())
        try save()
        try finish(0, .failure(.throttled))
        try fireLastWait()
        try finish(1, .failure(.throttled))

        XCTAssertEqual(delays, [10])
        XCTAssertEqual(remote.uploads.count, 2)
        XCTAssertEqual(dialogs.alerts, [.failure(.throttled)])
    }

    func testTokenSizeAndRejectionFailuresMakeOneAttempt() throws {
        let failures: [CaptureUploadError] = [
            .sessionExpired, .tooLarge, .rejected(statusCode: 422), .invalidToken, .sessionClosed(reason: "Closed.")
        ]
        for (index, failure) in failures.enumerated() {
            coordinator.start(session: makeLink())
            try save()
            try finish(index, failure.asFailure)

            XCTAssertEqual(remote.uploads.count, index + 1, "\(failure)")
            XCTAssertEqual(dialogs.alerts.last, .failure(failure))
        }
        XCTAssertTrue(delays.isEmpty)
    }

    func testStopDuringAWaitSendsNothingMore() throws {
        coordinator.start(session: makeLink())
        try save()
        try finish(0, .failure(.transient(statusCode: 503)))

        coordinator.stop()
        try fireLastWait()

        XCTAssertEqual(remote.uploads.count, 1)
        XCTAssertTrue(try XCTUnwrap(waits.last).isCancelled)
        XCTAssertFalse(BuilderCaptureMode.isActive)
    }

    func testLogoutDuringAWaitSendsNothingMore() throws {
        coordinator.start(session: makeLink())
        try save()
        try finish(0, .failure(.transient(statusCode: 503)))

        owner.logout()
        try fireLastWait()

        XCTAssertEqual(remote.uploads.count, 1)
        XCTAssertFalse(coordinator.isActive)
    }

    func testOversizedCaptureIsNotSent() throws {
        encoder.failure = .tooLarge
        coordinator.start(session: makeLink())
        try save()

        XCTAssertTrue(remote.uploads.isEmpty)
        XCTAssertEqual(dialogs.alerts, [.failure(.tooLarge)])
        dialogs.tap(.discard)
        XCTAssertTrue(coordinator.isActive)
    }

    func testUnencodableCaptureShowsPreparationFailed() throws {
        encoder.failure = .documentEncodingFailed
        coordinator.start(session: makeLink())
        try save()

        XCTAssertTrue(remote.uploads.isEmpty)
        XCTAssertEqual(dialogs.alerts, [.preparationFailed])
    }

    // MARK: - Lifecycle

    func testSavedKeepsCaptureModeAndTheNextScreenUploadsInTheSameSession() throws {
        coordinator.start(session: makeLink("cap-saved"))
        try save()
        try finish(0, .success(()))

        XCTAssertEqual(dialogs.alerts, [.saved])
        XCTAssertTrue(coordinator.isActive)
        XCTAssertTrue(BuilderCaptureMode.isActive)
        XCTAssertFalse(BuilderCaptureMode.endedSessionIDs.contains("cap-saved"))
        dialogs.tap(.discard)
        try save()
        try finish(1, .success(()))

        XCTAssertEqual(remote.uploads.map(\.upload.sessionID), ["cap-saved", "cap-saved"])
        XCTAssertEqual(dialogs.alerts, [.saved, .saved])
        XCTAssertTrue(coordinator.isActive)
    }

    func testAnExpiredSessionEndsCaptureModeAtOnceAndRefusesTheQRCode() throws {
        let link = makeLink("cap-401")
        coordinator.start(session: link)
        try save()
        try finish(0, .failure(.sessionExpired))

        XCTAssertEqual(dialogs.alerts, [.failure(.sessionExpired)])
        XCTAssertFalse(coordinator.isActive)
        XCTAssertFalse(BuilderCaptureMode.isActive)
        XCTAssertTrue(BuilderCaptureMode.endedSessionIDs.contains("cap-401"))
        coordinator.start(session: link)
        XCTAssertFalse(coordinator.isActive)
        XCTAssertEqual(dialogs.alerts.last, .linkSessionEnded)
    }

    func testAnInvalidTokenEndsCaptureModeButAValidQRCodeForTheSameSessionStartsAgain() throws {
        coordinator.start(session: makeLink("cap-bad-token", token: "token-bad"))
        try save()
        try finish(0, .failure(.invalidToken))

        XCTAssertEqual(dialogs.alerts, [.failure(.invalidToken)])
        XCTAssertFalse(coordinator.isActive)
        XCTAssertFalse(BuilderCaptureMode.endedSessionIDs.contains("cap-bad-token"))
        coordinator.start(session: makeLink("cap-bad-token"))
        XCTAssertTrue(coordinator.isActive)
        XCTAssertEqual(dialogs.alerts, [.failure(.invalidToken)], "No QR code ended alert")
    }

    func testScreenshotLimitAndOtherOSRefusalsEndCaptureModeAndRefuseTheQRCode() throws {
        let refusals = [
            (CaptureSessionSentence.limit, "capture_limit_reached"),
            (CaptureSessionSentence.otherOS, "platform_mismatch")
        ]
        for (index, (sentence, type)) in refusals.enumerated() {
            let link = makeLink("cap-closed-\(index)")
            coordinator.start(session: link)
            try save()
            let failure = CaptureUploadError.from(statusCode: 422, details: sentence, type: type)
            try finish(index, failure.asFailure)

            XCTAssertEqual(failure, .sessionClosed(reason: sentence))
            XCTAssertEqual(dialogs.alerts.last, .failure(failure))
            XCTAssertFalse(coordinator.isActive, sentence)
            XCTAssertTrue(BuilderCaptureMode.endedSessionIDs.contains(link.sessionID))
            coordinator.start(session: link)
            XCTAssertFalse(coordinator.isActive)
            XCTAssertEqual(dialogs.alerts.last, .linkSessionEnded)
        }
        XCTAssertEqual(remote.uploads.count, 2, "Never retried")
    }

    func testRejectedCaptureKeepsCaptureMode() throws {
        coordinator.start(session: makeLink())
        try save()
        try finish(0, .failure(.rejected(statusCode: 422)))

        dialogs.tap(.discard)

        XCTAssertTrue(coordinator.isActive)
        XCTAssertTrue(BuilderCaptureMode.isActive)
        try save()
        XCTAssertEqual(remote.uploads.count, 2)
    }

    func testLogoutDuringAnUploadEndsCaptureMode() throws {
        coordinator.start(session: makeLink("cap-logout"))
        try save()

        owner.logout()
        try finish(0, .success(()))

        XCTAssertTrue(remote.uploads[0].isCancelled)
        XCTAssertFalse(coordinator.isActive)
        XCTAssertFalse(BuilderCaptureMode.isActive)
        XCTAssertFalse(BuilderCaptureMode.endedSessionIDs.contains("cap-logout"), "The QR code stays usable")
        XCTAssertTrue(dialogs.alerts.isEmpty)
    }

    func testOneBackgroundTaskSpansTheWholeRun() throws {
        coordinator.start(session: makeLink())
        try save()
        try finish(0, .failure(.transient(statusCode: 503)))
        try fireLastWait()
        try finish(1, .failure(.transient(statusCode: 503)))
        let task = try XCTUnwrap(backgroundTasks.first)
        XCTAssertTrue(task.isRunning, "The wait between attempts keeps the background time")
        try fireLastWait()
        try finish(2, .success(()))

        XCTAssertEqual(backgroundTasks.count, 1)
        XCTAssertEqual(task.begins, 1)
        XCTAssertFalse(task.isRunning)
    }

    func testBackgroundExpiryEndsTheRunAsTransient() throws {
        coordinator.start(session: makeLink())
        try save()
        try finish(0, .failure(.transient(statusCode: 503)))

        try XCTUnwrap(backgroundTasks.first).expire()
        try fireLastWait()

        XCTAssertEqual(remote.uploads.count, 1)
        XCTAssertEqual(dialogs.alerts, [.failure(.transient(statusCode: nil))])
        XCTAssertTrue(coordinator.isActive)
    }
}

private extension CaptureUploadError {
    var asFailure: Result<Void, CaptureUploadError> { .failure(self) }
}
