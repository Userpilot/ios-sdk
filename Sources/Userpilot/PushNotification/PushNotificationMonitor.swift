//
//  PushNotificationMonitor.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/02/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//
//  The `PushNotificationMonitor` is responsible for managing push notifications,
//  including push token management, push status monitoring, and handling notification responses. It also integrates
//  with analytics events and socket communication for seamless push notification functionality.
//

import UIKit

/// Routes notification taps and APNs token updates for one SDK instance.
internal protocol PushNotificationMonitoring: AnyObject {

    /// The current push authorization status.
    var pushAuthorizationStatus: UNAuthorizationStatus { get }

    /// True once permission is authorized and storage holds a registered token.
    var pushEnabled: Bool { get }

    /// Retains the APNs token for socket-open retries. Background callers hand the update to main.
    func setPushToken(_ deviceToken: Data?)

    /// Reads permission once per monitor. Disabled or repeated requests return without invoking completion.
    func refreshPushStatus(completion: ((UNAuthorizationStatus) -> Void)?)

    /// Returns true when this instance claims the tap and takes responsibility for completion.
    func didReceiveNotification(response: UNNotificationResponse, completionHandler: @escaping () -> Void) -> Bool
}

/// `PushNotificationMonitor` is responsible for managing push notifications,
/// including token management, push status updates,
/// and handling received notifications. It interacts with the `PushNotificationAutoConfig` and
/// publishes analytics events.
internal final class PushNotificationMonitor: PushNotificationMonitoring, SocketSubscriptionDelegate {

    private weak var userpilot: Userpilot?
    private let config: Userpilot.Config
    private let storage: DataStoring
    private let analyticsPublisher: AnalyticsPublishing
    private let socketManager: SocketManaging
    private let linkOpener: LinkOpening

    // MARK: - State

    private(set) var pushAuthorizationStatus: UNAuthorizationStatus = .notDetermined

    // Retain the OS token across user changes; socket open retries it after user-scoped storage clears.
    // Production reads and writes run on main, alongside socket callbacks.
    private var cachedToken: Data?

    var pushEnabled: Bool {
        pushAuthorizationStatus == .authorized && storage.pushToken.isNotEmpty
    }

    // Permission lookup/request runs once for this monitor, unless disabled by configuration.
    private var didRequestPermissions = false

    init(container: DIContainer) {
        self.userpilot = container.owner
        self.config = container.resolve(Userpilot.Config.self)
        self.storage = container.resolve(DataStoring.self)
        self.analyticsPublisher = container.resolve(AnalyticsPublishing.self)
        self.socketManager = container.resolve(SocketManaging.self)
        self.linkOpener = container.resolve(LinkOpening.self)

        PushNotificationAutoConfig.register(observer: self)
        socketManager.registerCallback(self)
    }

    // MARK: - Push Token Management

    func setPushToken(_ deviceToken: Data?) {
        performOnMain { [weak self] in
            guard let self else { return }

            // Keep the latest APNs value even while sending is unavailable.
            self.cachedToken = deviceToken
            guard
                let newToken = deviceToken?.pushTokenString,
                self.storage.pushToken != newToken
            else {
                return
            }

            if self.analyticsPublisher.canRequestEvent {
                self.publishTokenEvent(newToken)
            }
        }
    }

    /// Publishes the `user_token` event for the given hex token.
    private func publishTokenEvent(_ token: String) {
        analyticsPublisher.publishInternalSDKEvent(
            PushNotificationTokenEvent(
                appToken: config.token,
                userId: storage.userId,
                token: token))
    }

    func onSocketEventSent(
        _ eventName: String,
        _ payload: Payload,
        _ message: Message,
        _ status: Bool
    ) {
        // Failed delivery must leave the cached APNs token eligible for the next socket-open retry.
        if status && eventName == SDKEventsName.pushNotificationToken.rawValue {
            storage.pushToken = payload?["token"] as? String
        }
    }

