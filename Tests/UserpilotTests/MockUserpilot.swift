//
//  MockUserpilot.swift
//  Userpilot SDK
//
//  Created by Motasem Hamed on 02/07/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//

import Foundation
import UIKit
import UserNotifications

@testable import Userpilot

// swiftlint:disable all

public typealias Payload = [String: Any]?

class MockUserpilot: Userpilot {
    /// Exercise runtime registration and startup while replacing service dependencies with mocks.
    static func make(config: Config = Userpilot.Config(token: "NX-00000")) -> MockUserpilot {
        MockUserpilot(config: config)
    }

    override func initializeContainer() {
        container.owner = self
        container.register(Userpilot.Config.self, value: config)
        container.register(UserpilotElementTargetingStrategy.self, value: config.targetingStrategy ?? NativeElementTargetingStrategy())
        container.registerLazy(Logging.self) { $0.resolve(Userpilot.Config.self).logger }
        // The real coordinator and native hooks use the process runtime that these instances
        // register into during initialization; share the same runtime services as production `initializeContainer()`.
        let runtime = UserpilotRuntime.shared
        container.register(InstanceRegistering.self, value: runtime.instanceRegistry)
        container.register(InstanceResolving.self, value: runtime.instanceResolver)
        container.register(AutoCaptureIntegrating.self, value: runtime.captureIntegration)
        container.register(SwiftUIScanCache.self, value: runtime.scanCache)
        container.register(LifecycleMonitoring.self, value: runtime.lifecycleMonitor)
        container.register(DebugEventStoring.self, value: debugEventStore)
        container.register(DebugFontCataloging.self, value: debugFontCatalog)
        container.register(DebugConfigSnapshotMaking.self, value: debugConfigFactory)
        container.register(DebugUserSnapshotMaking.self, value: debugUserFactory)
        container.registerLazy(DebugStatusReading.self, initializer: DebugStatusReader.init)
        container.register(DebuggerManaging.self, value: debuggerManager)
        container.register(AnalyticsPublishing.self, value: analyticsPublisher)
        container.register(DataStoring.self, value: storage)
        container.register(NetworkMonitoring.self, value: networkMonitor)
        container.register(OfflineEventsHandling.self, value: offlineEventsHandler)
        container.register(EventStoring.self, value: eventStorage)
        container.registerEager(UserSessionStateManaging.self, initializer: UserSessionStateMachine.init)
        container.register(SessionMonitoring.self, value: sessionMonitor)
        container.register(PushNotificationMonitoring.self, value: pushNotificationMonitor)
        container.register(SocketManaging.self, value: socketManager)
        container.register(ExperiencesPublishing.self, value: experiencesPublisher)
        container.register(UserpilotRemoteSourcing.self, value: remoteSource)
        container.register(AutoPropertyDecoratoring.self, value: autoPropertyDecorator)
        container.register(ThemeHandling.self, value: themeHandler)
        container.register(ImageLoading.self, value: imageLoader)
        container.register(LinkOpening.self, value: linkOpener)
        // Real screen tracker + autocapture coordinator (lazy: only built when a test
        // resolves `autoCaptureCoordinator`). `ScreenNameTracker.init` ignores its
        // container, and `AutoCaptureCoordinator.init` resolves the mocks registered
        // above, so this is safe for tests that never touch autocapture.
        container.registerLazy(ScreenNameTracking.self, initializer: ScreenNameTracker.init)
        container.registerLazy(AutoCaptureCoordinating.self, initializer: AutoCaptureCoordinator.init)
    }

