//
//  DebugWindowHost.swift
//  Userpilot SDK
//
//  Created by Userpilot on 13/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Creates and releases the debugger window; all access belongs to the main thread.
//

import UIKit

/// Concrete UI helper. The manager owns lifecycle policy; this type owns presentation resources.
internal final class DebugWindowHost {

    var onExitRequested: (() -> Void)?

    private let eventStore: DebugEventStoring
    private let configFactory: DebugConfigSnapshotMaking
    private let userFactory: DebugUserSnapshotMaking
    private let statusReader: DebugStatusReading
    private(set) var debugWindow: DebugUIWindow?

    init(
        eventStore: DebugEventStoring,
        configFactory: DebugConfigSnapshotMaking,
        userFactory: DebugUserSnapshotMaking,
        statusReader: DebugStatusReading
    ) {
        self.eventStore = eventStore
        self.configFactory = configFactory
        self.userFactory = userFactory
        self.statusReader = statusReader
    }

    /// Moves the existing window to the active scene so its panel state and docked pill survive the move.
    func show() {
        let scene = Self.resolveScene()
        if let window = debugWindow {
            if let scene, window.windowScene !== scene {
                window.windowScene = scene
                window.frame = scene.coordinateSpace.bounds
            }
            window.isHidden = false
            return
        }
        let root = DebuggerOverlayViewController(
            eventStore: eventStore,
            configFactory: configFactory,
            userFactory: userFactory,
            statusReader: statusReader
        )
        root.onExitRequested = { [weak self] in self?.onExitRequested?() }
        debugWindow = DebugUIWindow(root: root, windowScene: scene)
    }

    func hide() {
        // Detach callbacks before releasing the window so a retained control cannot reopen the debugger.
        if let overlay = debugWindow?.rootViewController?.viewIfLoaded as? DebuggerOverlayView {
            overlay.detach()
        }
        debugWindow?.isHidden = true
        debugWindow = nil
    }

    /// Prefer a foreground scene. Fall back to an app window when scene activation has yet to settle.
    private static func resolveScene() -> UIWindowScene? {
        UIApplication.shared.activeWindowScenes.first ?? UIApplication.shared.allWindows
            .first(where: { !$0.isUserpilotWindow })?.windowScene
    }
}
