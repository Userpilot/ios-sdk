//
//  TooltipLayoutEngineTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

/// Side selection, main-axis placement, edge pinning and cross-axis clamping, in points, against a 400 x 800
/// container with a 16 pt edge margin (safe bounds 16...384 x 16...784) and an 8 pt gap. The same cases as
/// Android's `TooltipLayoutEngineTest`.
final class TooltipLayoutEngineTests: XCTestCase {

    func testPreferredSide_winsWhenItFits_andCentresTheCardOnTheTarget() {
        let output = layout(target: rect(150, 400, 250, 440), preferred: .top)

        XCTAssertEqual(output.placement, .top)
        XCTAssertEqual(output.frame, rect(100, 292, 300, 392))
        XCTAssertEqual(output.offsetFromCenter, 0)
    }

    func testPreferredSideWithoutRoom_fallsBackToTheRoomierVerticalSide() {
        let output = layout(target: rect(150, 20, 250, 60), preferred: .top)

        XCTAssertEqual(output.placement, .bottom)
        XCTAssertEqual(output.frame, rect(100, 68, 300, 168))
    }

    func testNoVerticalRoom_usesTheRoomierHorizontalSide() {
        let output = layout(target: rect(20, 30, 100, 770), contentWidth: 150)

        XCTAssertEqual(output.placement, .right)
        XCTAssertEqual(output.frame, rect(108, 350, 258, 450))
    }

    func testNothingFits_keepsTheFullCardPinnedToTheRoomierSafeEdge() {
        let output = layout(target: rect(20, 30, 380, 770))

        XCTAssertEqual(output.placement, .bottom)
        XCTAssertEqual(output.frame, rect(100, 684, 300, 784))
    }

    func testCardPushedOffCentreByTheEdge_reportsHowFarItMoved() {
        let output = layout(target: rect(350, 400, 380, 440), preferred: .bottom)

        XCTAssertEqual(output.frame, rect(184, 448, 384, 548))
        XCTAssertEqual(output.offsetFromCenter, 81)
    }

    func testTargetPastTheFarEdge_pinsTheCardToTheSafeEdge() {
        let output = layout(target: rect(150, 900, 250, 940), preferred: .top)

        XCTAssertEqual(output.placement, .top)
        XCTAssertEqual(output.frame, rect(100, 684, 300, 784))
    }

    func testCardWiderThanTheSafeArea_isCappedToItWithoutAnInvertedClamp() {
        let output = layout(target: rect(150, 400, 250, 440), contentWidth: 1_000)

        XCTAssertEqual(output.frame.minX, 16)
        XCTAssertEqual(output.frame.maxX, 384)
    }

    func testPointerLength_extendsTheCardAlongTheChosenAxis() {
        let output = layout(target: rect(150, 400, 250, 440), preferred: .bottom, pointerLength: 8)

        XCTAssertEqual(output.frame, rect(100, 448, 300, 556))
    }

    private let margins = UIEdgeInsets(top: 24, left: 24, bottom: 24, right: 24)

    func testAPhoneCardSpansTheWindowBetweenItsMargins() {
        let width = TooltipLayoutEngine.maxCardWidth(
            containerBounds: CGRect(x: 0, y: 0, width: 390, height: 844), layoutMargins: margins)

        XCTAssertEqual(width, 342)
    }

    func testAPhoneInLandscapeKeepsThePhoneWidth() {
        let width = TooltipLayoutEngine.maxCardWidth(
            containerBounds: CGRect(x: 0, y: 0, width: 844, height: 390), layoutMargins: margins)

        XCTAssertEqual(width, 796)
    }

    func testALargeScreenCardIsAtMostHalfTheWindow() {
        let width = TooltipLayoutEngine.maxCardWidth(
            containerBounds: CGRect(x: 0, y: 0, width: 1180, height: 820), layoutMargins: margins)

        XCTAssertEqual(width, 590)
    }

    func testLongContentOnALargeScreenIsCappedToHalfTheWindow() {
        let output = TooltipLayoutEngine.layout(
            TooltipLayoutInput(
                containerBounds: CGRect(x: 0, y: 0, width: 820, height: 1180),
                layoutMargins: margins,
                targetRect: CGRect(x: 380, y: 500, width: 60, height: 40),
                preferredContentSize: CGSize(width: 700, height: 100),
                borderInsets: .zero,
                pointerLength: 0,
                distanceFromTarget: 8,
                preferredPlacement: nil
            )
        )

        XCTAssertEqual(output.frame.width, 410)
    }

    // MARK: Helpers

    private func layout(
        target: CGRect,
        preferred: TooltipPlacement? = nil,
        contentWidth: CGFloat = 200,
        pointerLength: CGFloat = 0
    ) -> TooltipLayoutOutput {
        TooltipLayoutEngine.layout(
            TooltipLayoutInput(
                containerBounds: CGRect(x: 0, y: 0, width: 400, height: 800),
                layoutMargins: UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16),
                targetRect: target,
                preferredContentSize: CGSize(width: contentWidth, height: 100),
                borderInsets: .zero,
                pointerLength: pointerLength,
                distanceFromTarget: 8,
                preferredPlacement: preferred
            )
        )
    }

    /// A rect from its edges, as Android's `TooltipRect(left, top, right, bottom)` reads.
    private func rect(_ left: CGFloat, _ top: CGFloat, _ right: CGFloat, _ bottom: CGFloat) -> CGRect {
        CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }
}
