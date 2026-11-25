//
//  DebuggerPanelModelTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Checks what the debugger panel lists and when it follows the store.
//

import XCTest
@testable import Userpilot

final class DebuggerPanelModelTests: XCTestCase {

    func testEventTabs_followTheStoreOnlyWhileThePanelIsOpen() {
        let store = DebugEventStore()
        store.start()
        let model = makeModel(store: store)
        store.record(Event(type: .event("before open")))
        XCTAssertTrue(model.manualEvents.isEmpty)

        model.onShown()
        XCTAssertEqual(model.manualEvents.map(\.title), ["before open"])
        store.record(Event(type: .event("while open")))
        XCTAssertEqual(model.manualEvents.map(\.title), ["while open", "before open"])

        model.onHidden()
        store.record(Event(type: .event("after close")))
        XCTAssertEqual(model.manualEvents.map(\.title), ["while open", "before open"])
        XCTAssertEqual(store.events(for: .manual).count, 3)
    }

    func testSnapshotTabs_rebuildWhenSelectedOrWhenThePanelOpens() {
        let config = CountingSnapshotFactory(title: "SDK")
        let user = CountingSnapshotFactory(title: "User")
        let model = makeModel(store: DebugEventStore(), config: config, user: user)
        XCTAssertEqual(config.count, 1)
        XCTAssertEqual(model.configItems, [.header("SDK"), .row(key: "key", value: "value")])

        model.onShown()
        XCTAssertEqual(config.count, 2)
        model.select(.user)
        XCTAssertEqual(model.selectedTab, .user)
        XCTAssertEqual(user.count, 1)
        XCTAssertEqual(model.userItems.first, .header("User"))
        XCTAssertEqual(config.count, 2)
        model.onHidden()
    }

    func testContent_usesEachTabsRowsAndEmptyText() {
        let model = makeModel(store: DebugEventStore())

        XCTAssertEqual(
            model.content(for: .config),
            .properties(model.configItems, emptyText: DebuggerStrings.emptyEvents)
        )
        XCTAssertEqual(model.content(for: .user).emptyText, DebuggerStrings.emptyEvents)
        XCTAssertEqual(model.content(for: .flow).emptyText, DebuggerStrings.emptyFlows)
        for tab in [DebuggerPanelModel.Tab.manual, .autoCapture, .internalSDK] {
            XCTAssertEqual(model.content(for: tab), .events([]))
            XCTAssertTrue(model.content(for: tab).isEmpty)
            XCTAssertEqual(model.content(for: tab).emptyText, DebuggerStrings.emptyEvents)
        }
    }

    func testTabs_keepTheirOrderAndTitles() {
        XCTAssertEqual(
            DebuggerPanelModel.Tab.allCases.map(\.title),
            ["Config", "User", "Manual", "Auto", "SDK", "Flow"]
        )
    }

    private func makeModel(
        store: DebugEventStoring,
        config: DebugConfigSnapshotMaking = CountingSnapshotFactory(title: "SDK"),
        user: DebugUserSnapshotMaking = CountingSnapshotFactory(title: "User")
    ) -> DebuggerPanelModel {
        DebuggerPanelModel(eventStore: store, configFactory: config, userFactory: user)
    }
}

/// A one-section snapshot that counts how often it was built.
private final class CountingSnapshotFactory: DebugConfigSnapshotMaking, DebugUserSnapshotMaking {
    private let title: String
    private(set) var count = 0

    init(title: String) {
        self.title = title
    }

    func create() -> DebugSnapshot {
        count += 1
        return DebugSnapshot(sections: [DebugSection(title: title, rows: [DebugProperty(key: "key", value: "value")])])
    }
}
