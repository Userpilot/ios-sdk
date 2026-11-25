//
//  CaptureConfirmationTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Verifies the confirmation sheet's element-count line, the name Save reports and the capture button's label.
//

import XCTest
@testable import Userpilot

final class CaptureConfirmationTests: XCTestCase {

    func testSummaryCountsTargetableElements() {
        XCTAssertEqual(
            BuilderCaptureStrings.targetableSummary(count: 5), "5 targetable elements found, outlined above.")
        XCTAssertEqual(
            BuilderCaptureStrings.targetableSummary(count: 1), "1 targetable elements found, outlined above.")
    }

    func testSummaryWarnsWhenNothingIsTargetable() {
        XCTAssertEqual(
            BuilderCaptureStrings.targetableSummary(count: 0),
            "Warning: no targetable elements were found on this screen. "
                + "Tooltips authored against this capture can't find a target.")
    }

    func testSaveReportsTheTrimmedName() {
        XCTAssertEqual(
            CaptureConfirmationViewController.screenName(typed: "  Checkout \n", suggested: "Home"), "Checkout")
    }

    func testSaveFallsBackToTheSuggestionForABlankName() {
        XCTAssertEqual(CaptureConfirmationViewController.screenName(typed: "", suggested: "Home"), "Home")
        XCTAssertEqual(CaptureConfirmationViewController.screenName(typed: " \n\t", suggested: "Home"), "Home")
    }

    func testCaptureButtonLabels() {
        XCTAssertEqual(BuilderCaptureStrings.captureButtonAccessibilityLabel, "Capture this screen for Userpilot")
        XCTAssertEqual(
            BuilderCaptureStrings.captureButtonAccessibilityHint,
            "Double tap to capture. Long press to exit capture mode.")
        XCTAssertEqual(BuilderCaptureStrings.exitAccessibilityLabel, "Exit Userpilot capture mode")
    }

    func testPillIsTheSharedFloatingControlSize() {
        XCTAssertEqual(UPFloatingPill.size, CGSize(width: 112, height: 56))
    }
}
