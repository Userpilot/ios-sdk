//
//  UPExperienceTooltipCardTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 26/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

/// The size the tooltip card's content asks for. No window: nothing is rendered.
final class UPExperienceTooltipCardTests: XCTestCase {

    /// A wider step after a narrow one is measured against the widest the card may be (the overlay less both edge
    /// margins), not against the narrow step's card, so it keeps its natural width instead of wrapping.
    func testAWideStepAfterANarrowOne_getsItsNaturalWidth() throws {
        let wrapper = UPExperienceTooltipWrapper()
        wrapper.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        wrapper.configure(presentation: nil, theme: ExperienceTheme())
        show(TooltipFixture.step(id: 0, order: 0, buttonTitle: "OK"), on: wrapper)
        wrapper.targetRect = CGRect(x: 150, y: 100, width: 100, height: 40)
        wrapper.layoutIfNeeded()
        let narrow = try XCTUnwrap(wrapper.cardView.reportedContentSize)

        show(TooltipFixture.step(id: 1, order: 1, buttonTitle: "Continue to the next part of the tour"), on: wrapper)

        let wide = try XCTUnwrap(wrapper.cardView.reportedContentSize)
        let natural = wrapper.cardView.measuredContentSize(fittingWidth: 400 - 2 * UPExperienceLayout.tooltipEdgeMargin)
        XCTAssertGreaterThan(natural.width, narrow.width)
        XCTAssertEqual(wide, natural)
    }

    /// With the user's text size well above the default, the content measures larger only when the app opted in to
    /// text scaling, and its height follows the same size as its width.
    func testTextScaling_measuresAtTheUsersTextSize_onlyWhenOn() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let authored = measure(textScaling: false, category: .accessibilityExtraLarge)
        let scaled = measure(textScaling: true, category: .accessibilityExtraLarge)
        let scaledAtDefaultSize = measure(textScaling: true, category: .large)

        XCTAssertEqual(authored, scaledAtDefaultSize)
        XCTAssertGreaterThan(scaled.width, authored.width)
        XCTAssertGreaterThan(scaled.height, authored.height)
    }

    // MARK: Helpers

    /// Binds `step` and lays the wrapper out, as the tooltip controller does on every step change.
    private func show(_ step: Step, on wrapper: UPExperienceTooltipWrapper) {
        wrapper.cardView.setupView(
            step: step, style: TooltipStyle(theme: ExperienceTheme()), isRTL: false, stepIndex: 0, stepCount: 1)
        wrapper.setNeedsLayout()
        wrapper.layoutIfNeeded()
    }

    /// A heading, a paragraph and a button, measured at the widest a card gets on a 400 pt overlay.
    @available(iOS 17.0, *)
    private func measure(textScaling: Bool, category: UIContentSizeCategory) -> CGSize {
        let card = UPExperienceTooltipCard()
        card.attach(to: UIViewController(), textScaling: textScaling)
        card.traitOverrides.preferredContentSizeCategory = category
        card.updateTraitsIfNeeded()
        let step = Step(
            id: 0, order: 0,
            sections: [Section(lines: [
                Line(type: .heading, attrs: nil, content: [Content(text: "Your reports", marks: nil)]),
                Line(type: .paragraph, attrs: nil, content: [Content(text: "Find every report here.", marks: nil)]),
                Line(type: .button, attrs: nil, content: [Content(text: "Got it", marks: nil)])
            ])],
            buttonAction: ButtonAction(buttonAction: "next", deepLink: nil), mobileTheme: ExperienceTheme(),
            position: 1, stepType: .tooltip
        )
        card.setupView(
            step: step, style: TooltipStyle(theme: ExperienceTheme()), isRTL: false, stepIndex: 0, stepCount: 1)
        return card.measuredContentSize(fittingWidth: 400 - 2 * UPExperienceLayout.tooltipEdgeMargin)
    }
}