    var analyticsPublisher = MockAnalyticsPublisher()
    var storage = MockStorage()
    var networkMonitor = MockNetworkMonitor()
    var offlineEventsHandler = MockOfflineEventsHandler()
    var eventStorage = MockEventStorage()
    var sessionMonitor = MockSessionMonitor()
    var pushNotificationMonitor = MockPushNotificationMonitor()
    var socketManager = MockSocketManager()
    var experiencesPublisher = MockExperiencesPublisher()
    var remoteSource = MockUserpilotRemoteSource()
    var autoPropertyDecorator = MockAutoPropertyDecoratorer()
    var themeHandler = MockThemeHandler()
    var imageLoader = MockImageLoader()
    var linkOpener = MockLinkOpening()
    var mockLogger = MockLogger()
    var debugEventStore = DebugEventStore()
    var debugFontCatalog = DebugFontCatalog()
    lazy var debugConfigFactory = DebugConfigSnapshotFactory(
        config: config,
        storage: storage,
        fontCatalog: debugFontCatalog,
        owner: self
    )
    lazy var debugUserFactory = DebugUserSnapshotFactory(storage: storage)
    var debuggerManager = MockDebuggerManager()
}

// MARK: - Mock Image Loader

class MockImageLoader: ImageLoading {
    /// Answers the closure API: return the image to deliver (as final) for a URL and decode size.
    var onLoad: ((String, String?, CGSize) -> UIImage?)?
    var cachedImages: [String: UIImage] = [:]
    /// Every load started, in order, so tests can check what ran and what was cancelled.
    private(set) var tasks: [ImageLoadTask] = []
    @discardableResult
    func loadImage(
        url: String, blurHash: String?, size: CGSize, completion: @escaping (UIImage, Bool) -> Void
    ) -> ImageLoadTask {
        let task = ImageLoadTask()
        tasks.append(task)
        guard let image = onLoad?(url, blurHash, size) else { return task }
        DispatchQueue.main.async { if !task.isCancelled { completion(image, true) } }
        return task
    }

    func cachedImage(url: String, size: CGSize) -> UIImage? { cachedImages[url] }
}

// MARK: - Mock Theme Handler

class MockThemeHandler: ThemeHandling {
    var onSaveTheme: ((ThemeContent) -> Void)?
    func saveTheme(_ themeResponse: ThemeContent) {
        onSaveTheme?(themeResponse)
    }

    var onGetThemeById: ((Int) -> ThemeData?)?
    func getThemeById(_ themeId: Int) -> ThemeData? {
        return onGetThemeById?(themeId) ?? nil
    }

    var appTheme: ThemeData?

    var appThemeNames: [String?] = []
    func setAppTheme(name: String) {
        appThemeNames.append(name)
    }

    /// Defaults to the content's own theme ID, matching behavior without an app theme.
    var onRequiredThemeKey: ((ExperienceContent) -> ThemeKey?)?
    func requiredThemeKey(for content: ExperienceContent) -> ThemeKey? {
        if let onRequiredThemeKey { return onRequiredThemeKey(content) }
        guard content.asNPSContent() == nil, getThemeById(content.experienceThemeId()) == nil else { return nil }
        return .id(content.experienceThemeId())
    }

    var onSaveAppTheme: ((ThemeContent, String) -> Bool)?
    func saveAppTheme(_ themeContent: ThemeContent, title: String) -> Bool {
        return onSaveAppTheme?(themeContent, title) ?? false
    }

    var unavailableAppThemes: [String] = []
    func markAppThemeUnavailable(_ title: String) {
        unavailableAppThemes.append(title)
    }

    var clearAppThemeCount = 0
    func clearAppTheme() {
        clearAppThemeCount += 1
    }

    var resetAppThemesCount = 0
    func resetAppThemes() {
        resetAppThemesCount += 1
    }

    var onMergeExperienceThemes: ((ThemeData?, ExperienceTheme?, ExperienceTheme?) -> ThemeData?)?
    func mergeExperienceThemes(
        _ baseTheme: ThemeData?,
        _ globalTheme: ExperienceTheme?,
        _ stepTheme: ExperienceTheme?
    ) -> ThemeData {
        return onMergeExperienceThemes?(
            baseTheme,
            globalTheme,
            stepTheme
        ) ?? ThemeData(carousel: nil, slideOut: nil, survey: nil)
    }

