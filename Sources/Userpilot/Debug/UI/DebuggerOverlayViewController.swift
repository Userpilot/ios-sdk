//
//  DebuggerOverlayViewController.swift
//  Userpilot SDK
//
//  Created by Userpilot on 13/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Untracked host for the debugger overlay. Defers status-bar style to the app.
//

import ObjectiveC
import UIKit

/// Untracked host for the debugger overlay. Defers status-bar style to the app.
internal final class DebuggerOverlayViewController: UIViewController {

    var onExitRequested: (() -> Void)?

    private let eventStore: DebugEventStoring
    private let configFactory: DebugConfigSnapshotMaking
    private let userFactory: DebugUserSnapshotMaking
    private let statusReader: DebugStatusReading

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
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        // Opening the debugger presents a controller, but the tracked screen still belongs to the app.
        objc_setAssociatedObject(
            self,
            &ScreenNameTracker.untrackedScreenKey,
            true,
            .OBJC_ASSOCIATION_RETAIN
        )
        let overlay = DebuggerOverlayView(
            frame: UIScreen.main.bounds,
            eventStore: eventStore,
            configFactory: configFactory,
            userFactory: userFactory,
            statusReader: statusReader
        )
        overlay.onExitRequested = { [weak self] in self?.onExitRequested?() }
        view = overlay
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let overlay = view as? DebuggerOverlayView else { return }
        // The overlay places the SwiftUI hosts' views; this controller adopts them as children.
        for host in [overlay.panelHost, overlay.pillHost] as [UIViewController] {
            addChild(host)
            host.didMove(toParent: self)
        }
    }

    override var prefersStatusBarHidden: Bool {
        false
    }
}
