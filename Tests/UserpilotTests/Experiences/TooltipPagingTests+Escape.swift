//
//  TooltipPagingTests+Escape.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  VoiceOver's escape gesture closes a tooltip like its close button, only while the card shows that button.
//

import XCTest
@testable import Userpilot

extension TooltipPagingTests {

    func testEscape_closesAVisibleTooltipWithACloseButton_likeTheButton() {
        let sut = makeRevealedController(stepCount: 2, stepThemes: Array(repeating: Self.closableTheme, count: 2))

        XCTAssertTrue(sut.accessibilityPerformEscape())

        XCTAssertTrue(sut.hasReachedTerminalState)
        XCTAssertEqual(dismissedEventCount, 1)
    }

    func testEscape_doesNothingWithoutACloseButton() {
        let sut = makeRevealedController(stepCount: 2)

        XCTAssertFalse(sut.accessibilityPerformEscape())

        XCTAssertFalse(sut.hasReachedTerminalState)
        XCTAssertEqual(dismissedEventCount, 0)
    }

    func testEscape_doesNothingBeforeTheTooltipIsRevealed() {
        let sut = makeController(stepCount: 2, stepThemes: Array(repeating: Self.closableTheme, count: 2))

        XCTAssertFalse(sut.accessibilityPerformEscape())

        XCTAssertFalse(sut.hasReachedTerminalState)
        XCTAssertEqual(dismissedEventCount, 0)
    }

    private static var closableTheme: ExperienceTheme {
        var theme = ExperienceTheme()
        theme.dismissContent = DismissContentStyle(color: nil, colorType: nil, enabled: true)
        return theme
    }

    private var dismissedEventCount: Int {
        harness.flowEvents.filter { $0.eventName == SDKEventsName.flowExperienceDismissed.rawValue }.count
    }
}
