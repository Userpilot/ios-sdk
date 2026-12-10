//
//  FlowStepProgressTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Flow progress is numbered across the whole Flow and hidden for a one-step Flow.
//

import XCTest
@testable import Userpilot

final class FlowStepProgressTests: XCTestCase {

    private var userpilot: MockUserpilot!

    override func setUp() {
        super.setUp()
        userpilot = MockUserpilot.make(
            config: Userpilot.Config(token: "FLOW-PROGRESS-\(UUID().uuidString)").defaultInstance(false)
        )
    }

    override func tearDown() {
        userpilot = nil
        super.tearDown()
    }

    func testAFlowSlideOutStepWithABarTheme_showsFooterDotsNumberedAcrossTheFlow() throws {
        let state = startedState(style: .bar, isFlowStep: true, stepsCount: 3)

        XCTAssertNil(state.topProgress)
        XCTAssertTrue(state.currentStyle.dots)
        XCTAssertFalse(state.currentStyle.counter)
        let footer = try XCTUnwrap(footerProgress(state))
        XCTAssertEqual(footer.count, 3)
        XCTAssertEqual(footer.current, 1)
    }

    func testAFlowStepWithACounterTheme_drawsTheCounter_notABar() {
        let state = startedState(style: .counter, isFlowStep: true, stepsCount: 3)

        XCTAssertNil(state.topProgress)
        XCTAssertTrue(state.currentStyle.counter)
        XCTAssertFalse(state.currentStyle.dots)
    }

    func testAOneStepFlow_hidesProgress() {
        let state = startedState(style: .bar, isFlowStep: true, stepsCount: 1)

        XCTAssertNil(state.topProgress)
        XCTAssertNil(footerProgress(state))
    }

    func testStandaloneContent_keepsItsDots() {
        let state = startedState(style: .bar, isFlowStep: false, stepsCount: 3)

        XCTAssertNil(state.topProgress)
        XCTAssertTrue(state.currentStyle.dots)
        XCTAssertFalse(state.currentStyle.counter)
    }

    // MARK: - Helpers

    private func footerProgress(_ state: ExperienceRenderState) -> (count: Int, current: Int)? {
        guard case let .flow(model) = state.content else { return nil }
        return UPExperienceFlow(state: state, model: model, width: 240, region: .footer).footerProgress
    }

    /// A started slideout render state: step 301 at position 2 of a `stepsCount`-step Flow, or standalone, whose
    /// theme enables progress in `style`.
    private func startedState(
        style: ProgressStyleType, isFlowStep: Bool, stepsCount: Int
    ) -> ExperienceRenderState {
        var theme = ExperienceTheme()
        var progress = ProgressStyle(color: nil, colorType: nil, enabled: true, type: nil)
        progress.style = style
        theme.progress = progress
        let step = Step(
            id: 301, order: 0, sections: [], buttonAction: nil, mobileTheme: theme,
            position: isFlowStep ? min(2, stepsCount) : nil
        )
        let content = FlowContent(
            id: 88, type: .slideout, steps: [step],
            mobileTheme: ContentMobileTheme(id: 1, themeData: theme),
            screens: [], screenType: .all, localeCode: "en", stepsCount: isFlowStep ? stepsCount : nil
        )
        let segment = FlowSegment(
            flowId: 88, stepType: .slideout, stepsCount: stepsCount, screen: "Home", run: FlowRun()
        )
        userpilot.experiencesPublisher.onGetActiveMobileContent = {
            isFlowStep ? .flow(content: content, segment: segment) : .flow(content: content)
        }
        userpilot.themeHandler.onMergeExperienceThemes = { _, _, _ in
            ThemeData(carousel: theme, slideOut: theme, survey: nil)
        }
        let state = ExperienceRenderState(.flow(ExperienceViewModel(container: userpilot.container)))
        state.start()
        return state
    }
}
