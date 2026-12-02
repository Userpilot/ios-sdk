//
//  DebuggerPanelModel.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  What the debugger panel shows: the selected tab, each tab's rows and the copied toast.
//

import UIKit

/// What the debugger panel shows. Event tabs follow the store only while the panel is open; Config, User and Flow
/// rebuild their snapshots when the panel opens or the tab is selected. Config starts with the Status section
/// (`DebugStatus`): while the panel is open its connection refreshes every second and its deep-link test follows
/// the status reader. Main thread only.
internal final class DebuggerPanelModel: ObservableObject {

    // MARK: Nested Types

    enum Tab: Int, CaseIterable {
        case config, user, manual, autoCapture, internalSDK, flow

        var title: String {
            switch self {
            case .config: return DebuggerStrings.tabConfig
            case .user: return DebuggerStrings.tabUser
            case .manual: return DebuggerStrings.tabManual
            case .autoCapture: return DebuggerStrings.tabAuto
            case .internalSDK: return DebuggerStrings.tabInternal
            case .flow: return DebuggerStrings.tabFlow
            }
        }
    }

    private enum Constants {
        /// How long "Copied" stays before it fades.
        static let copiedVisibleDuration: TimeInterval = 1.2
        /// How often the Status section's connection is read while the panel is open.
        static let statusRefreshInterval: TimeInterval = 1
    }

    // MARK: Properties

    @Published private(set) var selectedTab = Tab.config
    /// Read with the Config snapshot; the first read is in init, where Config is the selected tab.
    @Published private(set) var status: DebugStatus?
    @Published private(set) var configItems: [DebugListItem] = []
    @Published private(set) var userItems: [DebugListItem] = []
    @Published private(set) var flowItems: [DebugListItem] = []
    @Published private(set) var manualEvents: [DebugEvent] = []
    @Published private(set) var autoEvents: [DebugEvent] = []
    @Published private(set) var internalEvents: [DebugEvent] = []
    /// `true` while the "Copied" toast shows.
    @Published private(set) var showsCopied = false

    private let eventStore: DebugEventStoring
    private let configFactory: DebugConfigSnapshotMaking
    private let userFactory: DebugUserSnapshotMaking
    private let statusReader: DebugStatusReading
    private let urlOpener: URLOpening
    private let schedule: DebugScheduling
    private var observerIds: [UUID] = []
    private var statusRefreshGeneration = 0
    private var copyCount = 0

    // MARK: Initialization

    init(
        eventStore: DebugEventStoring,
        configFactory: DebugConfigSnapshotMaking,
        userFactory: DebugUserSnapshotMaking,
        statusReader: DebugStatusReading,
        urlOpener: URLOpening = UIApplication.shared,
        schedule: @escaping DebugScheduling = DebugScheduler.main
    ) {
        self.eventStore = eventStore
        self.configFactory = configFactory
        self.userFactory = userFactory
        self.statusReader = statusReader
        self.urlOpener = urlOpener
        self.schedule = schedule
        refreshStaticTab()
    }

    deinit {
        observerIds.forEach { eventStore.removeObserver($0) }
    }

    // MARK: Panel

    /// The rows of `tab`, or the text shown when it has none.
    func content(for tab: Tab) -> DebuggerList.Content {
        switch tab {
        case .config:
            return .properties((status?.toListItems() ?? []) + configItems, emptyText: DebuggerStrings.emptyEvents)
        case .user: return .properties(userItems, emptyText: DebuggerStrings.emptyEvents)
        case .flow: return .properties(flowItems, emptyText: DebuggerStrings.emptyFlows)
        case .manual: return .events(manualEvents)
        case .autoCapture: return .events(autoEvents)
        case .internalSDK: return .events(internalEvents)
        }
    }

    /// The panel opened: refresh the selected snapshot and follow the store.
    func onShown() {
        refreshStaticTab()
        startObserving()
    }

    /// The panel closed: stop following the store. History stays in the store.
    func onHidden() {
        stopObserving()
    }

    func select(_ tab: Tab) {
        selectedTab = tab
        refreshStaticTab()
    }

    /// Copies a property value and shows "Copied".
    func copy(_ value: String) {
        DebuggerClipboard.copy(value)
        copyCount += 1
        let copy = copyCount
        showsCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Constants.copiedVisibleDuration) { [weak self] in
            // A second copy starts a new toast interval. Its predecessor must leave it visible.
            guard let self, self.copyCount == copy else { return }
            self.showsCopied = false
        }
    }

    /// Runs a Status row's button.
    func perform(_ action: DebugStatusAction) {
        switch action {
        case .testDeepLink:
            statusReader.startDeepLinkCheck()
        case .openSchemeGuide:
            guard let url = DebugStatus.schemeGuideURL else { return }
            urlOpener.open(url)
        }
    }

    // MARK: Store

    private func readStatus() -> DebugStatus {
        DebugStatus(
            connection: statusReader.connection,
            scheme: statusReader.scheme,
            schemeRegistered: statusReader.isSchemeRegistered(),
            deepLink: statusReader.deepLinkCheck
        )
    }

    /// Rebuilds the selected snapshot. The event tabs receive their rows from store observers.
    private func refreshStaticTab() {
        switch selectedTab {
        case .config:
            status = readStatus()
            configItems = configFactory.create().toListItems()
        case .user: userItems = userFactory.create().toListItems()
        case .flow: flowItems = DebugSnapshot(sections: eventStore.flowRuns.map(\.section)).toListItems()
        case .manual, .autoCapture, .internalSDK: break
        }
    }

    /// Replaces subscriptions on each open so reopening the panel delivers each update once.
    private func startObserving() {
        stopObserving()
        statusReader.onDeepLinkCheckChange = { [weak self] in
            guard let self else { return }
            self.status?.deepLink = self.statusReader.deepLinkCheck
        }
        scheduleStatusRefresh(statusRefreshGeneration)
        observerIds = [
            observeEvents(.manual, into: \.manualEvents),
            observeEvents(.autoCapture, into: \.autoEvents),
            observeEvents(.internalSDK, into: \.internalEvents),
            eventStore.observe(.flow) { [weak self] in
                performOnMain {
                    // Flow rows are rebuilt on selection, so hidden Flow updates need no UI work.
                    guard let self, self.selectedTab == .flow else { return }
                    self.refreshStaticTab()
                }
            }
        ]
    }

    /// Keeps `list` equal to the store's events for `channel`; the store also calls back once right away.
    private func observeEvents(
        _ channel: DebugEventChannel,
        into list: ReferenceWritableKeyPath<DebuggerPanelModel, [DebugEvent]>
    ) -> UUID {
        eventStore.observe(channel) { [weak self] in
            performOnMain {
                guard let self else { return }
                self[keyPath: list] = self.eventStore.events(for: channel)
            }
        }
    }

    private func stopObserving() {
        observerIds.forEach { eventStore.removeObserver($0) }
        observerIds = []
        statusReader.onDeepLinkCheckChange = nil
        // Scheduled ticks cannot be cancelled. Invalidate the old loop before the panel can reopen.
        statusRefreshGeneration += 1
    }

    /// Reads the connection every second until the panel closes.
    private func scheduleStatusRefresh(_ generation: Int) {
        schedule(Constants.statusRefreshInterval) { [weak self] in
            guard let self, self.statusRefreshGeneration == generation else { return }
            self.status?.connection = self.statusReader.connection
            self.scheduleStatusRefresh(generation)
        }
    }
}
