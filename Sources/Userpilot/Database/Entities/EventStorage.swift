//
//  EventStorage.swift
//  Userpilot SDK
//
//  Created by Userpilot on 08/10/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//
//  An offline event scoped to an SDK token and user. Its serialized envelope is retained for replay.
//

import Foundation

internal struct EventStorage: Codable {
    let requestId: UUID
    let token: String
    let userId: String
    let data: Data
    /// Milliseconds since the Unix epoch.
    let createdAt: TimeInterval
    let sizeBytes: Int

    init?(_ event: Event, _ token: String, _ userId: String) {
        self.init(StoredOfflineEvent(event: event), token, userId)
    }

    init?(_ stored: StoredOfflineEvent, _ token: String, _ userId: String) {
        guard let data = try? UserpilotEncoder.shared.encode(stored) else {
            return nil
        }
        self.requestId = UUID()
        self.token = token
        self.userId = userId
        self.data = data
        self.createdAt = Date().timeIntervalSince1970 * 1_000.0
        self.sizeBytes = data.count
    }

    /// Returns nil if the stored envelope cannot be decoded for replay.
    func toStoredEvent() -> StoredOfflineEvent? {
        do {
            return try UserpilotDecoder.shared.decode(StoredOfflineEvent.self, from: data)
        } catch {
            return nil
        }
    }
}