    var onMergeSurveyThemes: ((ThemeData?, SurveyTheme?) -> SurveyTheme?)?
    func mergeSurveyThemes(
        _ baseTheme: ThemeData?,
        _ surveyTheme: SurveyTheme?
    ) -> SurveyTheme {
        return onMergeSurveyThemes?(
            baseTheme,
            surveyTheme
        ) ?? SurveyTheme(general: nil, font: nil, progress: nil, backdrop: nil)
    }

}

// MARK: - Mock Auto Property Decoratorer

class MockAutoPropertyDecoratorer: AutoPropertyDecoratoring {
    var autoProperties: [String: Any] = [
        AutoPropertyDecorator.osKey: "iOS",
        AutoPropertyDecorator.osVersionKey: UIDevice.current.systemVersion,
        AutoPropertyDecorator.appVersionKey: Bundle.main.version,
        AutoPropertyDecorator.deviceTypeKey: UIDevice.current.modelName,
        AutoPropertyDecorator.screenWidthKey: Int(UIScreen.main.bounds.size.width),
        AutoPropertyDecorator.screenHeightKey: Int(UIScreen.main.bounds.size.height),
    ]

    var appProperties: [String: Any] = [
        AutoPropertyDecorator.appNameKey: Bundle.main.displayName,
        AutoPropertyDecorator.appIdentifierKey: Bundle.main.identifier,
    ]
}

// MARK: - Mock Experiences Publisher

class MockExperiencesPublisher: ExperiencesPublishing {
    var isExperienceVisible = false
    var onEndExperienceCompletion: ((Bool, (() -> Void)?) -> Void)?

    func endExperience(manualClose: Bool, completion: (() -> Void)?) {
        if let onEndExperienceCompletion {
            onEndExperienceCompletion(manualClose, completion)
        } else {
            endExperience(manualClose: manualClose)
            completion?()
        }
    }

    var previewExperienceMode = false

    var onGetActiveMobileContent: (() -> ExperienceContent)?
    func getActiveExperience(rendererID: UUID?) -> ExperienceContent? {
        return onGetActiveMobileContent?() ?? nil
    }

    var onPublishInternalSDKEvent: ((ExperienceEvent) -> Void)?
    func publishInternalSDKEvent(_ sdkEvent: ExperienceEvent, rendererID: UUID?) {
        onPublishInternalSDKEvent?(sdkEvent)
    }

    var onTriggerExperience: ((String) -> Void)?
    func triggerExperience(_ experienceId: String) {
        onTriggerExperience?(experienceId)
    }

    var onTriggerPreviewExperience: ((String, [URLQueryItem]) -> Void)?
    func triggerPreviewExperience(_ experienceId: String, _ queryItems: [URLQueryItem]) {
        onTriggerPreviewExperience?(experienceId, queryItems)
    }

    var onEndExperience: ((Bool) -> Void)?
    func endExperience(manualClose: Bool) {
        onEndExperience?(manualClose)
    }

    /// Receives the close's completion when set, so a test decides when the close finishes; unset, it finishes
    /// at once.
    var onCloseSilently: (((() -> Void)?) -> Void)?
    func closeSilently(completion: (() -> Void)?) {
        if let onCloseSilently {
            onCloseSilently(completion)
        } else {
            completion?()
        }
    }

    var onExperienceDidFinishDismissing: (() -> Void)?
    func experienceDidFinishDismissing(rendererID: UUID?) {
        onExperienceDidFinishDismissing?()
    }

    var onCanRequestScreenEvent: (() -> Bool)?
    func canRequestScreenEvent() -> Bool {
        return onCanRequestScreenEvent?() ?? false
    }

    var currentScreen = ""
    var getCurrentScreen: String {
        return currentScreen
    }

