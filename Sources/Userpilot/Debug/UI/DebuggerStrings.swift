//
//  DebuggerStrings.swift
//  Userpilot SDK
//
//  Created by Userpilot on 13/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Copy for the in-app debugger. Matches the Android overlay.
//

import Foundation

/// Copy for the in-app debugger. Matches the Android overlay.
enum DebuggerStrings {
    static let panelTitle = "Debugger"
    static let fabAccessibility = "Open Userpilot debugger"
    static let exitAccessibility = "Exit Userpilot debugger"
    static let closeAccessibility = "Close debugger panel"
    static let tabConfig = "Config"
    static let tabUser = "User"
    static let tabManual = "Manual"
    static let tabAuto = "Auto"
    static let tabInternal = "SDK"
    static let tabFlow = "Flow"
    static let emptyFlows = "No flows recorded yet"
    static let emptyEvents = "No events yet"
    static let copied = "Copied"
    static let statusTitle = "Status"
    static let statusConnection = "Connection"
    static let statusConnected = "Connected"
    static let statusConnecting = "Connecting"
    static let statusDisconnected = "Disconnected"
    static let statusURLScheme = "URL scheme"
    static let statusSchemeRegistered = "Registered: %@"
    static let statusSchemeMissing = "Not registered: no URL type in this app opens %@ links"
    static let statusDeepLink = "Deep link"
    static let statusDeepLinkNotRun = "Not tested"
    static let statusDeepLinkTesting = "Testing…"
    static let statusDeepLinkPassed = "Passed: the app passes Userpilot links to the SDK"
    static let statusDeepLinkFailed = "Failed: the app doesn't pass Userpilot links to the SDK"
    static let statusTest = "Test"
    static let statusOpenGuide = "Open guide"
}
