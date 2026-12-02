//
//  FlowRendererEventOrderTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 19/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The modal and slideout renderer (`ExperienceRenderState`) reports a tap's outcome before its
//  dismiss animation, and a second tap during that animation reports nothing. A manual close from
//  outside reports like the close button; an SDK close reports nothing.
//

import XCTest
@testable import Userpilot

final class FlowRendererEventOrderTests: XCTestCase {

    private static let next = ButtonAction(buttonAction: "next", deepLink: nil)
    private static let link = ButtonAction(buttonAction: "link", deepLink: "shop://carts")

    private var userpilot: MockUserpilot!
    private var calls: [String] = []

    override func setUp() {
        super.setUp()
        userpilot = MockUserpilot.make(
            config: Userpilot.Config(token: "FLOW-ORDER-\(UUID().uuidString)").defaultInstance(false)
        )
        let publisher = userpilot.experiencesPublisher
        publisher.onPublishFlowStepOutcome = { [weak self] in self?.calls += $0.events.map(\.eventName) }
        publisher.onPublishInternalSDKEvent = { [weak self] in self?.calls.append($0.eventName) }
        publisher.onSetCompletionDeepLink = { [weak self] in self?.calls.append("link \($0.absoluteString)") }
        publisher.onExperienceDidFinishDismissing = { [weak self] in self?.calls.append("dismissal completed") }
    }

    override func tearDown() {
        userpilot = nil
        calls = []
        super.tearDown()
    }

    func testAFlowSlideOutStep_reportsItsCloseAtTheTap_once() {
        let sut = renderState(type: .slideout, isFlowStep: true)

        sut.userClose()
        sut.userClose()

        XCTAssertEqual(calls, ["dismissed_mobile_content"])
    }

    func testAFlowSlideOutStep_reportsItsActionAtTheTap() {
        let sut = renderState(type: .slideout, isFlowStep: true, action: Self.next)

        sut.flowAction()

        XCTAssertEqual(calls, ["completed_mobile_content_step"])
    }

    /// Standalone content has no Flow run to latch a second tap, and records its deep link before dismissing.
    func testAStandaloneSlideOut_recordsItsDeepLinkAtTheTap_andIgnoresASecondTap() {
        let sut = renderState(type: .slideout, isFlowStep: false)

        sut.flowAction()
        sut.flowAction()
        sut.userClose()

        XCTAssertEqual(calls, ["link shop://carts", "completed_mobile_content_step", "complete_mobile_content"])
    }

    /// The host app's `endExperience()` closes with `manualClose`, which ends the step as its close button
    /// does, for a Flow step and for standalone content alike.
    func testAManualClose_reportsTheSlideOutsDismissal_once_andLatchesALaterTap() {
        for isFlowStep in [true, false] {
            calls = []
            let sut = renderState(type: .slideout, isFlowStep: isFlowStep)

            sut.cancel(manualClose: true)
            sut.userClose()
            sut.cancel(manualClose: true)

            XCTAssertEqual(calls, ["dismissed_mobile_content"], "Flow step: \(isFlowStep)")
        }
    }

    func testAnSDKClose_dismissesASlideOutSilently() {
        for isFlowStep in [true, false] {
            calls = []
            let sut = renderState(type: .slideout, isFlowStep: isFlowStep)

            sut.cancel(manualClose: false)

            XCTAssertEqual(calls, [], "Flow step: \(isFlowStep)")
        }
    }

    func testAFlowCarouselStep_reportsItsActionAtTheTap() {
        let sut = renderState(type: .carousel, isFlowStep: true, action: Self.next)

        sut.flowAction()

        XCTAssertEqual(calls.first, "completed_mobile_content_step")
    }

    /// A dismissal that completes at once shows up as "dismissal completed".
    func testAStandaloneCarousel_recordsItsLastStepsDeepLinkAtTheTap_andIgnoresASecondTap() {
        let sut = renderState(type: .carousel, isFlowStep: false, completesDismissal: true)

        sut.flowAction()
        sut.flowAction()
        sut.userClose()

        XCTAssertEqual(calls, [
            "link shop://carts", "completed_mobile_content_step", "complete_mobile_content", "dismissal completed"
        ])
    }

