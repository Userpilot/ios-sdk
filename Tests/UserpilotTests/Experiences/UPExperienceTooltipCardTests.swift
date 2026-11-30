//
//  UPExperienceTooltipCardTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 26/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

/// The tooltip's measured size and its scroll viewport when the placement engine constrains the card.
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

    func testLongContentUsesTheSameWidthForMeasurementAndPlacementWhenTheWindowResizes() throws {
        let wrapper = UPExperienceTooltipWrapper()
        wrapper.configure(presentation: nil, theme: ExperienceTheme())
        let step = TooltipFixture.step(id: 0, order: 0, buttonTitle: String(repeating: "Wide title ", count: 20))
        let cases: [(CGSize, CGFloat)] = [
            (CGSize(width: 844, height: 390), 796),
            (CGSize(width: 820, height: 1180), 410),
            (CGSize(width: 1180, height: 820), 590)
        ]
        for (size, expectedWidth) in cases {
            wrapper.frame = CGRect(origin: .zero, size: size)
            wrapper.targetRect = CGRect(x: size.width / 2 - 30, y: size.height / 2, width: 60, height: 40)
            show(step, on: wrapper)

            let measured = try XCTUnwrap(wrapper.cardView.reportedContentSize)
            XCTAssertEqual(measured.width, expectedWidth, accuracy: 1)
            XCTAssertEqual(wrapper.shadowWrappingView.frame.width, expectedWidth, accuracy: 1)
        }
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

    func testLongStep_scrollsBetweenPinnedControls_andResetsOnlyWhenTheStepChanges() throws {
        let card = UPExperienceTooltipCard()
        let window = mount(card)
        defer { window.isHidden = true }
        card.frame = CGRect(x: 40, y: 150, width: 240, height: 170)
        card.maximumWidth = 240
        var theme = ExperienceTheme()
        theme.dismissContent = DismissContentStyle(color: nil, colorType: nil, enabled: true)
        theme.progress = ProgressStyle(color: nil, colorType: nil, enabled: true, type: .counter)
        let step = TooltipFixture.step(id: 1, order: 0, buttonTitle: String(repeating: "More information ", count: 60))
        func bind(index: Int) {
            card.setupView(step: step, style: TooltipStyle(theme: theme), isRTL: false, stepIndex: index, stepCount: 3)
            card.layoutIfNeeded()
        }
        bind(index: 0)
        XCTAssertEqual(window.rootViewController?.children.count, 1)
        let scroll = try XCTUnwrap(bodyScrollView(in: card))
        let frame = scroll.convert(scroll.bounds, to: card)
        XCTAssertEqual(frame.minY, Constants.Theme.tooltipCloseButtonContentTop, accuracy: 1)
        let footerSpace = Constants.Theme.tooltipContentInset + Constants.Theme.tooltipStepsCounterHeight
            + Constants.Theme.tooltipActionSpacing
        XCTAssertEqual(frame.maxY, card.bounds.height - footerSpace, accuracy: 1)
        XCTAssertGreaterThan(scroll.contentSize.height, frame.height + 50)
        scroll.setContentOffset(CGPoint(x: 0, y: 50), animated: false)

        card.maximumWidth -= 20
        card.layoutIfNeeded()
        XCTAssertTrue(bodyScrollView(in: card) === scroll)
        XCTAssertEqual(scroll.contentOffset.y, 50, accuracy: 1)

        // A new position can reuse a backend step ID.
        bind(index: 1)
        let next = try XCTUnwrap(bodyScrollView(in: card))
        XCTAssertEqual(next.contentOffset.y, -next.adjustedContentInset.top, accuracy: 1)
    }

    func testShortStep_fitsTheCardWithoutScrolling() {
        let card = UPExperienceTooltipCard()
        let window = mount(card)
        defer { window.isHidden = true }
        card.setupView(step: TooltipFixture.step(id: 1, order: 0), style: TooltipStyle(theme: ExperienceTheme()),
                       isRTL: false, stepIndex: 0, stepCount: 1)
        card.maximumWidth = 240
        card.frame.size = card.measuredContentSize(fittingWidth: card.maximumWidth)
        card.layoutIfNeeded()

        XCTAssertEqual(window.rootViewController?.children.count, 1)
        XCTAssertNil(bodyScrollView(in: card))
    }

    func testProgressAddsAFooterOnlyForDotsAndCounterInAMultiStepFlow() {
        let card = UPExperienceTooltipCard()
        let step = TooltipFixture.step(id: 0, order: 0)
        func height(_ kind: ProgressStyleType, steps: Int) -> CGFloat {
            var theme = ExperienceTheme()
            theme.progress = ProgressStyle(color: nil, colorType: nil, enabled: true, type: kind)
            card.setupView(step: step, style: TooltipStyle(theme: theme), isRTL: false, stepIndex: 0, stepCount: steps)
            return card.measuredContentSize(fittingWidth: 240).height
        }
        let single = height(.dots, steps: 1)
        let footerBase = single + Constants.Theme.tooltipActionSpacing
        XCTAssertEqual(height(.bar, steps: 3), single)
        XCTAssertEqual(height(.dots, steps: 3), footerBase + Constants.Theme.tooltipStepsDotsHeight)
        XCTAssertEqual(height(.counter, steps: 3), footerBase + Constants.Theme.tooltipStepsCounterHeight)
    }

    // MARK: Helpers

    private func mount(_ card: UPExperienceTooltipCard) -> UIWindow {
        let parent = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = parent
        window.isHidden = false
        parent.view.addSubview(card)
        card.attach(to: parent, textScaling: false)
        return window
    }

    private func bodyScrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        return view.subviews.lazy.compactMap { self.bodyScrollView(in: $0) }.first
    }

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