    /// Called when the socket is opened, and the push token is set if cached.
    func onSocketOpened() {
        refreshPushStatus()
        if let cachedToken {
            setPushToken(cachedToken)
        }
    }

    // MARK: - Refresh Push Status

    func refreshPushStatus(completion: ((UNAuthorizationStatus) -> Void)? = nil) {
        if config.disableRequestPushPermission || didRequestPermissions { return }
        didRequestPermissions = true
        #if targetEnvironment(simulator)
        print("🔧 Running on Simulator - push notification settings are not available.")
        // The simulator path reports authorization to the caller without reading device settings.
        performOn(.main) {
            UIApplication.shared.registerForRemoteNotifications()
            completion?(.authorized)
        }
        #else
        print("📱 Running on Device - checking push notification settings...")
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            performOn(.main) { [weak self] in
                self?.handlePushStatusUpdate(settings.authorizationStatus, completion: completion)
            }
        }
        #endif
    }

    private func handlePushStatusUpdate(
        _ newStatus: UNAuthorizationStatus,
        completion: ((UNAuthorizationStatus) -> Void)?
    ) {
        let statusChanged = pushAuthorizationStatus != newStatus
        pushAuthorizationStatus = newStatus
        if statusChanged || newStatus == .notDetermined {
            requestPushAuthorization()
        }
        // Report the observed settings without waiting for the system's permission prompt.
        completion?(newStatus)
    }

    /// Registers with APNs only after the system grants authorization.
    private func requestPushAuthorization() {
        let options: UNAuthorizationOptions = [.alert, .sound, .badge]
        UNUserNotificationCenter.current().requestAuthorization(options: options) { [weak self] (granted, _) in
            if granted {
                self?.config.logger.info("Push notification permission granted.")
                performOn(.main) {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            } else {
                self?.config.logger.info("Permission denied or failed to request.")
            }
        }
    }

    // MARK: - Notification Handling

    @discardableResult
    func didReceiveNotification(
        response: UNNotificationResponse,
        completionHandler: @escaping () -> Void
    ) -> Bool {
        return processNotification(response.notification.request.content.userInfo, completionHandler: completionHandler)
    }

    /// Claims only notifications for this live instance and its current user.
    /// Reporting happens at tap time, before navigation, even while the socket is unavailable.
    private func processNotification(
        _ userInfo: [AnyHashable: Any],
        completionHandler: (() -> Void)?
    ) -> Bool {
        config.logger.info("Push response received:\n%{private}@", userInfo.description)

        guard
            let notification = UserpilotNotification(userInfo: userInfo),
            userpilot != nil,
            notification.matches(appToken: config.token, userId: storage.userId)
        else { return false }

        reportNotificationOpened(notification)
        executeNotificationResponse(notification, completionHandler: completionHandler)
        return true
    }

    /// Publishes the tap through analytics; its queue/offline store owns deferred delivery.
    private func reportNotificationOpened(_ notification: UserpilotNotification) {
        guard let payload = notification.openedEventPayload else { return }
        analyticsPublisher.publishInternalSDKEvent(PushNotificationOpenedEvent(payload: payload))
    }

    /// Opens the supplied destination and completes the claimed notification exactly once.
    private func executeNotificationResponse(
        _ notification: UserpilotNotification,
        completionHandler: (() -> Void)?
    ) {
        if let url = notification.deeplink {
            linkOpener.handleURL(url)
        }
        completionHandler?()
    }

}

#if DEBUG
extension PushNotificationMonitor {

    func mockPushStatus(_ status: UNAuthorizationStatus) {
        pushAuthorizationStatus = status
    }

    func setCachedToken(token: Data?) {
        cachedToken = token
    }

    func processNotificationForTesting(
        userInfo: [AnyHashable: Any],
        completionHandler: (() -> Void)? = nil
    ) -> Bool {
        processNotification(userInfo, completionHandler: completionHandler)
    }

}
#endif
