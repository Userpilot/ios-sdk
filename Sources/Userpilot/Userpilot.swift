//
//  Userpilot.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/08/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  The `Userpilot` class is the primary interface for integrating Userpilot SDK into an application.
//  It manages user tracking, event publishing, experience rendering, and various analytics functions,
//  allowing you to deliver personalized, context-aware content based on user actions and data.
//

import ObjectiveC
import UIKit

// swiftlint:disable file_length

/// `Userpilot` manages the lifecycle of the Userpilot SDK and tracks user activity, enabling
/// personalized content delivery.
@objc(Userpilot)
public class Userpilot: NSObject {

    // MARK: - Shared Instance

    /// Returns the default `Userpilot` instance — the one that opted in via
    /// `Config.defaultInstance(true)` — or `nil` when no instance currently holds
    /// the default role.
    ///
    /// In single-instance integrations (the common case) this is the only
    /// instance the host app created via `Userpilot(config:)`; `isDefault`
    /// defaults to `true`, so no extra configuration is needed. In multi-instance
    /// integrations (e.g. an app that uses Userpilot directly while also depending
    /// on a vendor SDK that embeds Userpilot) this returns whichever instance
    /// claimed the default role — normally the host, with the vendor opting out
    /// via `defaultInstance(false)`. Selection is claim-based, so it is independent
    /// of init order.
    ///
    /// SDK-internal call sites use this as the fallback for unattributed
    /// autocapture and screen-tracking work.
    internal static var shared: Userpilot? {
        return UserpilotRuntime.shared.instanceRegistry.default
    }

    /// Look up a registered `Userpilot` instance by its configured token.
    ///
    /// Returns `nil` when no instance has been created with that token, or when the only
    /// instance for that token has been deallocated.
    ///
    /// Useful for code paths that need to reach a specific tenant from outside the
    /// callsite that created it (e.g. callbacks from a vendor SDK back into Userpilot).
    internal static func instance(forToken token: String) -> Userpilot? {
        return UserpilotRuntime.shared.instanceRegistry.instance(forToken: token)
    }

    // MARK: - Properties

    /// Services belong to this instance; other SDK components may resolve but cannot replace its container.
    internal private(set) var container = DIContainer()

    internal let config: Config

    // Resolve after runtime registration; the container owns caching and concurrent first access.
    private var analyticsPublisher: AnalyticsPublishing { container.resolve(AnalyticsPublishing.self) }
    private var storage: DataStoring { container.resolve(DataStoring.self) }
    private var socketManager: SocketManaging { container.resolve(SocketManaging.self) }
    private var sessionMonitor: SessionMonitoring { container.resolve(SessionMonitoring.self) }
    private var experiencesPublisher: ExperiencesPublishing { container.resolve(ExperiencesPublishing.self) }
    private var themeHandler: ThemeHandling { container.resolve(ThemeHandling.self) }
    private var autoPropertyDecorator: AutoPropertyDecoratoring { container.resolve(AutoPropertyDecoratoring.self) }
    private var pushNotificationMonitor: PushNotificationMonitoring {
        container.resolve(PushNotificationMonitoring.self)
    }
    private var linkOpener: LinkOpening { container.resolve(LinkOpening.self) }
    private var debuggerManager: DebuggerManaging { container.resolve(DebuggerManaging.self) }
    private var appReviewManager: AppReviewManaging { container.resolve(AppReviewManaging.self) }
    private var logger: Logging { container.resolve(Logging.self) }

    /// Lazy-instantiated overlay window used to present experiences for this instance.
    ///
    /// Each instance owns one. The window is created on first
    /// access (i.e. only when this instance actually presents an experience),
    /// uses passthrough hit-testing so non-experience touches fall through, and
    /// sits at a deterministic `UIWindow.Level` derived from the instance's
    /// registration order. See `ExperienceOverlayWindow` for the full rationale.
    ///
    /// Marked `internal` so `ExperiencesPublisher` can route presentations
    /// through it; never exposed to host apps directly.
    ///
    /// Creating a `UIWindow` is main-thread-only UIKit work, so only presentation
    /// paths (which already run on the main queue) may touch this. Teardown paths
    /// use `existingExperienceOverlayWindow` instead.
    internal var experienceOverlayWindow: ExperienceOverlayWindow {
        if let existing = experienceOverlayWindowStorage { return existing }
        let overlay = ExperienceOverlayWindow(owningInstance: self)
        experienceOverlayWindowStorage = overlay
        return overlay
    }

