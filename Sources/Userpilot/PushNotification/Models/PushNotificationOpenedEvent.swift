//
//  PushNotificationOpenedEvent.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/02/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//

import Foundation

/// Reports a notification open with the original notification payload.
internal struct PushNotificationOpenedEvent: SDKEvent {

    // MARK: - Properties

    let payload: [String: Any]

    // MARK: - SDKEvent Conformance

    var eventName: String {
        return SDKEventsName.pushNotificationOpened.rawValue
    }

    var eventPayload: [String: Any] {
        return payload
    }
}
