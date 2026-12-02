//
//  DebuggerManagerWindowTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 13/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

// swiftlint:disable all

final class DebuggerManagerWindowTests: XCTestCase {

    func testShow_createsStatusBarWindowOnceWithoutBecomingKey() {
        let userpilot = Userpilot(
            config: Userpilot.Config(token: "NX-\(UUID().uuidString)").defaultInstance(false)
        )
        let manager = userpilot.container.resolve(DebuggerManaging.self)
            as! DebuggerManager

        manager.show()
        let first = manager.debugWindow
        XCTAssertNotNil(first)
        XCTAssertEqual(first?.windowLevel, .statusBar)
        XCTAssertFalse(first?.isHidden ?? true)
        XCTAssertFalse(first?.isKeyWindow ?? true)
        XCTAssertTrue(first?.isUserpilotWindow ?? false)
        XCTAssertEqual(
            first?.rootViewController.flatMap {
                objc_getAssociatedObject($0, &ScreenNameTracker.untrackedScreenKey) as? Bool
            },
            true
        )

        manager.show()
        XCTAssertTrue(first === manager.debugWindow)

        manager.hide()
        XCTAssertTrue(manager.debugWindow?.isHidden ?? true)
    }
    func testHideStopsRecordingAndSceneActivationCannotReopenTheWindow() {
        let userpilot = MockUserpilot(config: Userpilot.Config(token: "NX-DEBUG-HIDE").defaultInstance(false))
        let manager = DebuggerManager(container: userpilot.container)
        manager.show()
        userpilot.debugEventStore.record(Event(type: .event("old")))

        manager.hide()
        userpilot.debugEventStore.record(Event(type: .event("closed")))
        NotificationCenter.default.post(name: UIScene.didActivateNotification, object: nil)

        XCTAssertNil(manager.debugWindow)
        XCTAssertTrue(userpilot.debugEventStore.events(for: .manual).isEmpty)
        manager.show()
        userpilot.debugEventStore.record(Event(type: .event("new")))
        XCTAssertEqual(userpilot.debugEventStore.events(for: .manual).map(\.title), ["new"])
        manager.hide()
    }

    func testFloatingExitClearsEveryChannelAndStopsRecordingUntilReopened() throws {
        try assertExitClearsHistory { overlay in
            self.tapPillClose(overlay)
        }
    }

    func testPanelClosePreservesFloatingControlsAndRecording() throws {
        try assertPanelDismissPreservesHistory { overlay in
            overlay.panelHost.rootView.onClose()
        }
    }

    func testOutsideTapPreservesFloatingControlsAndRecording() throws {
        try assertPanelDismissPreservesHistory { overlay in
            let dim = try XCTUnwrap(overlay.hitTest(CGPoint(x: 8, y: 8), with: nil))
            XCTAssertTrue(dim.gestureRecognizers?.contains { $0 is UITapGestureRecognizer } == true)
            overlay.perform(NSSelectorFromString("dimTapped"))
        }
    }

    func testLogoTapOnOpenPanelPreservesFloatingControlsAndRecording() throws {
        try assertPanelDismissPreservesHistory { overlay in
            self.tapPillLogo(overlay)
        }
    }

    private func assertPanelDismissPreservesHistory(close: (DebuggerOverlayView) throws -> Void) throws {
        let userpilot = MockUserpilot(config: Userpilot.Config(token: "NX-DEBUG-PANEL").defaultInstance(false))
        let manager = DebuggerManager(container: userpilot.container)
        defer { manager.hide() }
        manager.show()
        let window = try XCTUnwrap(manager.debugWindow)
        let overlay = try XCTUnwrap(window.rootViewController?.view as? DebuggerOverlayView)
        overlay.layoutIfNeeded()
        overlay.showPanel(animated: false)
        userpilot.debugEventStore.record(Event(type: .event("before")))
        userpilot.debugEventStore.record(Event(type: .autoCaptureEvent))
        userpilot.debugEventStore.record(FlowExperienceActionEvent.seen(flowId: 42))

        try close(overlay)
        manager.onSceneActive()
        userpilot.debugEventStore.record(Event(type: .event("after")))

        XCTAssertTrue(manager.debugWindow === window)
        XCTAssertFalse(window.isHidden)
        XCTAssertTrue(overlay.isPillAttached)
        XCTAssertNil(overlay.hitTest(CGPoint(x: 8, y: 8), with: nil))
        XCTAssertNotNil(overlay.hitTest(overlay.pillView.center, with: nil))
        XCTAssertEqual(userpilot.debugEventStore.events(for: .manual).map(\.title), ["after", "before"])
        XCTAssertEqual(userpilot.debugEventStore.events(for: .autoCapture).count, 1)
        XCTAssertEqual(userpilot.debugEventStore.events(for: .internalSDK).count, 1)

        tapPillLogo(overlay)
        XCTAssertNotNil(overlay.hitTest(CGPoint(x: 8, y: 8), with: nil))
        XCTAssertTrue(manager.debugWindow === window)
    }

