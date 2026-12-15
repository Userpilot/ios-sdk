import XCTest
@testable import Userpilot

final class FlowCTAClickEventTests: XCTestCase {
    private func content(locale: String = "default") throws -> FlowContent {
        let json = """
        {"id":912,"type":"carousel","theme_data":{"id":1},"screens":[],"screen_type":"all",
         "locale_code":"\(locale)","steps":[{"id":3301,"order":0,"sections":[
            {"lines":[{"type":"button"},{"type":"heading","content":[
                {"text":"One","marks":[{"type":"link","attrs":{"href":"https://a","cta_id":"k3Fp9"}}]},
                {"text":"B","marks":[{"type":"bold"},{"type":"link","attrs":{"href":"https://a","cta_id":"k3Fp9"}}]},
                {"text":"Two","marks":[{"type":"link","attrs":{"href":"https://a"}}]},
                {"text":" and "},{"text":"Three","marks":[{"type":"link","attrs":{"href":"https://a"}}]}
            ]}]},
            {"lines":[{"type":"paragraph","content":[
                {"text":"Four","marks":[{"type":"link","attrs":{"href":"https://a"}}]}
            ]},{"type":"button"}]}
        ]}]}
        """
        return try JSONDecoder().decode(FlowContent.self, from: Data(json.utf8))
    }

    func testButtonCountsAllAuthoredButtonsAndSendsOnlyTheContractFields() throws {
        let flow = try content()
        let event = try XCTUnwrap(FlowCTAClickEvent(.button, content: flow, step: flow.steps[0]))
        XCTAssertEqual(event.eventName, "clicked_mobile_content_cta")
        XCTAssertTrue(event.isOfflineEligible)
        XCTAssertFalse(event.isEventForCloseExperience())
        XCTAssertFalse(event.isSeenContentEvent())
        XCTAssertEqual(event.eventPayload.count, 4)
        XCTAssertEqual(event.eventPayload["mobile_content_id"] as? Int, 912)
        XCTAssertEqual(event.eventPayload["step_id"] as? Int, 3301)
        XCTAssertEqual(event.eventPayload["section_type"] as? String, "button")
        XCTAssertEqual(event.eventPayload["element_id"] as? String, "nth-2")
    }

    func testLinksCountRunsAcrossSectionsAndUseFallbackOnlyForDefaultLocale() throws {
        let flow = try content()
        let step = flow.steps[0]
        let links = step.sections[0].lines[1].linkCTAs
        XCTAssertEqual(links[0], links[1])
        XCTAssertEqual(links[2]?.position, 2)
        XCTAssertEqual(links[4]?.position, 3)
        let last = try XCTUnwrap(step.sections[1].lines[0].linkCTAs[0])
        let click = try XCTUnwrap(FlowCTAClickEvent(.link(last), content: flow, step: step))
        XCTAssertEqual(click.eventPayload["section_type"] as? String, "link")
        XCTAssertEqual(click.eventPayload["element_id"] as? String, "nth-4")

        let translated = try content(locale: "fr")
        XCTAssertNil(FlowCTAClickEvent(.link(last), content: translated, step: translated.steps[0]))
        let stamped = try XCTUnwrap(links[0])
        let event = FlowCTAClickEvent(.link(stamped), content: translated, step: translated.steps[0])
        XCTAssertEqual(event?.eventPayload["element_id"] as? String, "k3Fp9")
    }
}
