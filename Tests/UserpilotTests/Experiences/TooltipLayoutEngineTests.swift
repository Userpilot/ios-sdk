//
//  TooltipLayoutEngineTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

final class TooltipLayoutEngineTests: XCTestCase {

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
}
