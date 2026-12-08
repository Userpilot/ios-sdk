//
//  TooltipTouchRoutingTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 30/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Verifies which touches the tooltip overlay passes through to the app: the target's, and the card's only
//  where a card without controls covers a target that advances the step.
//

import XCTest
@testable import Userpilot

final class TooltipTouchRoutingTests: XCTestCase {

    private let target = CGRect(x: 0, y: 100, width: 400, height: 300)
    private let card = CGRect(x: 50, y: 150, width: 300, height: 150)

    func testTargetTapIsReportedBeforeTouchDeliveryReturnsToTheHost() {
        final class TargetTouch: UITouch {
            override func location(in view: UIView?) -> CGPoint { CGPoint(x: 75, y: 200) }
        }
        let touch = TargetTouch()
        let event = UIEvent()
        var reported: [CGPoint] = []
        let observer = TargetTapObserver { reported.append($0) }

        observer.touchesBegan([touch], with: event)
        observer.touchesEnded([touch], with: event)

        XCTAssertEqual(reported, [touch.location(in: nil)])
    }

    func testATouchOnTheCardOverTheTarget_staysOnTheCard() {
        let wrapper = makeWrapper(targetTapAction: { XCTFail("the card's touch must not act as the target") })

        XCTAssertFalse(wrapper.passesTouch(at: CGPoint(x: card.maxX - 10, y: card.minY + 10)))
    }

    func testATouchOnTheTargetOffTheCard_passesToTheApp_withOrWithoutATargetAction() {
        let point = CGPoint(x: 20, y: target.midY)

        XCTAssertTrue(makeWrapper(targetTapAction: nil).passesTouch(at: point))
        XCTAssertTrue(makeWrapper(targetTapAction: {}).passesTouch(at: point))
    }

    func testATouchOnTheDim_staysOnTheOverlay() {
        XCTAssertFalse(makeWrapper(targetTapAction: nil).passesTouch(at: CGPoint(x: 200, y: 600)))
    }

    func testACardWithoutCloseButton_yieldsOnlyATargetThatAdvancesTheStep() {
        let point = CGPoint(x: card.maxX - 10, y: card.minY + 10)

        let wrapper = makeWrapper(targetTapAction: {}, hasCloseButton: false)
        wrapper.backdropView.setKeyhole(CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10), animated: false)
        XCTAssertTrue(wrapper.passesTouch(at: point))
        XCTAssertFalse(wrapper.passesTouch(at: CGPoint(x: card.midX, y: card.midY)))
        XCTAssertFalse(makeWrapper(targetTapAction: nil, hasCloseButton: false).passesTouch(at: point))
    }

    func testACardWithAnActionButton_keepsAnOverlappingTouch() {
        let wrapper = makeWrapper(targetTapAction: {}, hasCloseButton: false, hasButtonLine: true)

        XCTAssertFalse(wrapper.passesTouch(at: CGPoint(x: card.midX, y: card.midY)))
    }

    // MARK: - Helpers

    private func makeWrapper(
        targetTapAction: (() -> Void)?, hasCloseButton: Bool = true, hasButtonLine: Bool = false
    ) -> UPExperienceTooltipWrapper {
        let wrapper = UPExperienceTooltipWrapper()
        var theme = ExperienceTheme()
        theme.dismissContent = DismissContentStyle(color: nil, colorType: nil, enabled: hasCloseButton)
        wrapper.cardView.setupView(
            step: TooltipFixture.step(id: 1, order: 0, hasButtonLine: hasButtonLine), theme: theme,
            isRTL: false, stepIndex: 0, stepCount: 1)
        wrapper.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        wrapper.backdropView.frame = wrapper.bounds
        wrapper.backdropView.setKeyhole(target, animated: false)
        wrapper.backdropView.onTargetTapped = targetTapAction
        wrapper.shadowWrappingView.frame = card
        wrapper.contentWrapperView.frame = wrapper.shadowWrappingView.bounds
        wrapper.cardView.frame = wrapper.contentWrapperView.bounds
        return wrapper
    }
}