    /// The overlay window only if one was already built — never creates one.
    ///
    /// Teardown paths (logout, screen change, dismissal) collapse the overlay, and
    /// an instance that never presented an experience has none to collapse. Reading
    /// the creating accessor there would construct — and, per
    /// `ExperienceOverlayWindow.init`, momentarily surface — a whole window just to
    /// hide it, off the main thread whenever the caller isn't on it.
    internal var existingExperienceOverlayWindow: ExperienceOverlayWindow? {
        experienceOverlayWindowStorage
    }

    /// Backing store for `experienceOverlayWindow`. `nil` until this instance
    /// actually presents an experience.
    private var experienceOverlayWindowStorage: ExperienceOverlayWindow?

    // MARK: - Delegates

    /// The weak delegate that handles screen navigation.
    @objc public weak var navigationDelegate: UserpilotNavigationDelegate? {
        didSet {
            // Cold-start push routing may be waiting for the first delegate assignment after initialization.
            guard navigationDelegate != nil else { return }
            linkOpener.processPendingDeepLink()
        }
    }

    /// The weak analytics delegate.
    @objc public weak var analyticsDelegate: UserpilotAnalyticsDelegate?

    /// The weak experience delegate.
    @objc public weak var experienceDelegate: UserpilotExperienceDelegate?

    // MARK: - Initialization

    /// Initializes the SDK with its own services and registers it for `config.token`.
    /// Create and retain one instance per app token. Repeated initialization with the same
    /// live token is unsupported; use different tokens for independent instances.
    /// Surrounding token whitespace is trimmed by `Config` before services are initialized.
    @objc public init(config: Config) {
        self.config = config
        super.init()
        UserpilotRuntime.shared.initializeInstance(self)
    }

    /// Called once by the runtime after registration; native startup order remains per instance.
    internal func initializeInstance() {
        initializeContainer()

        // Register pushNotificationMonitoring for push notification auto config
        PushNotificationAutoConfig.register(observer: pushNotificationMonitor)

        // Start Auto capture
        checkAutoCapture()

        // Log the initialization of the SDK with the current version.
        config.logger.info("🌏 Userpilot SDK initialized, version: %{public}@", version())

        // Hosts assign `navigationDelegate` on the lines *after* init returns, so a
        // cold-start push replayed by `register(observer:)` above has nowhere to route to yet.
        // Opening routing one runloop turn later lets those assignments land first, and still
        // delivers the link for hosts that never set a delegate at all.
        linkOpener.processPendingDeepLink()
    }

    deinit {
        UserpilotRuntime.shared.removeInstance(self)
        releaseExperienceOverlayWindowOnMain()
        if let capture = container.resolveIfCreated(BuilderCaptureCoordinating.self) {
            performOnMain { capture.stop() }
        }
    }

    /// Tears the overlay window down on the main thread as this instance goes away.
    ///
    /// `Registry` holds instances weakly, so a `Userpilot` deallocates on whichever
    /// thread the host app (or an embedding SDK) drops its reference on. Everything
    /// `teardown()` does is main-thread-only UIKit work, and `UIWindow.dealloc`
    /// itself tears down a view hierarchy, so when that thread isn't main the window
    /// must outlive this `deinit` by one main-queue hop — the block's capture is what
    /// keeps it alive until then.
    private func releaseExperienceOverlayWindowOnMain() {
        guard let overlay = experienceOverlayWindowStorage else { return }
        experienceOverlayWindowStorage = nil
        performOnMain { overlay.teardown() }
    }

    // MARK: - Setup Methods

