//
//  DebugStatus.swift
//  Userpilot SDK
//
//  Created by Userpilot on 26/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The Config tab's Status section: connection, URL scheme and the deep-link test.
//

import Foundation

/// The socket's state as the debugger's Status section names it.
internal enum DebugConnectionState: Equatable {
    case connected, connecting, disconnected

    /// Open: Connected. Settings lookup or channel join: Connecting. Idle, closing or failed: Disconnected.
    init(socket: SocketManaging) {
        if socket.isSocketOpened {
            self = .connected
        } else if socket.isJoiningSocket {
            self = .connecting
        } else {
            self = .disconnected
        }
    }

    var label: String {
        switch self {
        case .connected: return DebuggerStrings.statusConnected
        case .connecting: return DebuggerStrings.statusConnecting
        case .disconnected: return DebuggerStrings.statusDisconnected
        }
    }
}

/// Where the debugger's deep-link test stands.
internal enum DebugDeepLinkCheckState: Equatable {
    case notRun, testing, passed, failed

    var label: String {
        switch self {
        case .notRun: return DebuggerStrings.statusDeepLinkNotRun
        case .testing: return DebuggerStrings.statusDeepLinkTesting
        case .passed: return DebuggerStrings.statusDeepLinkPassed
        case .failed: return DebuggerStrings.statusDeepLinkFailed
        }
    }
}

/// A button on a Status row.
internal enum DebugStatusAction: Hashable {
    /// Opens the test link; see `DebugStatusReading.startDeepLinkCheck()`.
    case testDeepLink
    /// Opens the custom URL scheme guide in the browser.
    case openSchemeGuide

    var title: String {
        switch self {
        case .testDeepLink: return DebuggerStrings.statusTest
        case .openSchemeGuide: return DebuggerStrings.statusOpenGuide
        }
    }
}

/// The Status section at the top of the Config tab: the socket connection, whether the app registers the account's
/// URL scheme (`scheme`), and the deep-link test. A missing scheme or a failed test links to the custom-scheme guide.
internal struct DebugStatus: Equatable {

    /// How to register the scheme and pass its links to the SDK.
    static let schemeGuideURL = URL(
        string: "https://docs.userpilot.com/developer/installation/mobile/ios/custom_scheme"
    )

    var connection: DebugConnectionState
    let scheme: String
    let schemeRegistered: Bool
    var deepLink: DebugDeepLinkCheckState

    /// Hides the retry action during a deep-link test and offers the setup guide after a failure.
    func toListItems() -> [DebugListItem] {
        [
            .header(DebuggerStrings.statusTitle),
            .row(key: DebuggerStrings.statusConnection, value: connection.label),
            .row(
                key: DebuggerStrings.statusURLScheme,
                value: String(format: schemeFormat, scheme),
                actions: schemeRegistered ? [] : [.openSchemeGuide]
            ),
            .row(key: DebuggerStrings.statusDeepLink, value: deepLink.label, actions: deepLinkActions)
        ]
    }

    private var schemeFormat: String {
        schemeRegistered ? DebuggerStrings.statusSchemeRegistered : DebuggerStrings.statusSchemeMissing
    }

    private var deepLinkActions: [DebugStatusAction] {
        switch deepLink {
        case .testing: return []
        case .failed: return [.testDeepLink, .openSchemeGuide]
        case .notRun, .passed: return [.testDeepLink]
        }
    }
}
