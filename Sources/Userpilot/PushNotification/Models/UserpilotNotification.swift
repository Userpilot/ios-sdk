//
//  UserpilotNotification.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/02/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//
//  This struct is responsible for parsing and holding notification data received from Userpilot experiences.
//

import Foundation

// MARK: - UserpilotNotification
/// Routing fields from the APNs payload’s nested data dictionary.
internal struct UserpilotNotification {

    // MARK: - Properties

    let notificationType: String

    let notificationId: String

    let appToken: String?

    let userId: String

    let deeplink: URL?

    let isTest: String?

    // MARK: - Initializer

    /// Requires string values for the notification type, notification ID and user ID.
    init?(userInfo: [AnyHashable: Any]) {
        guard
            let data = userInfo["data"] as? [String: Any],
            let notificationType = data["notification_type"] as? String,
            let notificationId = data["notification_id"] as? String,
            let userId = data["user_id"] as? String
        else { return nil }

        self.notificationType = notificationType
        self.notificationId = notificationId
        self.appToken = data["app_token"] as? String
        self.userId = userId

        self.deeplink = (data["deep_link"] as? String).flatMap { URL(string: $0) }
        self.isTest = data["is_test"] as? String
    }
}

// MARK: - Notification Routing and Analytics

extension UserpilotNotification {

    /// Untokenized notifications can use the current instance, but the user must always match.
    func matches(appToken: String, userId: String) -> Bool {
        notificationType == "userpilot-notification"
            && (self.appToken == nil || self.appToken?.isEmpty == true || self.appToken == appToken)
            && self.userId == userId
    }

    /// Test notifications navigate normally but do not report an opened event.
    var openedEventPayload: [String: Any]? {
        guard isTest != "true" else { return nil }
        return ["notification_id": Int(notificationId) ?? 0]
    }
}