    func testAManualClose_reportsTheCarouselsDismissal_once_andLatchesALaterTap() {
        for isFlowStep in [true, false] {
            calls = []
            let sut = renderState(type: .carousel, isFlowStep: isFlowStep, completesDismissal: true)

            sut.cancel(manualClose: true)
            sut.userClose()
            sut.flowAction()
            sut.cancel(manualClose: true)

            XCTAssertEqual(reported, ["dismissed_mobile_content"], "Flow step: \(isFlowStep)")
        }
    }

    func testALateActionTap_onAClosingCarousel_doesNotPageForward() {
        let sut = renderState(type: .carousel, isFlowStep: false, stepCount: 2, completesDismissal: true)

        sut.userClose()
        sut.flowAction()

        guard case .flow(let model) = sut.content else { return XCTFail("Expected flow content") }
        XCTAssertEqual(model.currentStep, 0)
        XCTAssertEqual(calls, ["dismissed_mobile_content", "dismissal completed"])
    }

    /// A second tap on the action the user saw on page 0 lands after page 1 is current: it is ignored, so the
    /// carousel doesn't page twice.
    func testAnActionTapForAPageNoLongerCurrent_isIgnored() {
        let sut = renderState(type: .carousel, isFlowStep: false, stepCount: 3, action: Self.next)

        sut.flowAction(expectedStep: 0)
        sut.flowAction(expectedStep: 0)

        guard case .flow(let model) = sut.content else { return XCTFail("Expected flow content") }
        XCTAssertEqual(model.currentStep, 1)
    }

    func testAnSDKClose_dismissesTheCarouselSilently() {
        for isFlowStep in [true, false] {
            calls = []
            let sut = renderState(type: .carousel, isFlowStep: isFlowStep, completesDismissal: true)

            sut.cancel(manualClose: false)

            XCTAssertEqual(reported, [], "Flow step: \(isFlowStep)")
        }
    }

    // MARK: - Helpers

    /// What the renderer reported, without the dismissal completions.
    private var reported: [String] { calls.filter { $0 != "dismissal completed" } }

    /// A started render state for one ViewModel. With `completesDismissal`, each close finishes at once, as an
    /// unpresented renderer would; otherwise the dismiss animation never completes.
    private func renderState(
        type: ContentType, isFlowStep: Bool, stepCount: Int = 1, action: ButtonAction = link,
        completesDismissal: Bool = false
    ) -> ExperienceRenderState {
        let sut = ExperienceRenderState(.flow(viewModel(type: type, isFlowStep: isFlowStep, stepCount: stepCount,
                                                       action: action)))
        if completesDismissal { sut.dismiss = { $0() } }
        sut.start()
        return sut
    }

    /// A one-step renderer: step 301 at position 2 of Flow 88 (`steps_count` 3), or standalone content, which
    /// may hold `stepCount` steps from 301 on.
    private func viewModel(
        type: ContentType, isFlowStep: Bool, stepCount: Int = 1, action: ButtonAction = link
    ) -> ExperienceViewModel {
        let steps = (0..<stepCount).map {
            Step(
                id: 301 + $0, order: $0, sections: [], buttonAction: action, mobileTheme: ExperienceTheme(),
                position: isFlowStep ? 2 : nil
            )
        }
        let content = FlowContent(
            id: 88, type: type, steps: steps,
            mobileTheme: ContentMobileTheme(id: 1, themeData: ExperienceTheme()),
            screens: [], screenType: .all, localeCode: "en", stepsCount: isFlowStep ? 3 : nil
        )
        let segment = FlowSegment(flowId: 88, stepType: .modal, stepsCount: 3, screen: "Home", run: FlowRun())
        userpilot.experiencesPublisher.onGetActiveMobileContent = {
            isFlowStep ? .flow(content: content, segment: segment) : .flow(content: content)
        }
        userpilot.themeHandler.onMergeExperienceThemes = { _, _, _ in
            ThemeData(carousel: ExperienceTheme(), slideOut: ExperienceTheme(), survey: nil)
        }
        return ExperienceViewModel(container: userpilot.container)
    }
}