    var onSetCompletionDeepLink: ((URL) -> Void)?
    func setCompletionDeepLink(_ deepLink: String?, rendererID: UUID?) {
        guard let deepLink, !deepLink.isEmpty, let url = URL(string: deepLink) else { return }
        onSetCompletionDeepLink?(url)
    }

    var onCancelPendingSurveyContent: (() -> Void)?
    func cancelPendingSurveyContent() {
        onCancelPendingSurveyContent?()
    }

    var onShowThankYouMessage: ((SurveyContent, SurveyTheme, Int64) -> Void)?
    func showThankYouMessage(
        _ survey: SurveyContent, _ theme: SurveyTheme, _ submissionId: Int64, rendererID: UUID?
    ) {
        onShowThankYouMessage?(survey, theme, submissionId)
    }

    /// Defaults to true so survey tests keep reaching the thank-you branch, which is what the
    /// real publisher reports for a list survey ending in its completed module.
    var onHasNextFlowStep: (() -> Bool)?
    func hasNextFlowStep(rendererID: UUID?) -> Bool {
        onHasNextFlowStep?() ?? true
    }

    var onUpdateScreen: ((String) -> Void)?
    func updateScreen(_ screenName: String) {
        currentScreen = screenName
        onUpdateScreen?(screenName)
    }

    /// The Flow run as the real publisher's operation keeps it: the active segment's run, then each kept
    /// outcome's. `dropsFlowStepOutcomes` drops outcomes the way the publisher drops a stale renderer's.
    var keptFlowRun: FlowRun?
    var dropsFlowStepOutcomes = false
    func flowRun(rendererID: UUID?) -> FlowRun? {
        keptFlowRun ?? onGetActiveMobileContent?().flowSegment()?.run
    }

    var onPublishFlowStepOutcome: ((FlowStepOutcome) -> Void)?
    func publishFlowStepOutcome(_ outcome: FlowStepOutcome, rendererID: UUID?) {
        guard !dropsFlowStepOutcomes else { return }
        keptFlowRun = outcome.run
        onPublishFlowStepOutcome?(outcome)
    }

    var onLogout: (() -> Void)?
    func logout() {
        onLogout?()
    }

}

// MARK: - Mock Userpilot Remote Source

class MockUserpilotRemoteSource: UserpilotRemoteSourcing {
    var onFetchSettings: ((@escaping (Result<Void, RemoteSourceError>) -> Void) -> Void)?
    func fetchSettings(completion: @escaping (Result<Void, RemoteSourceError>) -> Void) {
        onFetchSettings?(completion) ?? completion(.success(()))
    }

    var onFetchPreviewExperience:
        ((PreviewExperienceQueryParams, @escaping (Result<PreviewExperience, RemoteSourceError>) -> Void) -> Void)?
    func fetchPreviewExperience(
        params: PreviewExperienceQueryParams,
        completion: @escaping (Result<PreviewExperience, RemoteSourceError>) -> Void
    ) {
        onFetchPreviewExperience?(params, completion) ?? completion(.failure(.emptyResponse))
    }

    /// One recorded upload attempt; the test decides when and how it finishes.
    final class Upload: CaptureUploadCancellable {
        let upload: CaptureUpload
        let token: CaptureToken
        let url: URL
        let completion: (Result<Void, CaptureUploadError>) -> Void
        private(set) var isCancelled = false

        init(upload: CaptureUpload, token: CaptureToken, url: URL,
             completion: @escaping (Result<Void, CaptureUploadError>) -> Void) {
            self.upload = upload
            self.token = token
            self.url = url
            self.completion = completion
        }

        func cancel() { isCancelled = true }
    }

    private(set) var uploads: [Upload] = []
    @discardableResult
    func uploadCapture(
        _ upload: CaptureUpload,
        token: CaptureToken,
        url: URL,
        completion: @escaping (Result<Void, CaptureUploadError>) -> Void
    ) -> CaptureUploadCancellable {
        let recorded = Upload(upload: upload, token: token, url: url, completion: completion)
        uploads.append(recorded)
        return recorded
    }
}