    private func assertExitClearsHistory(close: (DebuggerOverlayView) throws -> Void) throws {
        let userpilot = MockUserpilot(config: Userpilot.Config(token: "NX-DEBUG-EXIT").defaultInstance(false))
        let manager = DebuggerManager(container: userpilot.container)
        defer { manager.hide() }
        manager.show()
        userpilot.debugEventStore.record(Event(type: .event("old")))
        userpilot.debugEventStore.record(Event(type: .autoCaptureEvent))
        userpilot.debugEventStore.record(FlowExperienceActionEvent.seen(flowId: 42))
        let overlay = try XCTUnwrap(manager.debugWindow?.rootViewController?.view as? DebuggerOverlayView)
        overlay.layoutIfNeeded()
        overlay.showPanel(animated: false)

        try close(overlay)
        tapPillLogo(overlay)
        manager.onSceneActive()
        userpilot.debugEventStore.record(Event(type: .event("closed")))

        XCTAssertNil(manager.debugWindow)
        for channel in [DebugEventChannel.manual, .autoCapture, .internalSDK] {
            XCTAssertTrue(userpilot.debugEventStore.events(for: channel).isEmpty)
        }
        XCTAssertFalse(overlay.isPillAttached)
        manager.show()
        XCTAssertNotNil(manager.debugWindow)
        for channel in [DebugEventChannel.manual, .autoCapture, .internalSDK] {
            XCTAssertTrue(userpilot.debugEventStore.events(for: channel).isEmpty)
        }
        userpilot.debugEventStore.record(Event(type: .event("new")))
        XCTAssertEqual(userpilot.debugEventStore.events(for: .manual).map(\.title), ["new"])
    }

    /// Taps the pill's close control through the SwiftUI pill's own callback, after checking its VoiceOver label.
    private func tapPillClose(_ overlay: DebuggerOverlayView) {
        let pill = overlay.pillHost.rootView
        XCTAssertEqual(pill.closeLabel, DebuggerStrings.exitAccessibility)
        pill.onClose()
    }

    /// Taps the pill's logo through the SwiftUI pill's own callback, after checking its VoiceOver label.
    private func tapPillLogo(_ overlay: DebuggerOverlayView) {
        let pill = overlay.pillHost.rootView
        XCTAssertEqual(pill.primaryLabel, DebuggerStrings.fabAccessibility)
        pill.onPrimary()
    }

    func testResetClearsHistoryWithoutDisablingAnOpenDebugger() {
        let userpilot = MockUserpilot(config: Userpilot.Config(token: "NX-DEBUG-RESET").defaultInstance(false))
        let manager = DebuggerManager(container: userpilot.container)
        manager.show()
        userpilot.debugEventStore.record(Event(type: .event("old")))
        manager.reset()
        userpilot.debugEventStore.record(Event(type: .event("new")))
        XCTAssertEqual(userpilot.debugEventStore.events(for: .manual).map(\.title), ["new"])
        XCTAssertNotNil(manager.debugWindow)
        manager.hide()
    }

    func testFlowTabShowsLiveStepErrorsAndClearsWhenTheSessionResets() throws {
        let userpilot = MockUserpilot(config: Userpilot.Config(token: "NX-DEBUG-FLOW").defaultInstance(false))
        let manager = DebuggerManager(container: userpilot.container)
        manager.show()
        defer { manager.hide() }
        let overlay = try XCTUnwrap(manager.debugWindow?.rootViewController?.view as? DebuggerOverlayView)
        overlay.layoutIfNeeded()
        overlay.showPanel(animated: false)
        let panel = overlay.panelModel
        panel.select(.flow)
        XCTAssertEqual(panel.selectedTab.title, DebuggerStrings.tabFlow)
        XCTAssertEqual(shownItems(panel).count, 0)

        let payload = TooltipFixture.flowPayload(types: ["tooltip"])
        let flow = try XCTUnwrap(payload.toJSONString()?.toFlowContent()?.flowContent)
        let step = try XCTUnwrap(flow.steps.first)
        let segment = FlowSegment(flowId: flow.id, stepType: .modal, stepsCount: 1, screen: "Checkout", run: FlowRun())
        let context = DebugFlowContext(flow: flow, isPreview: false, generation: UUID())
        userpilot.debugEventStore.recordFlow(context, outcome: FlowStepEvents.failed(segment, step, issue: "not_found"),
                                            screen: "Checkout")
        XCTAssertEqual(shownItems(panel).count, 2)
        let labels = shownItems(panel).flatMap { item -> [String] in
            switch item {
            case .header(let title): return [DebuggerHeaderRow.displayTitle(title)]
            case .row(let key, let value, _): return [key, value]
            }
        }
        XCTAssertTrue(labels.contains("FLOW 40 · RUN 1 · COMPLETED"))
        XCTAssertTrue(labels.contains("Step 1 of 1 · Tooltip · #401"))
        XCTAssertTrue(labels.contains("Failed\nError: not_found on Checkout"))

        manager.reset()
        XCTAssertEqual(shownItems(panel).count, 0)
        let shown = panel.content(for: panel.selectedTab)
        XCTAssertTrue(shown.isEmpty)
        XCTAssertEqual(shown.emptyText, DebuggerStrings.emptyFlows)
    }

    /// The property rows the panel shows for its selected tab.
    private func shownItems(_ panel: DebuggerPanelModel) -> [DebugListItem] {
        guard case .properties(let items, _) = panel.content(for: panel.selectedTab) else { return [] }
        return items
    }

}

// swiftlint:enable all
