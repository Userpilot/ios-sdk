//
//  UPExperienceCarouselControllerTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The pager hands back the same controller for a page each time, so a page swiped back to keeps its scroll position.
//

import UIKit
import XCTest

@testable import Userpilot

final class UPExperienceCarouselControllerTests: XCTestCase {
    private var userpilot: MockUserpilot!

    override func setUp() {
        super.setUp()
        userpilot = MockUserpilot.make(
            config: Userpilot.Config(token: "CAROUSEL-\(UUID().uuidString)").defaultInstance(false))
        userpilot.themeHandler.onMergeExperienceThemes = { _, _, _ in
            ThemeData(carousel: ExperienceTheme(), slideOut: ExperienceTheme(), survey: nil)
        }
    }

    override func tearDown() {
        userpilot = nil
        super.tearDown()
    }

    func testAPageSwipedBackTo_isTheSameController() throws {
        let pager = try startedPager(stepCount: 3)
        let first = try XCTUnwrap(pager.viewControllers?.first)

        let second = try XCTUnwrap(pager.pageViewController(pager, viewControllerAfter: first))
        let back = pager.pageViewController(pager, viewControllerBefore: second)

        XCTAssertTrue(back === first)
    }

    func testEachPage_isBuiltOnce() throws {
        let pager = try startedPager(stepCount: 3)
        let first = try XCTUnwrap(pager.viewControllers?.first)

        let second = pager.pageViewController(pager, viewControllerAfter: first)

        XCTAssertNotNil(second)
        XCTAssertTrue(second === pager.pageViewController(pager, viewControllerAfter: first))
        XCTAssertFalse(second === first)
    }

    /// A started three-step standalone carousel's pager, its view loaded on the first page.
    private func startedPager(stepCount: Int) throws -> UPExperienceCarouselController {
        let steps = (0..<stepCount).map {
            Step(id: 301 + $0, order: $0, sections: [], buttonAction: ButtonAction(buttonAction: "next", deepLink: nil),
                 mobileTheme: ExperienceTheme())
        }
        let content = FlowContent(
            id: 88, type: .carousel, steps: steps,
            mobileTheme: ContentMobileTheme(id: 1, themeData: ExperienceTheme()),
            screens: [], screenType: .all, localeCode: "en")
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .flow(content: content) }
        let model = ExperienceViewModel(container: userpilot.container)
        let state = ExperienceRenderState(.flow(model))
        state.start()
        let pager = UPExperienceCarouselController(state: state, model: model)
        pager.loadViewIfNeeded()
        XCTAssertEqual(model.flowContent?.steps.count, stepCount)
        return pager
    }
}
