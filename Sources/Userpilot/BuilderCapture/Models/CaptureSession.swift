//
//  CaptureSession.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  One Builder capture session opened from a QR capture link.
//  Also owns the link-parsing logic: `from(sessionID:platform:token:)` is the only way to create
//  a session from raw QR values, and `invalidField` names the first bad value for logging without
//  printing it.
//

import Foundation

/// One Builder session, owned on main by `BuilderCaptureCoordinator`. Identity comparisons reject
/// callbacks from a replaced session. No description: it holds the Builder credential.
internal final class CaptureSession {

    /// A link query item, named by its raw value; the only part of a rejected link that is logged.
    enum Field: String, CaseIterable {
        case sessionID = "session_id"
        case platform
        case token
    }

    private static let otherPlatform = "android"

    let sessionID: String
    /// Refreshed when the same QR code is opened again; read at send time.
    private(set) var token: CaptureToken

    private init(sessionID: String, token: CaptureToken) {
        self.sessionID = sessionID
        self.token = token
    }

    // MARK: - Factory

    /// Nil when any value is missing or blank, or the platform is not iOS.
    static func from(sessionID: String?, platform: String?, token: String?) -> CaptureSession? {
        guard invalidField(sessionID: sessionID, platform: platform, token: token) == nil,
              let sessionID, let token = CaptureToken(token) else { return nil }
        return CaptureSession(sessionID: sessionID, token: token)
    }

    /// The first missing, blank or wrong value, checked in link order; nil for a valid link.
    static func invalidField(sessionID: String?, platform: String?, token: String?) -> Field? {
        guard let sessionID, !sessionID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .sessionID
        }
        guard platform?.lowercased() == CaptureDocument.platform else { return .platform }
        guard CaptureToken(token) != nil else { return .token }
        return nil
    }

    /// True when `platform` names Android: the QR code was created for the other operating system.
    static func isForOtherPlatform(_ platform: String?) -> Bool {
        platform?.lowercased() == otherPlatform
    }

    // MARK: - Mutation

    /// Rescanning the same session refreshes its upload credential without replacing the session object.
    func refresh(token: CaptureToken) {
        self.token = token
    }
}

// MARK: - Hashable (needed for Set<DeepLinkHandler.Action>)

extension CaptureSession: Hashable {
    static func == (lhs: CaptureSession, rhs: CaptureSession) -> Bool {
        lhs.sessionID == rhs.sessionID && lhs.token == rhs.token
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(sessionID)
        hasher.combine(token)
    }
}
