//
//  UPExperienceTooltipWrapperTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

/// The card's outline and placement, including transitions sampled from the window's presentation layers.
final class UPExperienceTooltipWrapperTests: XCTestCase {

    /// The target, near the top of a 400 x 800 overlay, so the card goes below it.
    private let target = CGRect(x: 150, y: 100, width: 100, height: 40)

    func testCard_isAPlainRoundedRect_whenThePresentationLeavesThePointerOn() throws {
        let wrapper = makeWrapper(presentation: TooltipFixture.presentation(pointerEnabled: true))
        let card = wrapper.contentWrapperView
        XCTAssertEqual(wrapper.resolvedPlacement, .bottom)
        XCTAssertGreaterThan(card.bounds.width, 60)

        // On the edge facing the target, just past the rounded corner: a pointer's strip, were one drawn.
        let edge = CGPoint(x: UPExperienceLayout.tooltipCardRadius + 2, y: 1)
        XCTAssertNotNil(card.hitTest(edge, with: nil))
        let shadow = try XCTUnwrap(wrapper.shadowWrappingView.layer.shadowPath)
        XCTAssertTrue(shadow.contains(edge))
    }

    func testCard_isTheSizeOfItsContent_withNoBorderMargin() throws {
        // Pointer off: an enabled pointer keeps its length in the frame, on both platforms.
        let wrapper = makeWrapper(presentation: TooltipFixture.presentation(pointerEnabled: false))
        let content = try XCTUnwrap(wrapper.cardView.reportedContentSize)

        // Android adds nothing around the measured content: the card has no border.
        XCTAssertEqual(wrapper.shadowWrappingView.frame.size, content)
        XCTAssertEqual(wrapper.contentWrapperView.layoutMargins, .zero)
    }

    func testFlowStepCard_sitsAtTheGapBelowTheLitTarget() {
        let wrapper = makeWrapper(presentation: TooltipFixture.presentation(pointerEnabled: false))

        let lit = target.maxY + UPExperienceLayout.tooltipHighlightPadding
        XCTAssertEqual(wrapper.shadowWrappingView.frame.minY, lit + UPExperienceLayout.tooltipTargetGap)
    }

    // MARK: Glide

    func testGlide_movesTheCardItsOutlineAndTheCutoutTogether_linearlyOver300ms() throws {
        let wrapper = makeWrapper(presentation: nil)

        wrapper.targetRect = CGRect(x: 150, y: 300, width: 100, height: 40)

        for (layer, keyPath) in glidedValues(of: wrapper) {
            let glide = try XCTUnwrap(
                layer.animation(forKey: CALayer.userpilotGlideKey(keyPath)) as? CABasicAnimation, keyPath)
            XCTAssertEqual(glide.duration, 0.3, keyPath)
            XCTAssertEqual(controlPoints(of: glide.timingFunction), [0, 0, 1, 1], keyPath)
            XCTAssertTrue(isEqual(glide.toValue, layer.value(forKeyPath: keyPath)), keyPath)
        }
        XCTAssertEqual(wrapper.contentWrapperView.layer.cornerRadius, UPExperienceLayout.tooltipCardRadius)
        XCTAssertTrue(wrapper.contentWrapperView.clipsToBounds)
    }

    func testInterruptedGlide_continuesFromWhatIsOnScreen() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let wrapper = makeWrapper(presentation: nil, target: CGRect(x: 50, y: 100, width: 100, height: 40))
        window.addSubview(wrapper)
        window.isHidden = false
        addTeardownBlock { window.isHidden = true }
        CATransaction.flush()
        // Frozen time, so the glide is sampled halfway without waiting for it.
        window.layer.speed = 0
        wrapper.targetRect = CGRect(x: 250, y: 100, width: 100, height: 40)
        CATransaction.flush()
        window.layer.timeOffset = 0.15
        let card = try XCTUnwrap(wrapper.shadowWrappingView.layer.presentation())
        let hole = try XCTUnwrap(keyholeLayer(of: wrapper).presentation()?.path)
        // Halfway between the two targets' cards: 100 + 200, centred, and halfway along the cutout.
        XCTAssertEqual(card.position.x, 200, accuracy: 0.5)
        XCTAssertFalse(hole.contains(CGPoint(x: 200, y: 120), using: .evenOdd))

        wrapper.targetRect = CGRect(x: 150, y: 300, width: 100, height: 40)

