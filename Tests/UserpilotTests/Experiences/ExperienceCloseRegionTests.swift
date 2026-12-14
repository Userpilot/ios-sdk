//
//  ExperienceCloseRegionTests.swift
//  Userpilot SDK
//

import SwiftUI
import XCTest
@testable import Userpilot

final class ExperienceCloseRegionTests: XCTestCase {
    private let owner = MockUserpilot.make(
        config: Userpilot.Config(token: "CLOSE-REGION").defaultInstance(false))
    private let wrapped = String(repeating: "Which part of your experience matters most? ", count: 3)

    func testWrappedQuestionGrowsTheFixedHeaderAndLeavesTheAnswerAtFullWidth() throws {
        for style in [UPExperienceHostingController.Style.dialog, .bottomSheet] {
            for type in [SurveyType.list, .step] {
                let short = try surveyRegions("Feedback", type: type, style: style)
                let long = try surveyRegions(wrapped, type: type, style: style)
                XCTAssertGreaterThan(long.header.height, short.header.height + 10)
                XCTAssertEqual(long.body.height, short.body.height, accuracy: 1)
                XCTAssertEqual(long.body.width, long.header.width, accuracy: 1)
                XCTAssertEqual(long.body.minY, long.header.maxY, accuracy: 1)
            }
        }
    }

    func testOversizedQuestionMovesIntoTheScrollViewAndLeavesTheAnswerReachable() throws {
        let ordinary = try surveyRegions("Feedback", type: .step, style: .dialog)
        let oversized = try surveyRegions(String(repeating: wrapped, count: 12), type: .step, style: .dialog)
        XCTAssertLessThanOrEqual(oversized.header.height, ordinary.header.height + 1)
        XCTAssertGreaterThan(oversized.viewport.height, 44)
        XCTAssertGreaterThan(oversized.body.height, oversized.viewport.height)
        XCTAssertEqual(oversized.viewport.minY, oversized.header.maxY, accuracy: 1)
    }

    func testThankYouAndNPSKeepTheirOwnDismissRowWhenTheTitleWraps() throws {
        for thankYou in [true, false] {
            let short = try completionOrNPSRegions("Feedback", thankYou: thankYou)
            let long = try completionOrNPSRegions(wrapped, thankYou: thankYou)
            XCTAssertGreaterThan(short.header.height, 20)
            XCTAssertEqual(long.header.height, short.header.height, accuracy: 1)
            XCTAssertGreaterThan(long.body.height, short.body.height + 10)
            XCTAssertEqual(long.body.minY, long.header.maxY, accuracy: 1)
        }
    }

    private func surveyRegions(_ title: String, type: SurveyType,
                               style: UPExperienceHostingController.Style) throws -> Regions {
        let survey = try MockContentFactory.makeSurvey(type: type, modules: [
            ["id": 1, "type": "open_text", "question": title, "is_required": false]
        ])
        owner.experiencesPublisher.onGetActiveMobileContent = { .survey(content: survey) }
        owner.themeHandler.onMergeSurveyThemes = { _, theme in theme ?? MockContentFactory.makeSurveyTheme() }
        return try regions(.survey(SurveyViewModel(container: owner.container)), style: style)
    }

    private func completionOrNPSRegions(_ title: String, thankYou: Bool) throws -> Regions {
        if thankYou {
            let survey = try MockContentFactory.makeSurvey(type: .step, modules: [
                ["id": 1, "type": "completed", "question": title, "is_required": false]
            ])
            return try regions(.thankYou(survey, MockContentFactory.makeSurveyTheme()), style: .dialog)
        }
        var payload = MockContentFactory.makeNPSContentPayload()
        var nps = try XCTUnwrap(payload["nps"] as? [String: Any])
        var content = try XCTUnwrap(nps["content"] as? [String: Any])
        var survey = try XCTUnwrap(content["survey"] as? [String: Any])
        survey["question"] = title
        content["survey"] = survey
        nps["content"] = content
        payload["nps"] = nps
        let decoded = try XCTUnwrap(payload.toJSONString()?.toNPSContent()?.npsContent)
        owner.experiencesPublisher.onGetActiveMobileContent = { .nps(content: decoded) }
        return try regions(.nps(NPSViewModel(container: owner.container)), style: .dialog)
    }

    private struct Regions {
        let header: CGRect
        let body: CGRect
        let viewport: CGRect
    }

    private func regions(_ content: ExperienceRenderState.Content,
                         style: UPExperienceHostingController.Style) throws -> Regions {
        let host = UPExperienceHostingController(state: ExperienceRenderState(content), style: style)
        let container = UIViewController()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = container
        window.isHidden = false
        defer { window.isHidden = true }
        container.addChild(host)
        container.view.addSubview(host.view)
        host.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        host.didMove(toParent: container)
        window.layoutIfNeeded()
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        let roots = host.children.compactMap { $0 as? UIHostingController<UPExperienceRootView> }
        let header = try XCTUnwrap(roots.first { $0.rootView.region == .header }?.view)
        let body = try XCTUnwrap(host.contentController?.view)
        let viewport = try XCTUnwrap(body.superview as? UIScrollView)
        return Regions(header: header.convert(header.bounds, to: host.view),
                       body: body.convert(body.bounds, to: host.view),
                       viewport: viewport.convert(viewport.bounds, to: host.view))
    }
}