// MARK: - Mock Link Opening

class MockLinkOpening: LinkOpening {
    var onHandleURL: ((URL) -> Void)?
    func handleURL(_ url: URL) {
        onHandleURL?(url)
    }

    var didProcessPendingDeepLink = false
    func processPendingDeepLink() {
        didProcessPendingDeepLink = true
    }
}

// MARK: - Mock Builder Capture Coordinator

final class MockBuilderCaptureCoordinator: BuilderCaptureCoordinating {
    var isActive = false
    private(set) var startedSessions: [CaptureSession] = []
    private(set) var rejections = 0
    private(set) var otherPlatformRejections = 0

    func start(session: CaptureSession) { startedSessions.append(session) }
    func rejectInvalidLink() { rejections += 1 }
    func rejectOtherPlatformLink() { otherPlatformRejections += 1 }
    func stop() {}
    func capture() {}
}

// MARK: - Mock Socket Manager

class MockSocketManager: SocketManaging {

    var isSocketOpened: Bool = false

    var isJoiningSocket: Bool = false

    var didCloseFromError: Bool = false

    var isShutdownState: Bool = false

    var isSocketConnectedWithUnknownChannel: Bool = false

    var onConnect: (() -> Void)?
    func connect() {
        onConnect?()
    }

    var onClose: (() -> Void)?
    func close() {
        isSocketOpened = false
        isJoiningSocket = false
        isShutdownState = false
        onClose?()
    }

    var onRegisterCallback: ((SocketSubscriptionDelegate) -> Void)?
    func registerCallback(_ socketSubscription: SocketSubscriptionDelegate) {
        onRegisterCallback?(socketSubscription)
    }

    var onPublish: ((String, Payload) -> Void)?
    func publish(
        _ eventName: String,
        payload: Payload
    ) {
        onPublish?(eventName, payload)
    }

    struct Request {
        let event: String
        let payload: Payload
        let shouldSend: () -> Bool
        let completion: SocketCompletion?
    }
    var requests: [Request] = []
    var onPublishRequest: ((Request) -> Void)?

    func publish(
        _ eventName: String, payload: Payload, userID: String?,
        shouldSend: @escaping () -> Bool, completion: SocketCompletion?
    ) {
        guard shouldSend() else { return }
        let request = Request(event: eventName, payload: payload, shouldSend: shouldSend, completion: completion)
        requests.append(request)
        onPublish?(eventName, payload)
        onPublishRequest?(request)
    }

    /// Resolve the captured request, matching production's per-push completion rather than a shared notification.
    func completeNext(_ event: String, _ payload: Payload = nil, _ message: Message = Message(), _ success: Bool = true) {
        guard let index = requests.firstIndex(where: { $0.event == event && $0.shouldSend() }) else { return }
        let request = requests.remove(at: index)
        request.completion?(message, success)
    }

}

// MARK: - Mock Analytics Publisher

class MockAnalyticsPublisher: AnalyticsPublishing {
    var onPublish: ((Event) -> Void)?
    func publish(_ event: Event) {
        onPublish?(event)
    }

    var onFlush: (() -> Void)?
    func flush() {
        onFlush?()
    }

    var onResume: (() -> Void)?
    func resume() {
        onResume?()
    }

    var onReset: (() -> Void)?
    func reset() {
        onReset?()
    }

    var onLogout: (() -> Void)?
    func logout() {
        onLogout?()
    }

    var canRequestEvent: Bool = true

    var onPublishInternalSDKEvent: ((SDKEvent) -> Void)?
    func publishInternalSDKEvent(_ sdkEvent: SDKEvent) {
        onPublishInternalSDKEvent?(sdkEvent)
    }

    struct Request {
        let event: SDKEvent
        let shouldSend: () -> Bool
        let completion: SocketCompletion?
    }
    var requests: [Request] = []
    var onPublishRequest: ((Request) -> Void)?