    /**
     Initializes the DI (Dependency Injection) container and registers required services.

     This method sets up lazy initialization for essential SDK services like `DataStoring`,
     `Networking`, `SocketManaging`, and more.
     By using lazy registration, the services are only created when they are first used, improving performance.
     */
    internal func initializeContainer() {
        container.owner = self
        container.register(Config.self, value: config)
        // Preserve the facade's first-use logger snapshot without an unsynchronized lazy property.
        container.registerLazy(Logging.self) { $0.resolve(Config.self).logger }
        let runtime = UserpilotRuntime.shared
        container.register(InstanceRegistering.self, value: runtime.instanceRegistry)
        container.register(InstanceResolving.self, value: runtime.instanceResolver)
        container.register(AutoCaptureIntegrating.self, value: runtime.captureIntegration)
        container.register(SwiftUIScanCache.self, value: runtime.scanCache)
        container.register(LifecycleMonitoring.self, value: runtime.lifecycleMonitor)
        container.registerLazy(
            AutoPropertyDecoratoring.self, initializer: AutoPropertyDecorator.init)
        // One implementation per delivery contract.
        container.registerLazy(SocketManaging.self) { container in
            SocketManager(container: container)
        }
        container.registerLazy(UserpilotRemoteSourcing.self, initializer: UserpilotRemoteSource.init)
        container.registerLazy(ThemeHandling.self, initializer: ThemeHandler.init)
        container.registerLazy(ImageLoading.self, initializer: ImageLoader.init)
        container.registerLazy(UserpilotElementTargetingStrategy.self) { container in
            container.resolve(Config.self).targetingStrategy ?? NativeElementTargetingStrategy()
        }
        container.registerLazy(ElementTargeting.self, initializer: ElementResolver.init)
        container.registerLazy(ScreenSnapshotting.self, initializer: ScreenSnapshotter.init)
        container.registerLazy(CaptureEncoding.self) { CaptureEncoder() }
        container.registerLazy(BuilderCaptureCoordinating.self, initializer: BuilderCaptureCoordinator.init)
        container.registerLazy(ScreenNameTracking.self, initializer: ScreenNameTracker.init)
        container.registerLazy(AutoCaptureCoordinating.self, initializer: AutoCaptureCoordinator.init)
        container.registerLazy(DeepLinkHandling.self, initializer: DeepLinkHandler.init)
        container.registerLazy(LinkOpening.self, initializer: LinkOpener.init)
        container.registerLazy(AppReviewManaging.self, initializer: AppReviewManager.init)
        container.registerLazy(EventStoring.self, initializer: EventDatabaseStorage.init)
        container.registerEager(UserSessionStateManaging.self, initializer: UserSessionStateMachine.init)
        container.registerEager(DataStoring.self, initializer: Storage.init)
        container.registerEager(NetworkMonitoring.self, initializer: NetworkMonitor.init)
        container.registerEager(OfflineEventsHandling.self, initializer: OfflineEventsHandler.init)
        container.registerLazy(DebugEventStoring.self) { DebugEventStore() }
        container.registerLazy(DebugFontCataloging.self, initializer: DebugFontCatalog.init(container:))
        container.registerLazy(DebugConfigSnapshotMaking.self, initializer: DebugConfigSnapshotFactory.init)
        container.registerLazy(DebugUserSnapshotMaking.self, initializer: DebugUserSnapshotFactory.init)
        container.registerLazy(DebuggerManaging.self, initializer: DebuggerManager.init)
        container.registerEager(AnalyticsPublishing.self, initializer: AnalyticsPublisher.init)
        container.registerEager(
            PushNotificationMonitoring.self, initializer: PushNotificationMonitor.init)
        container.registerEager(ExperiencesPublishing.self, initializer: ExperiencesPublisher.init)
        container.registerEager(SessionMonitoring.self, initializer: SessionMonitor.init)

        // Only spin up the auto-detector when the host app didn't set the
        // framework explicitly via `Config.appFramework(_:)`.
        if config.appFramework == nil {
            container.registerEager(
                AppFrameworkDetector.self, initializer: AppFrameworkDetector.init)
        }
    }
}

