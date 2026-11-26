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
            .properties(statusItems() + model.configItems, emptyText: DebuggerStrings.emptyEvents)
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

    func testTabTraits_markOnlyTheSelectedTab() {
        XCTAssertEqual(DebuggerPanel.tabTraits(isSelected: true), .isSelected)
        XCTAssertEqual(DebuggerPanel.tabTraits(isSelected: false), [])
    }

    func testConfig_startsWithTheStatusSectionReadAgainWithTheSnapshot() {
        let reader = StubStatusReader()
        let model = makeModel(store: DebugEventStore(), reader: reader)
        XCTAssertEqual(Array(configItems(model).prefix(4)), statusItems())

        reader.schemeRegistered = false
        model.select(.user)
        model.select(.config)

        XCTAssertEqual(Array(configItems(model).prefix(4)), statusItems(schemeRegistered: false))
    }

    func testConnection_refreshesEverySecondOnlyWhileThePanelIsOpen() {
        let reader = StubStatusReader()
        let scheduler = ManualScheduler()
        let model = makeModel(store: DebugEventStore(), reader: reader, scheduler: scheduler)
        model.onShown()
        XCTAssertEqual(scheduler.delays, [1])

        reader.connection = .connecting
        XCTAssertEqual(configItems(model)[1], .row(key: "Connection", value: "Connected"))
        scheduler.fireNext()
        XCTAssertEqual(configItems(model)[1], .row(key: "Connection", value: "Connecting"))
        XCTAssertEqual(scheduler.delays, [1, 1])

        model.onHidden()
        reader.connection = .disconnected
        scheduler.fireNext()
        XCTAssertEqual(configItems(model)[1], .row(key: "Connection", value: "Connecting"))
        XCTAssertEqual(scheduler.delays, [1, 1])
    }

    func testDeepLinkRow_followsTheTestOnlyWhileThePanelIsOpen() {
        let reader = StubStatusReader()
        let model = makeModel(store: DebugEventStore(), reader: reader)
        model.onShown()

        reader.changeCheck(to: .testing)
        XCTAssertEqual(configItems(model)[3], .row(key: "Deep link", value: "Testing…"))
        reader.changeCheck(to: .failed)
        XCTAssertEqual(Array(configItems(model).prefix(4)), statusItems(deepLink: .failed))

        model.onHidden()
        XCTAssertNil(reader.onDeepLinkCheckChange)
    }

    func testPerform_startsTheTestAndOpensTheGuide() {
        let reader = StubStatusReader()
        let opener = RecordingURLOpener()
        let model = makeModel(store: DebugEventStore(), reader: reader, opener: opener)

        model.perform(.testDeepLink)
        XCTAssertEqual(reader.startCount, 1)
        XCTAssertTrue(opener.urls.isEmpty)

        model.perform(.openSchemeGuide)
        XCTAssertEqual(opener.urls, [DebugStatus.schemeGuideURL])
    }

    private func makeModel(
        store: DebugEventStoring,
        config: DebugConfigSnapshotMaking = CountingSnapshotFactory(title: "SDK"),
        user: DebugUserSnapshotMaking = CountingSnapshotFactory(title: "User"),
        reader: DebugStatusReading = StubStatusReader(),
        opener: URLOpening = RecordingURLOpener(),
        scheduler: ManualScheduler = ManualScheduler()
    ) -> DebuggerPanelModel {
        DebuggerPanelModel(
            eventStore: store,
            configFactory: config,
            userFactory: user,
            statusReader: reader,
            urlOpener: opener,
            schedule: scheduler.schedule
        )
    }

    private func configItems(_ model: DebuggerPanelModel) -> [DebugListItem] {
        guard case let .properties(items, _) = model.content(for: .config) else { return [] }
        return items
    }

    private func statusItems(
        schemeRegistered: Bool = true,
        deepLink: DebugDeepLinkCheckState = .notRun
    ) -> [DebugListItem] {
        DebugStatus(
            connection: .connected,
            scheme: "userpilot-nx-1",
            schemeRegistered: schemeRegistered,
            deepLink: deepLink
        ).toListItems()
    }
}

/// Live status values a test sets; `changeCheck(to:)` reports a new deep-link state as the reader does.
private final class StubStatusReader: DebugStatusReading {
    let scheme = "userpilot-nx-1"
    var connection = DebugConnectionState.connected
    var schemeRegistered = true
    private(set) var deepLinkCheck = DebugDeepLinkCheckState.notRun
    var onDeepLinkCheckChange: (() -> Void)?
    private(set) var startCount = 0

    func isSchemeRegistered() -> Bool { schemeRegistered }
    func startDeepLinkCheck() { startCount += 1 }
    func receiveDeepLinkCheck(_ nonce: String) {}

    func changeCheck(to state: DebugDeepLinkCheckState) {
        deepLinkCheck = state
        onDeepLinkCheckChange?()
    }
}

/// Holds scheduled work until the test fires it.
private final class ManualScheduler {
    private(set) var delays: [TimeInterval] = []
    private var pending: [() -> Void] = []

    func schedule(_ delay: TimeInterval, _ work: @escaping () -> Void) {
        delays.append(delay)
        pending.append(work)
    }

    func fireNext() {
        guard !pending.isEmpty else { return }
        pending.removeFirst()()
    }
}

private final class RecordingURLOpener: URLOpening {
    private(set) var urls: [URL?] = []

    func open(_ url: URL) { urls.append(url) }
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