    func publishInternalSDKEvent(
        _ sdkEvent: SDKEvent, shouldSend: @escaping () -> Bool, completion: SocketCompletion?
    ) {
        guard shouldSend() else { return }
        let request = Request(event: sdkEvent, shouldSend: shouldSend, completion: completion)
        requests.append(request)
        onPublishInternalSDKEvent?(sdkEvent)
        onPublishRequest?(request)
    }

    /// Takes `isFakeReload` and returns whether the reload was queued; unset, nothing is queued.
    var onPublishFakeReloadScreenEvent: ((Bool) -> Bool)?
    func publishFakeReloadScreenEvent(isFakeReload: Bool) -> Bool {
        return onPublishFakeReloadScreenEvent?(isFakeReload) ?? false
    }

    var onExperiencePublished: ((ExperienceType, Int) -> Void)?
    func experiencePublished(_ experienceType: ExperienceType, _ experienceId: Int) {
        onExperiencePublished?(experienceType, experienceId)
    }

    var onIsExperienceSeen: ((ExperienceContent) -> Bool)?
    func isExperienceSeen(_ experienceContent: ExperienceContent) -> Bool {
        onIsExperienceSeen?(experienceContent) ?? false
    }

    var onHasQueuedScreenEvent: ((Payload) -> Bool)?
    func hasQueuedScreenEvent(_ answeredPayload: Payload) -> Bool {
        onHasQueuedScreenEvent?(answeredPayload) ?? false
    }

    var isStartSession: Bool = false

    var screenSessionStateMachine: ScreenSessionStateMachine?
}

// MARK: - Mock Storage

class MockStorage: DataStoring {
    var socketURL: String = ""
    var pushToken: String? = ""
    var userId: String = "user-id"
    var anonymousUserId: String = ""
    var temporaryUser: String?
    var appThemeName: String?
    var sessionDate: Date?
    var configurationDate: Date?

    func clean() {
        pushToken = nil
        userId = ""
    }
}

// MARK: - Mock Session Monitor

class MockSessionMonitor: SessionMonitoring {

    var isAppActive: Bool = true

    var onReset: (() -> Void)?
    func reset() {
        onReset?()
    }
}

// MARK: - Mock Push Notification Monitor

class MockPushNotificationMonitor: PushNotificationMonitoring {

    var pushEnabled: Bool = false
    var pushAuthorizationStatus: UNAuthorizationStatus = .notDetermined

    var onConfigureAutomatically: (() -> Void)?
    func configureAutomatically() {
        onConfigureAutomatically?()
    }

    var onSetPushToken: ((Data?) -> Void)?
    func setPushToken(_ deviceToken: Data?) {
        onSetPushToken?(deviceToken)
    }

    var onRefreshPushStatus: (() -> Void)?
    func refreshPushStatus(completion: ((UNAuthorizationStatus) -> Void)?) {
        onRefreshPushStatus?()
        completion?(pushAuthorizationStatus)
    }

    var onDidReceiveNotification: ((UNNotificationResponse) -> Bool)?
    func didReceiveNotification(
        response: UNNotificationResponse, completionHandler: @escaping () -> Void
    ) -> Bool {
        let result = onDidReceiveNotification?(response) ?? false
        if result {
            completionHandler()
        }
        return result
    }
}

// MARK: - Mock Network Monitor

class MockNetworkMonitor: NetworkMonitoring {
    var isNetworkAvailable: Bool = true
    var connectionType: ConnectionType = .wifi
    var isConnectedViaWiFi: Bool { isNetworkAvailable && connectionType == .wifi }
    var isConnectedViaCellular: Bool { isNetworkAvailable && connectionType == .cellular }
    var isReady: Bool = true
    weak var delegate: NetworkMonitoringDelegate?

    var onStartMonitoring: (() -> Void)?
    func startMonitoring() {
        onStartMonitoring?()
    }