// MARK: - SDK version

extension Userpilot {

    /**
     Retrieves the current version of the Userpilot SDK as a string.

     This method provides the static version of the SDK, useful for logging or debugging purposes.

     - Returns: A string representing the current version of the Userpilot SDK.
     */
    @objc(sdkVersion)
    public static func version() -> String {
        return userpilotVersion
    }

    /// Retrieves the current version of the SDK for this instance.
    @objc
    public func version() -> String {
        return Userpilot.version()
    }

}

// MARK: - Identity and session

extension Userpilot {

    /**
     Identifies a user to the SDK, enabling personalized content and behavior tracking.

     This method allows the SDK to associate analytics and content with a known user by passing their unique `userId`.
     Additional properties and company details can be provided for more context.

     - Parameters:
       - userId: A unique identifier for the user, which is used to track their behavior across sessions.
       - properties: An optional dictionary containing user-specific properties like email, role, or age.
       - company: An optional dictionary containing company-specific properties for users associated with company.
     */
    @objc
    public func identify(
        userId: String,
        properties: Payload = nil,
        company: Payload = nil
    ) {
        let normalizedUserId = userId.trim()
        guard normalizedUserId.isNotEmpty else {
            config.logger.error("Invalid user id - empty string")
            return
        }
        analyticsPublisher.publish(
            Event(
                type: .identify(normalizedUserId),
                properties: properties,
                company: company
            )
        )
    }

    /**
     Tracks an anonymous user session.

     This method generates a unique anonymous ID - cache it, allowing the SDK to track behavior and trigger
     relevant content even when the user has not explicitly signed in or identified themselves.
     */
    @objc
    public func anonymous() {
        if storage.anonymousUserId.isEmpty {
            storage.anonymousUserId = "\(config.token)_\(anonymousFactory())"
        }
        identify(userId: storage.anonymousUserId)
    }

    /**
     Sets the current user's locale. Call it after `identify(userId:properties:company:)` or `anonymous()`;
     before either call, the locale is ignored and an error is logged.

     - Parameters:
       - localeCode: the user's locale code, for example `"en"`, `"en-US"` or `"fr-FR"`.
     */
    @objc
    public func locale(_ localeCode: String) {
        let normalizedLocaleCode = localeCode.trim()
        guard normalizedLocaleCode.isNotEmpty else {
            config.logger.error("Invalid locale code - empty string")
            return
        }
        let userId = storage.userId
        guard userId.isNotEmpty else {
            config.logger.error("Locale needs an identified user - call identify(userId:) first")
            return
        }
        identify(userId: userId, properties: [Constants.Analytics.localeCodeProperty: normalizedLocaleCode])
    }

    /**
     Logs the user out and clears their session data.

     This method should be called when the user logs out of the application.
     Clears stored identity, closes the user socket and ends Builder capture mode.
     */
    @objc
    public func logout() {
        storage.temporaryUser = nil
        analyticsPublisher.logout()
        debuggerManager.reset()
        storage.clean()
        container.resolveIfCreated(BuilderCaptureCoordinating.self)?.stop()
    }

}

// MARK: - Tracking APIs

extension Userpilot {

    /**
     Tracks a screen view event when a user navigates to a specific screen in the app.

     This method records the screen title and sends it to the analytics service for tracking
     user activity and triggering content.

     - Parameter title: The title of the screen that the user has viewed.
     */
    @objc
    public func screen(_ title: String) {
        screen(title, screenComponent: nil)
    }

    /// Tracks one manual screen, including its registered component when known.
    @objc(screen:screenComponent:)
    public func screen(_ title: String, screenComponent: String?) {
        guard !config.enableScreenAutoCapture else {
            config.logger.error(
                "Manual screen tracking is disabled when enableScreenAutocapture is enabled")
            return
        }
        guard title.trim().isNotEmpty else {
            config.logger.error("Invalid screen title - empty string")
            return
        }
        flushPendingInteractionCaptures()
        let screen = ScreenTrackingPayload(screenTitle: title, screenComponent: screenComponent)
        analyticsPublisher.publish(screen.toLightScreenEvent(source: Constants.AutoCapture.manualCaptureSourceValue))
    }

