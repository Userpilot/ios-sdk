//
//  UPExperienceTooltipWrapperTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

/// The card's outline and placement, read from the wrapper's views and layers. No window: nothing is rendered.
final class UPExperienceTooltipWrapperTests: XCTestCase {

    /// The target, near the top of a 400 x 800 overlay, so the card goes below it.
    private let target = CGRect(x: 150, y: 100, width: 100, height: 40)

    func testCard_isAPlainRoundedRect_whenThePresentationLeavesThePointerOn() throws {
        let wrapper = makeWrapper(presentation: TooltipFixture.presentation(pointerEnabled: true))
        let card = wrapper.contentWrapperView
        XCTAssertEqual(wrapper.resolvedPlacement, .bottom)
        XCTAssertGreaterThan(card.bounds.width, 60)

        // On the edge facing the target, just past the rounded corner: a pointer's strip, were one drawn.
        let edge = CGPoint(x: Constants.Theme.tooltipCornerRadius + 2, y: 1)
        XCTAssertNotNil(card.hitTest(edge, with: nil))
        let shadow = try XCTUnwrap(wrapper.shadowWrappingView.layer.shadowPath)
        XCTAssertTrue(shadow.contains(edge))
    }

    func testFlowStepCard_sitsAtTheGapBelowTheLitTarget() {
        let wrapper = makeWrapper(presentation: TooltipFixture.presentation(pointerEnabled: false))

        let lit = target.maxY + Constants.Theme.tooltipHighlightPadding
        XCTAssertEqual(wrapper.shadowWrappingView.frame.minY, lit + Constants.Theme.tooltipGap)
    }

    // MARK: Helpers

    /// A wrapper showing one tooltip step against `target`, placed at once as the first placement is.
    private func makeWrapper(presentation: StepPresentation?) -> UPExperienceTooltipWrapper {
        let wrapper = UPExperienceTooltipWrapper()
        wrapper.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        wrapper.configure(presentation: presentation, theme: ExperienceTheme())
        wrapper.cardView.setupView(
            step: TooltipFixture.step(id: 0, order: 0), style: TooltipStyle(theme: ExperienceTheme()),
            isRTL: false, stepIndex: 0, stepCount: 1)
        wrapper.layoutIfNeeded()
        wrapper.targetRect = target
        wrapper.layoutIfNeeded()
        return wrapper
    }
}