    var onStopMonitoring: (() -> Void)?
    func stopMonitoring() {
        onStopMonitoring?()
    }

    var recheckIfOfflineCount = 0
    func recheckIfOffline() {
        recheckIfOfflineCount += 1
    }
}

// MARK: - Mock Offline Events Handler

class MockOfflineEventsHandler: OfflineEventsHandling {
    struct SavedEvent {
        let event: Event
    }

    var shouldSaveOffline: Bool = false
    var hasCachedEvents: Bool = false
    var savedEvents: [SavedEvent] = []
    var savedSDKEvents: [SDKEvent] = []
    var didRestoreEvents = false
    var didClearLocalEvents = false

    /// When true, `restoreEventsFromLocalStorage` holds its completion so a test can
    /// observe the window while the batch is still on the wire. Release it with
    /// `finishRestore()`, which stands in for the batch ACK.
    var holdRestoreCompletion = false
    private var heldRestoreCompletion: (() -> Void)?

    func saveEventToLocalStorage(event: Event) {
        savedEvents.append(SavedEvent(event: event))
    }

    func saveSDKEventToLocalStorage(_ sdkEvent: SDKEvent) {
        savedSDKEvents.append(sdkEvent)
    }

    func restoreEventsFromLocalStorage(completion: (() -> Void)?) {
        didRestoreEvents = true
        // The real handler deletes the rows as it reads them
        hasCachedEvents = false
        guard holdRestoreCompletion else {
            completion?()
            return
        }
        heldRestoreCompletion = completion
    }

    /// Resolves a held restore through the batch request's own completion.
    func finishRestore() {
        let completion = heldRestoreCompletion
        heldRestoreCompletion = nil
        completion?()
    }

    func clearLocalEvents() {
        didClearLocalEvents = true
        // The real handler deletes every row, internal ones included.
        savedEvents.removeAll()
        savedSDKEvents.removeAll()
    }
}

// MARK: - Mock Event Storage

class MockEventStorage: EventStoring {
    var events: [EventStorage] = []
    var didDeleteAllEvents = false

    /// Set to false to stand in for a full store: `saveEvent` then refuses the row the way the
    /// real storage does once a limit is reached. Defaults to true, so no existing test changes.
    var saveEventResult = true

    func saveEvent(_ activity: EventStorage, completion: @escaping (Bool) -> Void) {
        guard saveEventResult else {
            completion(false)
            return
        }
        events.append(activity)
        completion(true)
    }

    func getAllEventsAndDelete(completion: @escaping ([EventStorage]) -> Void) {
        let storedEvents = events
        events.removeAll()
        completion(storedEvents)
    }

    func deleteEvent(_ activity: EventStorage) {
        events.removeAll { $0.requestId == activity.requestId }
    }

    func deleteAllEvents() {
        didDeleteAllEvents = true
        events.removeAll()
    }

    func getStorageStats() -> DatabaseStats {
        let totalSize = events.reduce(Int64(0)) { $0 + Int64($1.sizeBytes) }
        return DatabaseStats(
            eventCount: events.count,
            totalSizeBytes: totalSize,
            maxEventCount: Constants.Database.maxEventCount,
            maxSizeBytes: Constants.Database.maxSizeBytes,
            isCountLimitReached: events.count >= Constants.Database.maxEventCount,
            isSizeLimitReached: totalSize >= Constants.Database.maxSizeBytes
        )
    }

    func hasEvents() -> Bool {
        !events.isEmpty
    }
}

// MARK: - Mock Logger

class MockLogger: Logging {
    var loggedDebugs: [String] = []
    var loggedInfos: [String] = []
    var loggedLogs: [String] = []
    var loggedErrors: [String] = []
    var loggedFaults: [String] = []

    var onDebug: ((StaticString, any CVarArg) -> Void)?
    func debug(_ message: StaticString, _ args: any CVarArg...) {
        let formatted = String(format: String(describing: message), arguments: args)
        loggedDebugs.append(formatted)
        render(message, args)
        onDebug?(message, args)
    }

