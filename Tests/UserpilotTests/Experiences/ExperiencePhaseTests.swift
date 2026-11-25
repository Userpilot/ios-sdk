//
//  ExperiencePhaseTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

final class ExperiencePhaseTests: XCTestCase {

    private struct Move {
        let from: ExperiencePhase
        let event: ExperiencePhase.Event
        let next: ExperiencePhase

        init(_ from: ExperiencePhase, _ event: ExperiencePhase.Event, _ next: ExperiencePhase) {
            self.from = from
            self.event = event
            self.next = next
        }
    }

    private static let appTheme = ThemeKey.title("App")
    private static let ownTheme = ThemeKey.id(7)

    /// Every legal move, one per publisher code path.
    private static let legalMoves: [Move] = [
        // `prepare`: a new experience needs its theme, or an app theme failed and its own theme is next.
        Move(.experience, .themeRequested(ownTheme), .theme(ownTheme)),
        Move(.theme(appTheme), .themeRequested(ownTheme), .theme(ownTheme)),
        // `schedule`: content and theme ready, a preview's host back, a thank-you or a Flow's next segment.
        Move(.experience, .delayStarted, .delay),
        Move(.theme(ownTheme), .delayStarted, .delay),
        Move(.waitingForHost, .delayStarted, .delay),
        Move(.visible, .delayStarted, .delay),
        // `enqueuePresentation`: the delay's action hands the renderer to main.
        Move(.delay, .presentationStarted, .visible),
        // `waitForPresentationHost`: a preview found no free host.
        Move(.visible, .hostUnavailable, .waitingForHost),
        // `closeCurrent`: the publisher closes the visible renderer.
        Move(.visible, .dismissalStarted, .dismissing)
    ]

    private static let phases: [ExperiencePhase] = [
        .experience, .theme(appTheme), .delay, .waitingForHost, .visible, .dismissing
    ]

    private static let events: [ExperiencePhase.Event] = [
        .themeRequested(ownTheme), .delayStarted, .presentationStarted, .hostUnavailable, .dismissalStarted
    ]

    func testLegalMoves_reachTheirNextPhase() {
        for move in Self.legalMoves {
            XCTAssertEqual(move.from.transition(on: move.event), move.next, "\(move.from.name) + \(move.event.name)")
        }
    }

    func testIllegalMoves_returnNil() {
        let illegal: [(ExperiencePhase, ExperiencePhase.Event)] = [
            (.experience, .presentationStarted),
            (.experience, .dismissalStarted),
            (.theme(Self.appTheme), .hostUnavailable),
            (.delay, .delayStarted),
            (.delay, .themeRequested(Self.ownTheme)),
            (.delay, .dismissalStarted),
            (.waitingForHost, .presentationStarted),
            (.visible, .themeRequested(Self.ownTheme)),
            (.visible, .presentationStarted),
            (.dismissing, .delayStarted),
            (.dismissing, .dismissalStarted)
        ]
        for (phase, event) in illegal {
            XCTAssertNil(phase.transition(on: event), "\(phase.name) + \(event.name)")
        }
    }

    func testEveryOtherMove_isIllegal() {
        for phase in Self.phases {
            for event in Self.events where !Self.legalMoves.contains(where: { $0.from.name == phase.name &&
                                                                             $0.event.name == event.name }) {
                XCTAssertNil(phase.transition(on: event), "\(phase.name) + \(event.name)")
            }
        }
    }

    func testDismissing_acceptsNoMove() {
        for event in Self.events {
            XCTAssertNil(ExperiencePhase.dismissing.transition(on: event), event.name)
        }
    }
}