    /// Flushes debounced interactions before the manual screen event changes their screen context.
    /// Automatic screen capture flushes through the coordinator instead.
    private func flushPendingInteractionCaptures() {
        guard config.enableInteractionAutoCapture else { return }
        autoCaptureCoordinator.flushPendingInteractions()
    }

    /**
     Tracks a custom event based on a user action.

     This method allows developers to track any arbitrary action taken by the user, such as button clicks,
     form submissions, or purchases.
     The event is recorded and sent to the analytics service for further analysis or content triggering.

     - Parameters:
       - name: The name of the custom event (e.g., "purchase", "button_click").
       - properties: An optional dictionary containing additional context or metadata related to the event.
     */
    @objc
    public func track(
        eventName: String,
        properties: Payload = nil
    ) {
        guard eventName.trim().isNotEmpty else {
            config.logger.error("Invalid event name - empty string")
            return
        }
        analyticsPublisher.publish(
            Event(
                type: .event(eventName),
                properties: properties
            )
        )
    }

}

// MARK: - Debugging and settings

extension Userpilot {

    /// Shows this instance's in-app debugger with configuration, stored identity and live events.
    /// Events appear when submitted to the publisher; this is not a socket acknowledgment view.
    @objc public func debug() {
        debuggerManager.show()
    }

    /**
     This function gathers application settings (such as the SDK version and user data) into a dictionary,
     converts it into a JSON string, and logs it for debugging purposes.
     */
    @objc
    public func settings() -> [String: Any] {
        let settings = makeSettings()

        if let jsonData = try? JSONSerialization.data(
            withJSONObject: settings, options: .withoutEscapingSlashes) {
            if let jsonString = String(data: jsonData, encoding: .utf8) {
                logger.debug("⚙️ Settings -> %{public}@", jsonString)
            }
        }

        return settings
    }

    /// Preserves the diagnostic dictionary's JSON-normalized values and empty-object fallbacks.
    private func makeSettings() -> [String: Any] {
        let autoProperties = autoPropertyDecorator.autoProperties.toJSONString()?.toJSONDictionary()
        let appProperties = autoPropertyDecorator.appProperties.toJSONString()?.toJSONDictionary()
        let user = User(userId: storage.userId).toJson()?.toJSONDictionary()

        return [
            "SDK version": version(),
            "Token": config.token,
            "User": user ?? [:],
            "Auto properties": autoProperties ?? [:],
            "App properties": appProperties ?? [:]
        ]
    }
}

// MARK: - Experiences

extension Userpilot {

    /**
     Manually starts an experience within the client application using the provided experience token.

     - Parameters:
     - experienceId: unique identifier for the experience to be launched, this ID should be provided
     by the backend or obtained during experience configuration.
     */
    @objc
    public func triggerExperience(_ experienceId: String) {
        guard experienceId.trim().isNotEmpty else {
            config.logger.error("Invalid experience id - empty string")
            return
        }
        experiencesPublisher.triggerExperience(experienceId)
    }

    /**
     Manually ends an experience within from the client application.
     */
    @objc
    public func endExperience() {
        experiencesPublisher.endExperience(manualClose: true)
    }

}

// MARK: - App review

extension Userpilot {

    /// Requests the host app's native App Store review prompt. Safe to call from any thread.
    /// Call after a meaningful interaction while the app is active. StoreKit controls whether
    /// the prompt appears; this method does not report whether a review was submitted.
    /// Requests require an active app and, on iOS 14+, a foreground scene; otherwise they are dropped.
    @objc public func requestReview() {
        appReviewManager.requestReview()
    }
}

// MARK: - Theme

extension Userpilot {

