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

    func testHelpLink_whenNothingIsTargetable_linksToTheTargetableGuide() throws {
        let link = try XCTUnwrap(BuilderCaptureStrings.targetableHelpLink(count: 0))

        XCTAssertEqual(link.title, "Make elements targetable")
        XCTAssertEqual(
            link.url.absoluteString,
            "https://docs.userpilot.com/developer/installation/mobile/ios/tooltips#make-elements-targetable"
        )
    }

    func testHelpLink_whenElementsAreTargetable_isNil() {
        XCTAssertNil(BuilderCaptureStrings.targetableHelpLink(count: 1))
        XCTAssertNil(BuilderCaptureStrings.targetableHelpLink(count: 12))
    }

    func testSaveReportsTheTrimmedName() {
        XCTAssertEqual(
            CaptureConfirmationViewController.screenName(typed: "  Checkout \n", suggested: "Home"), "Checkout")
    }

    func testSaveFallsBackToTheSuggestionForABlankName() {
        XCTAssertEqual(CaptureConfirmationViewController.screenName(typed: "", suggested: "Home"), "Home")
        XCTAssertEqual(CaptureConfirmationViewController.screenName(typed: " \n\t", suggested: "Home"), "Home")
    }

    @MainActor
    func testRotatingRearrangesThePreviewAndPreservesTheEditedName() throws {
        let screenshot = UIGraphicsImageRenderer(size: CGSize(width: 800, height: 400)).image { _ in }
        let sheet = CaptureConfirmationViewController(
            annotatedScreenshot: screenshot, targetableElementCount: 0, suggestedScreenName: "Home"
        ) { _ in }
        let parent = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 844, height: 844))
        window.rootViewController = parent
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        parent.addChild(sheet)
        parent.view.addSubview(sheet.view)
        sheet.didMove(toParent: parent)

        func nameField(in view: UIView) -> UITextField? {
            if let field = view as? UITextField { return field }
            return view.subviews.lazy.compactMap { nameField(in: $0) }.first
        }
        func layout(width: CGFloat, height: CGFloat, sizeClass: UIUserInterfaceSizeClass) throws -> UITextField {
            if #available(iOS 17.0, *) {
                sheet.traitOverrides.verticalSizeClass = sizeClass
            } else {
                parent.setOverrideTraitCollection(UITraitCollection(verticalSizeClass: sizeClass), forChild: sheet)
            }
            sheet.view.frame = CGRect(x: 0, y: 0, width: width, height: height)
            sheet.view.setNeedsLayout()
            sheet.view.layoutIfNeeded()
            return try XCTUnwrap(nameField(in: sheet.view))
        }

        let portraitField = try layout(width: 390, height: 844, sizeClass: .regular)
        let portraitX = portraitField.convert(portraitField.bounds, to: sheet.view).minX
        portraitField.text = "Edited during capture"
        portraitField.sendActions(for: .editingChanged)

        let landscapeField = try layout(width: 844, height: 390, sizeClass: .compact)
        let landscapeX = landscapeField.convert(landscapeField.bounds, to: sheet.view).minX
        XCTAssertGreaterThan(landscapeX, portraitX + 250)
        XCTAssertLessThan(landscapeX, 844 * 0.65)
        XCTAssertEqual(landscapeField.text, "Edited during capture")
        XCTAssertTrue(landscapeField === portraitField)

        let restoredField = try layout(width: 390, height: 844, sizeClass: .regular)
        XCTAssertEqual(restoredField.convert(restoredField.bounds, to: sheet.view).minX, portraitX, accuracy: 1)
        XCTAssertEqual(restoredField.text, "Edited during capture")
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
