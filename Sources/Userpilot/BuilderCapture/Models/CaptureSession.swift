//
//  CaptureSession.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  One Builder capture session opened from a QR capture link.
//

import Foundation

/// One Builder session, owned on main by `BuilderCaptureCoordinator`. Identity comparisons reject
/// callbacks from a replaced session. No description: it holds the Builder credential.
internal final class CaptureSession {
    let sessionID: String
    /// Refreshed when the same QR code is opened again; read at send time.
    private(set) var token: CaptureToken

    init(_ link: CaptureLink) {
        sessionID = link.sessionID
        token = link.token
    }

    /// Rescanning the same session refreshes its upload credential without replacing the session object.
    func refresh(with link: CaptureLink) {
        guard link.sessionID == sessionID else { return }
        token = link.token
    }
}
