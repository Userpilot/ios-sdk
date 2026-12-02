//
//  UserpilotAnalyticsDelegate.swift
//  Userpilot SDK
//
//  Created by Userpilot on 16/11/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  This protocol allows the application to observe and respond to analytics
//  events emitted by the Userpilot SDK, providing insights into user interactions.
//

import Foundation

/// The different types of analytics tracked by the Userpilot SDK.
@objc
public enum UserpilotAnalytic: Int {
    /// Represents an identify event, typically used to associate a user with a specific ID.
    case identify = 0

    /// Represents a screen tracking event, used to track visits to specific screens.
    case screen = 1

    /// Represents a custom event, used to track specific user interactions or actions.
    case event = 2

    /// Converts the analytic type to its string representation.
    public var rawValueString: String {
        switch self {
        case .identify:
            return "Identify"
        case .screen:
            return "Screen"
        case .event:
            return "Event"
        }
    }
}

/// Receives analytics callbacks for this SDK instance.
@objc
public protocol UserpilotAnalyticsDelegate: AnyObject {
    /// Called on the main thread when Userpilot tracks an identify, screen, or custom event.
    /// - Parameters:
    ///   - analytic: The kind of event tracked.
    ///   - value: The user ID for identify, screen title for screen, or event name for a custom event.
    ///   - properties: Additional event properties, when present.
    func didTrack(
        analytic: UserpilotAnalytic,
        value: String,
        properties: [String: Any]?
    )
}
