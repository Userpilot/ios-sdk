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

    func testInlineCloseAddsItsHitLaneToNaturalWidthAndWrapsAtThePlacementCap() {
        let card = UPExperienceTooltipCard()
        func size(_ title: String, close: Bool) -> CGSize {
            var theme = ExperienceTheme()
            theme.dismissContent = DismissContentStyle(color: nil, colorType: nil, enabled: close)
            return sizeOfTitle(title, card: card, theme: theme)
        }

        let without = size("Your reports", close: false)
        let withClose = size("Your reports", close: true)
        XCTAssertEqual(withClose.width - without.width, 48 - 16, accuracy: 1)
        XCTAssertLessThan(withClose.height - without.height, 48 - 16)

        let title = String(repeating: "One ", count: 80)
        XCTAssertEqual(size(title, close: true).width, 240)
        XCTAssertGreaterThan(size(title, close: true).height, size(title, close: false).height)
    }

    func testNumericCounterContributesItsSingleLineWidthAndHeightAtTheRenderedTextSize() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Trait overrides need iOS 17") }
        let card = UPExperienceTooltipCard()
        let parent = UIViewController()
        card.attach(to: parent, textScaling: true)
        var theme = ExperienceTheme()
        theme.dismissContent = DismissContentStyle(color: nil, colorType: nil, enabled: false)
        for category in [UIContentSizeCategory.large, .accessibilityLarge] {
            card.traitOverrides.preferredContentSizeCategory = category
            card.updateTraitsIfNeeded()
            theme.progress = ProgressStyle(color: nil, colorType: nil, enabled: false, type: .counter)
            let without = sizeOfTitle("I", card: card, theme: theme)
            theme.progress = ProgressStyle(color: nil, colorType: nil, enabled: true, type: .counter)
            let withCounter = sizeOfTitle("I", card: card, theme: theme)
            let font = ExperienceFonts.font(family: theme.fontFamily, size: UPExperienceLayout.progressCounterSize,
                                            category: category == .large ? .large : .accessibilityLarge)
            let counterWidth = ("1 of 12" as NSString).size(withAttributes: [.font: font]).width
            XCTAssertEqual(withCounter.width, ceil(counterWidth) + 32)
            XCTAssertEqual(withCounter.height - without.height, 16 + max(20, ceil(font.lineHeight)), accuracy: 1)
        }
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
            card.setupView(step: step, theme: theme, isRTL: false, stepIndex: index, stepCount: 3)
            card.layoutIfNeeded()
        }
        bind(index: 0)
        XCTAssertEqual(window.rootViewController?.children.count, 1)
        let scroll = try XCTUnwrap(bodyScrollView(in: card))
        let frame = scroll.convert(scroll.bounds, to: card)
        XCTAssertEqual(frame.minY, 48, accuracy: 1)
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

    func testScrolledTextAndLinksStayBesideTheFixedCloseHitAreaInBothDirections() throws {
        let card = UPExperienceTooltipCard()
        let window = mount(card)
        defer { window.isHidden = true }
        var theme = ExperienceTheme()
        theme.dismissContent = DismissContentStyle(color: nil, colorType: nil, enabled: true)
        let link = Mark(type: Constants.Theme.textLink, attrs: MarkAttributes(
            fontSize: nil, href: "https://example.com/help", color: nil))
        let line = Line(type: .paragraph, attrs: nil, content: [Content(text: "Read more", marks: [link])])
        let blankTitle = Line(type: .heading, attrs: nil, content: [Content(text: " ", marks: nil)])
        let step = Step(id: 12, order: 0, sections: [Section(lines: [blankTitle] + Array(repeating: line, count: 18))],
                        buttonAction: nil, mobileTheme: theme)
        card.frame = CGRect(x: 0, y: 100, width: 220, height: 100)
        card.maximumWidth = card.bounds.width
        for rtl in [false, true] {
            card.setupView(step: step, theme: theme, isRTL: rtl, stepIndex: 0, stepCount: 1)
            card.layoutIfNeeded()
            let scroll = try XCTUnwrap(bodyScrollView(in: card))
            let frame = scroll.convert(scroll.bounds, to: card)
            XCTAssertEqual(frame.minY, 16, accuracy: 1)
            XCTAssertEqual(frame.minX, rtl ? 48 : 16, accuracy: 1)
            XCTAssertEqual(card.bounds.width - frame.maxX, rtl ? 16 : 48, accuracy: 1)
            scroll.setContentOffset(CGPoint(x: 0, y: 60), animated: false)
            card.layoutIfNeeded()
            let link = try XCTUnwrap(visibleLink(in: scroll, viewport: frame, card: card))
            let bodyPoint = link.convert(CGPoint(x: link.bounds.midX, y: link.bounds.midY), to: card)
            let bodyHit = try XCTUnwrap(card.hitTest(bodyPoint, with: nil))
            XCTAssertTrue(bodyHit.isDescendant(of: link), "Tapped \(bodyHit) at \(bodyPoint); link \(link)")
            let closePoint = CGPoint(x: rtl ? 24 : card.bounds.width - 24, y: 24)
            let hit = try XCTUnwrap(card.hitTest(closePoint, with: nil))
            XCTAssertFalse(hit.isDescendant(of: scroll))
        }
    }

    func testShortStep_fitsTheCardWithoutScrolling() {
        let card = UPExperienceTooltipCard()
        let window = mount(card)
        defer { window.isHidden = true }
        card.setupView(step: TooltipFixture.step(id: 1, order: 0), theme: ExperienceTheme(),
                       isRTL: false, stepIndex: 0, stepCount: 1)
        card.maximumWidth = 240
        card.frame.size = card.measuredContentSize(fittingWidth: card.maximumWidth)
        card.layoutIfNeeded()

        XCTAssertEqual(window.rootViewController?.children.count, 1)
        XCTAssertNil(bodyScrollView(in: card))
    }

    func testMultiStepProgressUsesTheFooterAndLegacyBarMeasuresAsDots() {
        let card = UPExperienceTooltipCard()
        let step = TooltipFixture.step(id: 0, order: 0)
        func height(_ kind: ProgressStyleType, steps: Int) -> CGFloat {
            var theme = ExperienceTheme()
            theme.progress = ProgressStyle(color: nil, colorType: nil, enabled: true, type: kind)
            card.setupView(step: step, theme: theme, isRTL: false, stepIndex: 0, stepCount: steps)
            return card.measuredContentSize(fittingWidth: 240).height
        }
        let single = height(.dots, steps: 1)
        let footerBase = single + Constants.Theme.tooltipActionSpacing
        XCTAssertEqual(height(.bar, steps: 3), height(.dots, steps: 3))
        XCTAssertEqual(height(.dots, steps: 3), footerBase + Constants.Theme.tooltipStepsDotsHeight)
        XCTAssertEqual(height(.counter, steps: 3), footerBase + Constants.Theme.tooltipStepsCounterHeight)
    }

    // MARK: Helpers

    private func sizeOfTitle(_ title: String, card: UPExperienceTooltipCard, theme: ExperienceTheme) -> CGSize {
        let heading = Line(type: .heading, attrs: nil, content: [Content(text: title, marks: nil)])
        let step = Step(id: 1, order: 0, sections: [Section(lines: [heading])], buttonAction: nil,
                        mobileTheme: theme, position: 1, stepType: .tooltip)
        card.setupView(step: step, theme: theme, isRTL: false, stepIndex: 0, stepCount: 12)
        return card.measuredContentSize(fittingWidth: 240)
    }

    private func mount(_ card: UPExperienceTooltipCard) -> UIWindow {
        let parent = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = parent
        window.isHidden = false
        parent.view.addSubview(card)
        card.attach(to: parent, textScaling: false)
        return window
    }

    private func visibleLink(in view: UIView, viewport: CGRect, card: UIView) -> UITextView? {
        if let link = view as? UPExperienceLinkText.LinkTextView,
            viewport.contains(link.convert(link.bounds, to: card)) { return link }
        return view.subviews.lazy.compactMap { self.visibleLink(in: $0, viewport: viewport, card: card) }.first
    }

    private func bodyScrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        return view.subviews.lazy.compactMap { self.bodyScrollView(in: $0) }.first
    }

    /// Binds `step` and lays the wrapper out, as the tooltip controller does on every step change.
    private func show(_ step: Step, on wrapper: UPExperienceTooltipWrapper) {
        wrapper.cardView.setupView(
            step: step, theme: ExperienceTheme(), isRTL: false, stepIndex: 0, stepCount: 1)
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
            step: step, theme: ExperienceTheme(), isRTL: false, stepIndex: 0, stepCount: 1)
        return card.measuredContentSize(fittingWidth: 400 - 2 * UPExperienceLayout.tooltipEdgeMargin)
    }
}
