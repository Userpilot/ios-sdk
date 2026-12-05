//
//  ExperiencesPublisherTests+ScreenComponent.swift
//  Userpilot SDK
//
//  Created by Userpilot on 05/12/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Verifies that wrapper routes sharing a title are told apart by their registered component.
//

import XCTest
@testable import Userpilot

extension ExperiencesPublisherTests {

    func testAnotherComponentWithTheSameTitleCancelsCurrentContent() {
        publisher.updateScreen(Event(screenTitle: "Home", source: "auto", screenComponent: "HomePage"))
        receiveScreen(MockContentFactory.makeFlowContentPayload())
        XCTAssertTrue(displayDelay.hasAction)

        publisher.updateScreen(Event(screenTitle: "Home", source: "auto", screenComponent: "HomePage"))
        publisher.mockWaitForQueue()
        XCTAssertTrue(displayDelay.hasAction)

        publisher.updateScreen(Event(screenTitle: "Home", source: "auto", screenComponent: "SettingsPage"))
        publisher.mockWaitForQueue()
        XCTAssertFalse(displayDelay.hasAction)
    }

    func testAComponentReplyIsAcceptedOnlyForTheCurrentComponent() {
        publisher.updateScreen(Event(screenTitle: "/", source: "auto", screenComponent: "HomePage"))
        publisher.mockWaitForQueue()
        let reply = Message(payload: MockContentFactory.makeFlowContentPayload())
        func screenPayload(component: String) -> [String: Any] {
            [Constants.Analytics.screenTitleProperty: "/",
             Constants.Analytics.metaDataProperty: [Constants.AutoCapture.screenComponent: component]]
        }

        publisher.onSocketEventSent(Constants.Event.screenEvent, screenPayload(component: "LoginPage"), reply, true)
        publisher.mockWaitForQueue()
        XCTAssertFalse(displayDelay.hasAction)

        publisher.onSocketEventSent(Constants.Event.screenEvent, screenPayload(component: "HomePage"), reply, true)
        publisher.mockWaitForQueue()
        XCTAssertTrue(displayDelay.hasAction)
    }
}
