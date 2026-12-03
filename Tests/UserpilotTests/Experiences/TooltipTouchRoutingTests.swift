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

        XCTAssertTrue(makeWrapper(targetTapAction: {}, hasCloseButton: false).passesTouch(at: point))
        XCTAssertFalse(makeWrapper(targetTapAction: nil, hasCloseButton: false).passesTouch(at: point))
    }

    func testACardWithAnActionButton_keepsTheTargetItCovers() {
        let wrapper = makeWrapper(targetTapAction: {}, hasCloseButton: false, hasActionButton: true)

        XCTAssertFalse(wrapper.passesTouch(at: CGPoint(x: card.maxX - 10, y: card.minY + 10)))
    }

    // MARK: - Helpers

    private func makeWrapper(
        targetTapAction: (() -> Void)?,
        hasCloseButton: Bool = true,
        hasActionButton: Bool = false
    ) -> TooltipWrapperView {
        let wrapper = TooltipWrapperView()
        wrapper.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        wrapper.backdropView.frame = wrapper.bounds
        wrapper.backdropView.setKeyhole(target, animated: false)
        wrapper.backdropView.onTargetTapped = targetTapAction
        wrapper.shadowWrappingView.frame = card
        wrapper.contentWrapperView.frame = wrapper.shadowWrappingView.bounds
        wrapper.cardView.frame = wrapper.contentWrapperView.bounds
        wrapper.cardView.subviews.first { $0 is UPDismissButton }?.isHidden = !hasCloseButton
        wrapper.cardView.hasActionButton = hasActionButton
        return wrapper
    }
}