        let from = glide(wrapper.shadowWrappingView.layer, "position")?.fromValue
        let position = try XCTUnwrap((from as? NSValue)?.cgPointValue)
        XCTAssertEqual(position.x, card.position.x, accuracy: 0.01)
        XCTAssertEqual(position.y, card.position.y, accuracy: 0.01)
        let holeFrom = try XCTUnwrap(glide(keyholeLayer(of: wrapper), "path")?.fromValue)
        XCTAssertTrue(isEqual(holeFrom, hole))
    }

    func testShrinkingCard_keepsItsFillAcrossTheMovingOutline() throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let wrapper = makeWrapper(presentation: nil)
        window.addSubview(wrapper)
        window.isHidden = false
        defer { window.isHidden = true }

        var theme = ExperienceTheme()
        theme.colors = ColorsStyle(backgroundColor: "#80402080", textColor: nil, titleColor: nil)
        wrapper.configure(presentation: nil, theme: theme)
        func showButton(_ title: String) {
            wrapper.cardView.setupView(step: TooltipFixture.step(id: 0, order: 0, buttonTitle: title),
                                       style: TooltipStyle(theme: theme), isRTL: false, stepIndex: 0, stepCount: 1)
            wrapper.layoutIfNeeded()
        }
        showButton("Continue to the next part of the tour")
        let wide = wrapper.contentWrapperView.bounds.width
        CATransaction.flush()
        window.layer.speed = 0
        wrapper.targetRect = target.offsetBy(dx: 0, dy: 200)
        showButton("OK")
        CATransaction.flush()
        window.layer.timeOffset = 0.15

        let clip = try XCTUnwrap(wrapper.contentWrapperView.layer.presentation())
        XCTAssertGreaterThan(clip.bounds.width, wrapper.cardView.bounds.width)
        XCTAssertLessThan(clip.bounds.width, wide)
        XCTAssertEqual(try XCTUnwrap(clip.backgroundColor).alpha, theme.backgroundColor.cgColor.alpha, accuracy: 0.01)
    }

    func testRelayoutDuringAGlide_leavesItRunning() {
        let wrapper = makeWrapper(presentation: nil)
        wrapper.targetRect = CGRect(x: 150, y: 300, width: 100, height: 40)
        let running = glide(wrapper.shadowWrappingView.layer, "position")

        wrapper.setNeedsLayout()
        wrapper.layoutIfNeeded()

        XCTAssertNotNil(running)
        XCTAssertTrue(isEqual(glide(wrapper.shadowWrappingView.layer, "position")?.fromValue, running?.fromValue))
    }

    func testNewFrameDuringAGlide_continuesTheGlideToIt() {
        let wrapper = makeWrapper(presentation: nil)
        wrapper.targetRect = CGRect(x: 150, y: 300, width: 100, height: 40)

        wrapper.preferredPlacement = .top
        wrapper.positionContent(animated: false)

        XCTAssertEqual(wrapper.resolvedPlacement, .top)
        XCTAssertLessThan(wrapper.shadowWrappingView.frame.maxY, 300)
        let glide = glide(wrapper.shadowWrappingView.layer, "position")
        XCTAssertTrue(isEqual(glide?.toValue, NSValue(cgPoint: wrapper.shadowWrappingView.layer.position)))
    }

    func testReduceMotion_landsTheCardAndCutoutAtOnce() {
        let wrapper = makeWrapper(presentation: nil, reducesMotion: true)
        let next = CGRect(x: 150, y: 300, width: 100, height: 40)

        wrapper.targetRect = next

        for (layer, keyPath) in glidedValues(of: wrapper) {
            XCTAssertNil(layer.animation(forKey: CALayer.userpilotGlideKey(keyPath)), keyPath)
        }
        XCTAssertEqual(wrapper.backdropView.keyholeRect, next)
        XCTAssertEqual(wrapper.shadowWrappingView.frame.minY,
                       next.maxY + UPExperienceLayout.tooltipHighlightPadding + UPExperienceLayout.tooltipTargetGap)
    }

    func testLayoutInsideARotationsAnimation_movesTheCardWithIt() {
        let wrapper = makeWrapper(presentation: nil, reducesMotion: true)
        let before = wrapper.shadowWrappingView.frame

        // Narrower, so the card is pushed in from the trailing edge.
        UIView.animate(withDuration: 0.3) {
            wrapper.frame = CGRect(x: 0, y: 0, width: 220, height: 800)
            wrapper.layoutIfNeeded()
        }

        XCTAssertNotEqual(wrapper.shadowWrappingView.frame, before)
        XCTAssertFalse(wrapper.shadowWrappingView.layer.animationKeys()?.isEmpty ?? true)
    }

    // MARK: Helpers

    /// A wrapper showing one tooltip step against `target`, placed at once as the first placement is.
    private func makeWrapper(
        presentation: StepPresentation?,
        target: CGRect? = nil,
        reducesMotion: Bool = false
    ) -> UPExperienceTooltipWrapper {
        let wrapper = UPExperienceTooltipWrapper()
        wrapper.isReduceMotionEnabled = { reducesMotion }
        wrapper.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        wrapper.configure(presentation: presentation, theme: ExperienceTheme())
        wrapper.cardView.setupView(
            step: TooltipFixture.step(id: 0, order: 0), style: TooltipStyle(theme: ExperienceTheme()),
            isRTL: false, stepIndex: 0, stepCount: 1)
        wrapper.layoutIfNeeded()
        wrapper.targetRect = target ?? self.target
        wrapper.layoutIfNeeded()
        return wrapper
    }

    /// Every layer value that glides: the card's frame, its clip, its shadow, and the cutout.
    private func glidedValues(of wrapper: UPExperienceTooltipWrapper) -> [(CALayer, String)] {
        let shadow = wrapper.shadowWrappingView.layer
        let clip = wrapper.contentWrapperView.layer
        return [(shadow, "position"), (shadow, "bounds"), (shadow, "shadowPath"),
                (clip, "position"), (clip, "bounds"), (keyholeLayer(of: wrapper), "path")]
    }

    private func keyholeLayer(of wrapper: UPExperienceTooltipWrapper) -> CAShapeLayer {
        wrapper.backdropView.layer.mask as? CAShapeLayer ?? CAShapeLayer()
    }

    private func glide(_ layer: CALayer, _ keyPath: String) -> CABasicAnimation? {
        layer.animation(forKey: CALayer.userpilotGlideKey(keyPath)) as? CABasicAnimation
    }

    private func controlPoints(of function: CAMediaTimingFunction?) -> [Float] {
        guard let function else { return [] }
        return (1...2).flatMap { index -> [Float] in
            var point: [Float] = [0, 0]
            function.getControlPoint(at: index, values: &point)
            return point
        }
    }

    /// Value equality for the layer values a glide carries (`NSValue`, `CGPath`).
    private func isEqual(_ lhs: Any?, _ rhs: Any?) -> Bool {
        (lhs as AnyObject?)?.isEqual(rhs) ?? (rhs == nil)
    }
}
