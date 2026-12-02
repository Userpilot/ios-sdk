//
//  PushNotificationTokenEvent.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/02/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//

import Foundation

/// Associates the APNs device token with the current user and app token.
internal struct PushNotificationTokenEvent: SDKEvent {

    // MARK: - Properties

    let appToken: String

    let userId: String

    let token: String

    // MARK: - SDKEvent Conformance

    var eventName: String {
        return SDKEventsName.pushNotificationToken.rawValue
    }

    var eventPayload: [String: Any] {
        return ["app_token": appToken, "user_id": userId, "token": token]
    }
}