    /**
     Renders flows and surveys with the mobile theme that has this exact title, for example the theme
     matching the app's light or dark appearance. While it is in use, it replaces each experience's own
     theme, including builder styling and placement. NPS keeps its own theme.

     The change applies from the next experience. If no single theme has this title, experiences keep
     their own themes. The selected title persists across launches and logout for this SDK token;
     the first flow or survey fetches its theme when needed.

     - Parameters:
       - name: the mobile theme's title as defined in Userpilot. Use `clearTheme()` to restore each
        experience's own theme.
     */
    @objc
    public func theme(_ name: String) {
        guard name.trim().isNotEmpty else {
            config.logger.error("Invalid theme name - empty string")
            return
        }
        themeHandler.setAppTheme(name: name)
    }

    /**
     Stops applying the theme selected with `theme(_:)` and forgets every fetched app theme, so flows and
     surveys use their own themes again from the next experience. Removes the saved selection too.
     */
    @objc
    public func clearTheme() {
        themeHandler.clearAppTheme()
    }
}

// MARK: - Push notifications

extension Userpilot {

    /// Enables automatic configuration of push notifications for Userpilot.
    /// This method sets up the push notification settings automatically.
    @objc
    public static func enableAutomaticPushConfig() {
        PushNotificationAutoConfig.configureAutomatically()
    }

    /// Provides the APNs device token to Userpilot for push notification tracking.
    ///
    /// - Parameter deviceToken: The device token received from Apple's Push Notification Service (APNs).
    ///   This token is used for registering the device with Userpilot to receive push notifications.
    @objc
    public func setPushToken(_ deviceToken: Data?) {
        pushNotificationMonitor.setPushToken(deviceToken)
    }

    /// Called when the client app receives a push notification.
    ///
    /// - Parameters:
    ///   - response: The `UNNotificationResponse` object containing information about the
    ///   notification that was received.
    ///   - completionHandler: A closure to be executed after processing the notification. This block
    ///   must be called when the app finishes processing the notification.
    ///
    /// - Returns: A `Bool` indicating whether Userpilot should automatically handle the
    /// completion block. If `true` is returned, Userpilot will call the `completionHandler` automatically.
    ///  If `false` is returned, you should call `completionHandler` after processing the user's response.
    public func didReceiveNotification(
        response: UNNotificationResponse,
        completionHandler: @escaping () -> Void
    ) -> Bool {
        return pushNotificationMonitor.didReceiveNotification(
            response: response,
            completionHandler: completionHandler
        )
    }

}

// MARK: - Deep links

extension Userpilot {

    /// Verifies if an incoming URL is intended for the Userpilot SDK.
    /// - Parameter url: The URL being opened.
    /// - Returns: `true` if the URL matches the Userpilot URL Scheme or `false` if the URL is not
    ///  known by the Userpilot SDK.
    ///
    /// If the `url` is an Userpilot URL, this function may launch an experience or otherwise alter
    /// the UI state.
    ///
    /// This function is intended to be called added at the top of your
    /// `UIApplicationDelegate`'s `application(_:open:options:)` function:
    /// ```swift
    /// guard !userpilot.didHandleURL(url) else { return true }
    /// ```
    @discardableResult
    @objc
    public func didHandleURL(_ url: URL) -> Bool {
        return container.resolve(DeepLinkHandling.self).didHandleURL(url)
    }

}

// MARK: - Auto capture

extension Userpilot {

    // MARK: - Setup and internal access

    /// Internal access to the automatic capture engine (screen + interaction hooks).
    internal var autoCaptureCoordinator: AutoCaptureCoordinating {
        return container.resolve(AutoCaptureCoordinating.self)
    }

    /// The analytics publisher backing this instance, resolved from its container.
    ///
    /// Used by a non-default instance's `AutoCaptureCoordinator` to forward an
    /// autocapture event into this (default) instance's publisher when the default
    /// opted in via `Config.allowReceiveEventsFromExternalSource`. Publishing
    /// straight to the publisher (never back through routing) means it cannot
    /// re-forward.
    internal func resolveAnalyticsPublisher() -> AnalyticsPublishing {
        container.resolve(AnalyticsPublishing.self)
    }

