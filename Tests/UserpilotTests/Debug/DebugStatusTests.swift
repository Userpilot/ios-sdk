//
//  DebugStatusTests.swift
//  Userpilot SDK
//
//  The Status section's rows: what each state reads as and which buttons it offers.
//

import XCTest
@testable import Userpilot

final class DebugStatusTests: XCTestCase {

    func testListItems_forStatus_listConnectionSchemeAndDeepLinkUnderAStatusHeader() {
        XCTAssertEqual(status().toListItems(), [
            .header("Status"),
            .row(key: "Connection", value: "Connected"),
            .row(key: "URL scheme", value: "Registered: userpilot-nx-1"),
            .row(key: "Deep link", value: "Not tested", actions: [.testDeepLink])
        ])
    }

    func testListItems_forEachConnectionState_readItsLabel() {
        XCTAssertEqual(connectionValue(.connected), "Connected")
        XCTAssertEqual(connectionValue(.connecting), "Connecting")
        XCTAssertEqual(connectionValue(.disconnected), "Disconnected")
    }

    func testListItems_forMissingScheme_nameItAndLinkToTheGuide() {
        XCTAssertEqual(
            status(schemeRegistered: false).toListItems()[2],
            .row(
                key: "URL scheme",
                value: "Not registered: no URL type in this app opens userpilot-nx-1 links",
                actions: [.openSchemeGuide]
            )
        )
        XCTAssertEqual(
            DebugStatus.schemeGuideURL?.absoluteString,
            "https://docs.userpilot.com/developer/installation/mobile/ios/custom_scheme"
        )
    }

    func testListItems_forDeepLinkRow_offerTestExceptWhileTestingAndTheGuideAfterAFailure() {
        XCTAssertEqual(deepLinkRow(.notRun), .row(key: "Deep link", value: "Not tested", actions: [.testDeepLink]))
        XCTAssertEqual(deepLinkRow(.testing), .row(key: "Deep link", value: "Testing…"))
        XCTAssertEqual(
            deepLinkRow(.passed),
            .row(key: "Deep link", value: "Passed: the app passes Userpilot links to the SDK", actions: [.testDeepLink])
        )
        XCTAssertEqual(
            deepLinkRow(.failed),
            .row(
                key: "Deep link",
                value: "Failed: the app doesn't pass Userpilot links to the SDK",
                actions: [.testDeepLink, .openSchemeGuide]
            )
        )
    }

    func testActions_haveTheirTitles() {
        XCTAssertEqual(DebugStatusAction.testDeepLink.title, "Test")
        XCTAssertEqual(DebugStatusAction.openSchemeGuide.title, "Open guide")
    }

    private func status(
        connection: DebugConnectionState = .connected,
        schemeRegistered: Bool = true,
        deepLink: DebugDeepLinkCheckState = .notRun
    ) -> DebugStatus {
        DebugStatus(
            connection: connection, scheme: "userpilot-nx-1", schemeRegistered: schemeRegistered, deepLink: deepLink
        )
    }

    private func connectionValue(_ connection: DebugConnectionState) -> String? {
        guard case let .row(_, value, _) = status(connection: connection).toListItems()[1] else { return nil }
        return value
    }

    private func deepLinkRow(_ state: DebugDeepLinkCheckState) -> DebugListItem {
        status(deepLink: state).toListItems()[3]
    }
}
