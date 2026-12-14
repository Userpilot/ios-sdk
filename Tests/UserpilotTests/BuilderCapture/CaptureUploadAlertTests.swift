//
//  CaptureUploadAlertTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Verifies each capture outcome maps to the available operator actions and session lifetime.
//

import XCTest
@testable import Userpilot

final class CaptureUploadAlertTests: XCTestCase {

    func testSuccessAndLocalFailuresDiscardAndKeepCapturing() {
        let alerts: [CaptureUploadAlert] = [.saved, .preparationFailed, .invalidLink, .linkSessionEnded,
                                           .cannotCaptureYet, .failure(.tooLarge),
                                           .failure(.rejected(statusCode: 422))]
        for alert in alerts {
            XCTAssertFalse(alert.endsSession)
            XCTAssertEqual(alert.buttons.map(\.action), [.discard])
        }
    }

    func testTokenAndSessionFailuresEndCaptureMode() {
        let alerts: [CaptureUploadAlert] = [.failure(.invalidToken), .failure(.sessionExpired),
                                           .failure(.sessionClosed(reason: "Expired"))]
        for alert in alerts {
            XCTAssertTrue(alert.endsSession)
            XCTAssertEqual(alert.buttons.map(\.action), [.endSession])
        }
    }

    func testRecoverableUploadsOfferDiscardAndRetry() {
        for alert in [CaptureUploadAlert.failure(.throttled), .failure(.transient(statusCode: nil))] {
            XCTAssertFalse(alert.endsSession)
            XCTAssertEqual(alert.buttons.map(\.action), [.discard, .retry])
        }
    }

    func testServerFailureReasonReachesTheAlert() {
        let message = "Expected PNG bytes."
        XCTAssertEqual(CaptureUploadAlert.failure(.rejected(statusCode: 422, reason: message)).message, message)
        XCTAssertEqual(CaptureUploadAlert.failure(.sessionClosed(reason: message)).message, message)
    }

    func testSystemAlertKeepsButtonOrderAndPrefersRetry() {
        let controller = CaptureUploadAlert.failure(.transient(statusCode: nil)).makeController { _ in }
        XCTAssertEqual(controller.preferredStyle, .alert)
        XCTAssertEqual(controller.actions.map(\.title), ["Cancel", "Retry"])
        XCTAssertEqual(controller.actions.map(\.style), [.cancel, .default])
        XCTAssertEqual(controller.preferredAction?.title, "Retry")
    }
}