    /// Check auto capture configuration and initialize engines if enabled.
    public func checkAutoCapture() {
        let config = container.resolve(Userpilot.Config.self)
        let screenAutocaptureEnabled = config.enableScreenAutoCapture
        let interactionEnabled = config.enableInteractionAutoCapture

        if screenAutocaptureEnabled || interactionEnabled {
            _ = autoCaptureCoordinator
        }
    }

    // MARK: - Wrapper capture

    /// Auto capture screen events from wrappers
    @objc
    public func trackExternalAutoCaptureScreen(_ title: String) {
        trackExternalAutoCaptureScreen(title, screenComponent: nil)
    }

    /// Tracks one wrapper navigation with its registered component when known.
    @objc(trackExternalAutoCaptureScreen:screenComponent:)
    public func trackExternalAutoCaptureScreen(_ title: String, screenComponent: String?) {
        autoCaptureCoordinator.trackExternalAutoCaptureScreen(title, screenComponent: screenComponent)
    }

    /// Auto capture interactions events from wrappers
    @objc
    public func trackExternalAutoCaptureEvent(eventName: String, properties: Payload) {
        autoCaptureCoordinator.trackExternalAutoCaptureEvent(eventName, properties)
    }

    // MARK: - Stop and resume

    /// Stops automatic screen and interaction capture for **this** instance. No events are
    /// recorded for it until `resumeAutoCapture()` is called. Other Userpilot instances in the
    /// same process keep capturing, so a host app and an embedded vendor SDK can pause independently.
    @objc
    public func stopAutoCapture() {
        autoCaptureCoordinator.stopAutoCapture()
    }

    /// Resumes automatic screen and interaction capture for **this** instance after a previous
    /// `stopAutoCapture()`.
    @objc
    public func resumeAutoCapture() {
        autoCaptureCoordinator.resumeAutoCapture()
    }

    // MARK: - View privacy configuration

    // Thin facade; implementation lives in AutocaptureViewConfiguration.

    @objc
    public static func userpilotSetRedactText(_ value: Bool, for responder: UIResponder) {
        AutocaptureViewConfiguration.setRedactText(value, for: responder)
    }

    @objc
    public static func userpilotSetRedactAccessibilityLabel(_ value: Bool, for responder: UIResponder) {
        AutocaptureViewConfiguration.setRedactAccessibilityLabel(value, for: responder)
    }

    // MARK: - Native UI ownership

    /// Assigns this view and its descendants to this instance for autocapture.
    /// Nested bindings take precedence. Passing a UIWindow owns its native subtree.
    /// Call on main before displaying the view; background calls are enqueued on main.
    @objc public func attachToView(_ view: UIView) {
        performOnMain { [weak self, weak view] in
            guard let self, let view else { return }
            view.attachUserpilotOwner(self)
        }
    }

    /// Releases this instance's binding on the view, or a binding whose owner was released.
    /// Configured scopes or the nearest remaining binding then apply; another live
    /// instance's binding is preserved.
    @objc public func detachFromView(_ view: UIView) {
        performOnMain { [weak self, weak view] in
            guard let self, let view else { return }
            view.detachUserpilotOwner(self)
        }
    }

    /// Assigns a controller and its native subtree to this instance without loading
    /// its view. Use the screen's UIHostingController to own a complete SwiftUI screen.
    /// Call on main before presentation; background calls are enqueued on main.
    @objc public func attachToViewController(_ viewController: UIViewController) {
        performOnMain { [weak self, weak viewController] in
            guard let self, let viewController else { return }
            viewController.attachUserpilotOwner(self)
        }
    }

    /// Releases this instance's controller binding, or one whose owner was released,
    /// allowing ancestor bindings or configured scopes to apply again.
    @objc public func detachFromViewController(_ viewController: UIViewController) {
        performOnMain { [weak self, weak viewController] in
            guard let self, let viewController else { return }
            viewController.detachUserpilotOwner(self)
        }
    }
}

// swiftlint:enable file_length