    var onInfo: ((StaticString, any CVarArg) -> Void)?
    func info(_ message: StaticString, _ args: any CVarArg...) {
        let formatted = String(format: String(describing: message), arguments: args)
        loggedInfos.append(formatted)
        render(message, args)
        onInfo?(message, args)
    }

    var onLog: ((StaticString, any CVarArg) -> Void)?
    func log(_ message: StaticString, _ args: any CVarArg...) {
        let formatted = String(format: String(describing: message), arguments: args)
        loggedLogs.append(formatted)
        render(message, args)
        onLog?(message, args)
    }

    var onError: ((StaticString, any CVarArg) -> Void)?
    func error(_ message: StaticString, _ args: any CVarArg...) {
        let formatted = String(format: String(describing: message), arguments: args)
        loggedErrors.append(formatted)
        render(message, args)
        onError?(message, args)
    }

    var onFault: ((StaticString, any CVarArg) -> Void)?
    func fault(_ message: StaticString, _ args: any CVarArg...) {
        let formatted = String(format: String(describing: message), arguments: args)
        loggedFaults.append(formatted)
        render(message, args)
        onFault?(message, args)
    }

    /// Every line at every level with its arguments filled in, as the device log shows it.
    /// `String(format:)` leaves os_log's `%{public}@` / `%{private}@` unfilled, so the logged* arrays omit them.
    private(set) var renderedLines: [String] = []

    private func render(_ message: StaticString, _ args: [any CVarArg]) {
        var text = "\(message)"
        for arg in args {
            guard let range = text.range(of: #"%(\{(public|private)\})?[@dl]"#, options: .regularExpression) else { break }
            text.replaceSubrange(range, with: "\(arg)")
        }
        renderedLines.append(text)
    }
}

// MARK: - Mock Navigation Delegate

class MockNavigationDelegate: UserpilotNavigationDelegate {
    var onNavigate: ((URL) -> Void)?
    func navigate(to url: URL) {
        onNavigate?(url)
    }
}

// MARK: - Mock SDKEvent

class MockSDKEvent: SDKEvent {
    var eventName: String
    var eventPayload: [String: Any]

    init(eventName: String = "test-event", eventPayload: [String: Any] = [:]) {
        self.eventName = eventName
        self.eventPayload = eventPayload
    }
}

// MARK: - Mock UPExperienceDelegate

class MockUPExperienceDelegate: UIViewController, UPExperienceDelegate {
    var onTriggerClose: ((Bool) -> Void)?

    func triggerCloseExperience(
        manualClose: Bool,
        completion: (() -> Void)?
    ) {
        onTriggerClose?(manualClose)
        completion?()
    }
}

// MARK: - Mock Debugger Manager

class MockDebuggerManager: DebuggerManaging {
    var showCount = 0
    var resetCount = 0
    var hideCount = 0

    func show() {
        showCount += 1
    }

    func reset() {
        resetCount += 1
    }

    func hide() {
        hideCount += 1
    }
}

// MARK: - Mock Socket Subscription

class MockSocketSubscriptionDelegate: SocketSubscriptionDelegate {
    var onSocketClosedCalled: (() -> Void)?
    var onSocketOpenedCalled: (() -> Void)?
    var onSocketEventSentCalled: ((String, [String: Any]?, Message, Bool) -> Void)?
    var onNewMessageCalled: ((Message) -> Void)?

    func onSocketClosed() {
        onSocketClosedCalled?()
    }

    func onSocketOpened() {
        onSocketOpenedCalled?()
    }

    func onSocketEventSent(
        _ event: String, _ payload: [String: Any]?, _ message: Message, _ status: Bool
    ) {
        onSocketEventSentCalled?(event, payload, message, status)
    }

    func onNewMessage(_ message: Message) {
        onNewMessageCalled?(message)
    }
}

// swiftlint:enable all
