//
//  ScreenNameTracker.swift
//  Userpilot SDK
//
//  Created by Userpilot on 22/01/2026.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  ScreenNameTracker retains one screen snapshot for analytics and autocapture.
//  ScreenTrackingPayload owns the payload formats used by native and wrapper events.
//

import Foundation

// MARK: - Screen Name Tracking Protocol

/// Retains the current screen and supplies its native or wrapper event context.
internal protocol ScreenNameTracking: AnyObject {
    /// Replaces the snapshot used by subsequent analytics and interaction events.
    func updateScreen(with payload: ScreenTrackingPayload)

    /// Nil before the first screen and after reset.
    func getCurrentPayload() -> ScreenTrackingPayload?

    /// Full screen properties, or an empty dictionary before a screen is recorded.
    func buildScreenDictionary() -> [String: Any]

    /// Includes the screen name and class, plus the navigation title when nonempty.
    func buildScreenDictionaryForEvent() -> [String: String]

    /// Wrapper events supply their own hierarchy and take only the tracked class as the title.
    func buildScreenDictionaryForWrapperEvent() -> [String: String]

    /// Clears the previous screen so later events cannot inherit its context.
    func reset()
}

// MARK: - Screen Name Tracker

/// Publishes immutable screen snapshots between capture callers and analytics queues.
internal final class ScreenNameTracker: ScreenNameTracking {
    // MARK: - Properties

    /// Associated object key for storing untracked screen flags
    internal static var untrackedScreenKey: UInt8 = 0

    /// UIKit and wrapper callers write screen context while analytics reads snapshots on other queues.
    private let currentPayload = AtomicReference<ScreenTrackingPayload?>(nil)

    // MARK: - Initialization

    init(container: DIContainer) {
        _ = container
    }

    // MARK: - ScreenNameTracking Protocol

    func updateScreen(with payload: ScreenTrackingPayload) {
        currentPayload.value = payload
    }

    func getCurrentPayload() -> ScreenTrackingPayload? {
        return currentPayload.value
    }

    func buildScreenDictionary() -> [String: Any] {
        currentPayload.value?.toDictionary() ?? [:]
    }

    func buildScreenDictionaryForEvent() -> [String: String] {
        currentPayload.value?.toEventDictionary() ?? [:]
    }

    /// Builds every field from one retained snapshot, including callers that attach hierarchy metadata.
    static func buildScreenDictionaryForEvent(from payload: ScreenTrackingPayload?) -> [String: String] {
        payload?.toEventDictionary() ?? [:]
    }

    func buildScreenDictionaryForWrapperEvent() -> [String: String] {
        currentPayload.value?.toWrapperEventDictionary() ?? [:]
    }

    func reset() {
        currentPayload.value = nil
    }
}
