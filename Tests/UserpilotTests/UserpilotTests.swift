//
//  UserpilotTests.swift
//  Userpilot SDK
//
//  Created by Motasem Hamed on 02/07/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

// swiftlint:disable all

class UserpilotTests: XCTestCase {
    var userpilot: MockUserpilot!
    var token: String!

    override func setUpWithError() throws {
        token = "NX-\(UUID().uuidString)"
        let config = Userpilot.Config(token: token).defaultInstance(false)
        userpilot = MockUserpilot.make(config: config)
    }

    override func tearDownWithError() throws {
        userpilot = nil
        token = nil
        try super.tearDownWithError()
    }

    // MARK: - Version

    /// Tests that the SDK version string is properly formatted
    func testSdkVersionFormatIsValid() throws {
        // Act
        let version = userpilot.version()

        // Assert
        let tokens = version.split(separator: ".")
        XCTAssertTrue(tokens.count > 2)
        XCTAssertNotNil(Int(tokens[0]))
        XCTAssertNotNil(Int(tokens[1]))
    }

    // MARK: - Identify

    /// Verifies that empty user Id does not trigger identify tracking
    func testIdentify_doesNotTrack_whenUserIdIsEmpty() throws {
        // Arrange
        var trackedUpdates = false
        userpilot.analyticsPublisher.onPublish = { _ in trackedUpdates = true }

        // Act
        userpilot.identify(userId: "", properties: nil)

        // Assert
        XCTAssertFalse(trackedUpdates)
    }

    /// Verifies that a valid user Id triggers identify tracking
    func testIdentify_tracksEvent_whenUserIdIsValid() throws {
        // Arrange
        var trackedEvent: Event?
        userpilot.analyticsPublisher.onPublish = { event in trackedEvent = event }

        // Act
        userpilot.identify(userId: "default-00000")

        // Assert
        let lastUpdate = try XCTUnwrap(trackedEvent)
        guard case let .identify(userId) = lastUpdate.type else {
            return XCTFail("Expected an identify event")
        }
        XCTAssertEqual(userId, "default-00000")
    }

    /// Verifies that user properties and company are passed correctly during identify
    func testIdentify_tracksUserPropertiesAndCompanyCorrectly() throws {
        var published: Event?
        userpilot.analyticsPublisher.onPublish = { published = $0 }

        userpilot.identify(
            userId: "default-00000",
            properties: ["email": "test@mail.com"],
            company: ["id": "1"]
        )

        let event = try XCTUnwrap(published)
        XCTAssertEqual(event.userId, "default-00000")
        XCTAssertEqual(event.properties?["email"] as? String, "test@mail.com")
        XCTAssertEqual(event.company?["id"] as? String, "1")
    }

    // MARK: - Anonymous

    /// Verifies that anonymous Id is prefixed with app token
    func testAnonymous_generatesUserIdWithAppTokenPrefix() throws {
        // Arrange
        var trackedEvent: Event?
        userpilot.analyticsPublisher.onPublish = { event in trackedEvent = event }

        // Act
        userpilot.anonymous()

        // Assert
        let lastUpdate = try XCTUnwrap(trackedEvent)
        guard case let .identify(userId) = lastUpdate.type else {
            return XCTFail("Expected an identify event")
        }
        XCTAssertTrue(userId.hasPrefix(token))
    }
    
    func testAnonymous_generatesUserIdWithAppTokenPrefix_andCachesIt() throws {
        // Arrange
        var trackedEvents: [Event] = []
        userpilot.analyticsPublisher.onPublish = { event in
            trackedEvents.append(event)
        }

        // Act
        userpilot.anonymous() // First call, should generate new ID
        userpilot.anonymous() // Second call, should reuse the same ID

        // Assert
        XCTAssertEqual(trackedEvents.count, 2, "Two identify events should be published")

        let firstEvent = try XCTUnwrap(trackedEvents.first)
        guard case let .identify(firstUserId) = firstEvent.type else {
            return XCTFail("Expected an identify event for first call")
        }
        XCTAssertTrue(firstUserId.hasPrefix(token), "User ID should have app token prefix")

        let secondEvent = try XCTUnwrap(trackedEvents.last)
        guard case let .identify(secondUserId) = secondEvent.type else {
            return XCTFail("Expected an identify event for second call")
        }
        XCTAssertEqual(firstUserId, secondUserId, "Second call should reuse the cached user ID")
    }

    // MARK: - Locale

    /// Re-identifies the cached user with only the trimmed locale code as a user property
    func testLocale_identifiesTheCachedUserWithLocaleCode() throws {
        var published: [Event] = []
        userpilot.analyticsPublisher.onPublish = { published.append($0) }
        userpilot.storage.userId = "user-42"

        userpilot.locale(" ar ")

        XCTAssertEqual(published.count, 1)
        let event = try XCTUnwrap(published.first)
        guard case let .identify(userId) = event.type else {
            return XCTFail("Expected an identify event")
        }
        XCTAssertEqual(userId, "user-42")
        XCTAssertEqual(event.properties as NSDictionary?, ["locale_code": "ar"] as NSDictionary)
        XCTAssertNil(event.company)
    }

    /// Without a cached user there is nobody to attach the locale to
    func testLocale_isIgnored_whenNoUserIsIdentified() {
        var published = false
        userpilot.analyticsPublisher.onPublish = { _ in published = true }
        let logger = MockLogger()
        userpilot.config.logger = logger
        userpilot.storage.userId = ""

        userpilot.locale("ar")

        XCTAssertFalse(published)
        XCTAssertEqual(logger.loggedErrors.filter { $0.contains("Locale needs an identified user") }.count, 1)
    }

    /// A blank locale code is rejected before identify
    func testLocale_isIgnored_whenCodeIsBlank() {
        var published = false
        userpilot.analyticsPublisher.onPublish = { _ in published = true }
        userpilot.storage.userId = "user-42"

        userpilot.locale("   ")

        XCTAssertFalse(published)
    }

    // MARK: - Screen

    /// Verifies that an empty screen name does not trigger screen tracking
    func testScreen_doesNotTrack_whenTitleIsEmpty() throws {
        // Arrange
        var trackedUpdates = false
        userpilot.analyticsPublisher.onPublish = { _ in trackedUpdates = true }

        // Act
        userpilot.screen("")

        // Assert
        XCTAssertFalse(trackedUpdates)
    }

    /// Verifies that a valid screen name is tracked
    func testScreen_tracksEvent_whenTitleIsValid() throws {
        // Arrange
        var trackedEvent: Event?
        userpilot.analyticsPublisher.onPublish = { event in trackedEvent = event }

        // Act
        userpilot.screen("Profile")

        let lastUpdate = try XCTUnwrap(trackedEvent)
        guard case let .screen(title) = lastUpdate.type else {
            return XCTFail("Expected a screen event")
        }

        // Assert
        XCTAssertEqual(title, "Profile")
    }

    func testManualScreenIncludesOnlyBoundedRegisteredComponent() throws {
        var tracked: Event?
        userpilot.analyticsPublisher.onPublish = { tracked = $0 }
        userpilot.screen("/", screenComponent: " Home ")
        let event = try XCTUnwrap(tracked)
        XCTAssertEqual(event.screenTitle, "/")
        XCTAssertEqual(event.properties as? [String: String],
                       ["screen_source": "manual", "screen_component": "Home"])
        userpilot.screen("/", screenComponent: String(repeating: "é", count: 129))
        XCTAssertEqual(tracked?.properties as? [String: String], ["screen_source": "manual"])
    }

    // MARK: - Event

    /// Verifies that an empty event name does not trigger tracking
    func testTrack_doesNotSendEvent_whenNameIsEmpty() throws {
        // Arrange
        var trackedUpdates = false
        userpilot.analyticsPublisher.onPublish = { _ in trackedUpdates = true }

        // Act
        userpilot.track(eventName: "")

        // Assert
        XCTAssertFalse(trackedUpdates)
    }

    /// Verifies that a valid event is tracked with its properties
    func testTrack_sendsEvent_whenNameAndPropertiesAreValid() throws {
        // Arrange
        var trackedEvent: Event?
        userpilot.analyticsPublisher.onPublish = { event in trackedEvent = event }

        // Act
        userpilot.track(eventName: "Added to Cart", properties: ["itemId": "sku_456", "price": 29])

        // Assert
        let lastUpdate = try XCTUnwrap(trackedEvent)
        guard case let .event(title) = lastUpdate.type else {
            return XCTFail("Expected an event")
        }
        XCTAssertEqual(title, "Added to Cart")
        XCTAssertEqual(lastUpdate.properties?["itemId"] as? String, "sku_456")
        XCTAssertEqual(lastUpdate.properties?["price"] as? Int, 29)
    }

    func testDebug_showsThisInstancesDebugger() {
        userpilot.debug()
        XCTAssertEqual(userpilot.debuggerManager.showCount, 1)
    }

    // MARK: - Logout

    /// Verifies logout clears all user-related data and emits logout event
    func testLogout_resetsUserAndEmitsLogoutEvent() throws {
        // Arrange
        var logoutCalled = false
        userpilot.analyticsPublisher.onLogout = { logoutCalled = true }

        // Act
        userpilot.logout()

        // Assert
        XCTAssertTrue(logoutCalled)
        XCTAssertEqual(userpilot.debuggerManager.resetCount, 1)
        XCTAssertNil(userpilot.storage.pushToken)
        XCTAssertEqual(userpilot.storage.userId, "")
    }

    // MARK: - Settings

    /// Settings expose the live identity and device/app diagnostics without restoring a merged profile.
    func testSettings_returnsLiveIdentityAppAndAutoProperties() {
        // Arrange
        userpilot.storage.userId = "default-00000"

        // Act
        let settings = userpilot.settings()

        // Assert
        XCTAssertEqual(settings["Token"] as? String, token)
        XCTAssertEqual(settings["SDK version"] as? String, userpilot.version())

        let user = settings["User"] as? [String: Any]
        XCTAssertEqual(user?["userId"] as? String, "default-00000")
        XCTAssertTrue((user?["properties"] as? [String: Any])?.isEmpty == true)
        XCTAssertTrue((user?["company"] as? [String: Any])?.isEmpty == true)

        let autoProps = settings["Auto properties"] as? [String: Any]
        XCTAssertEqual(autoProps?[AutoPropertyDecorator.osKey] as? String, "iOS")

        let appProps = settings["App properties"] as? [String: Any]
        XCTAssertEqual(appProps?[AutoPropertyDecorator.appNameKey] as? String, Bundle.main.displayName)
    }

    /// Settings keep the logger selected at first use, even if config is changed afterward.
    func testSettings_preservesFirstUseLogger() {
        let firstLogger = MockLogger()
        let laterLogger = MockLogger()
        userpilot.config.logger = firstLogger

        _ = userpilot.settings()
        userpilot.config.logger = laterLogger
        _ = userpilot.settings()

        XCTAssertEqual(firstLogger.loggedDebugs.count, 2)
        XCTAssertTrue(laterLogger.loggedDebugs.isEmpty)
    }

    // MARK: - Trigger Experience

    /// Verifies empty experience Id does not trigger any experience
    func testTriggerExperience_doesNotFire_whenIdIsEmpty() throws {
        // Arrange
        var experienceTriggered = false
        userpilot.experiencesPublisher.onTriggerExperience = { _ in experienceTriggered = true }

        // Act
        userpilot.triggerExperience("")

        // Assert
        XCTAssertFalse(experienceTriggered)
    }

    /// Verifies valid experience Id triggers experience
    func testTriggerExperience_fires_whenIdIsValid() throws {
        // Arrange
        var experienceTriggered = false
        userpilot.experiencesPublisher.onTriggerExperience = { _ in experienceTriggered = true }

        // Act
        userpilot.triggerExperience("EX-1234")

        // Assert
        XCTAssertTrue(experienceTriggered)
    }

    /// Verifies that ending an experience invokes the handler
    func testEndExperience_invokesHandler() throws {
        // Arrange
        var experienceEnded = false
        userpilot.experiencesPublisher.onEndExperience = { _ in experienceEnded = true }

        // Act
        userpilot.endExperience()

        // Assert
        XCTAssertTrue(experienceEnded)
    }

    /// Verifies the app theme title reaches the theme service unchanged
    func testTheme_forwardsTitle() throws {
        // Act
        userpilot.theme("Brand Dark ")

        // Assert
        XCTAssertEqual(userpilot.themeHandler.appThemeNames, ["Brand Dark "])
    }

    /// Verifies a blank app theme title is rejected without touching the selected theme
    func testTheme_isIgnored_whenTitleIsBlank() throws {
        // Act
        userpilot.theme("  ")

        // Assert
        XCTAssertTrue(userpilot.themeHandler.appThemeNames.isEmpty)
        XCTAssertEqual(userpilot.themeHandler.clearAppThemeCount, 0)
    }

    /// Verifies clearing the app theme reaches the theme service
    func testClearTheme_clearsAppTheme() throws {
        // Act
        userpilot.clearTheme()

        // Assert
        XCTAssertEqual(userpilot.themeHandler.clearAppThemeCount, 1)
    }

    // MARK: - Push

    /// Verifies that push token is passed to the push monitor
    func testSetPushToken_passesTokenToPushNotificationMonitor() throws {
        // Arrange
        let token = Data("some-token".utf8)

        let setExpectation = expectation(description: "Token set")
        userpilot.pushNotificationMonitor.onSetPushToken = {
            XCTAssertEqual($0, token)
            setExpectation.fulfill()
        }

        // Act
        userpilot.setPushToken(token)

        // Assert
        waitForExpectations(timeout: 1)
    }

    // MARK: - Memory Management

    /// Verifies deallocation of all injected components using weak references
    func testMemory_allComponentsDeallocatedOnRelease() throws {
        // Arrange
        weak var weakUserpilot: Userpilot?
        weak var weakConfig: Userpilot.Config?
        weak var weakAnalyticsPublishing: AnalyticsPublishing?
        weak var weakDataStoring: DataStoring?
        weak var weakSessionMonitoring: SessionMonitoring?
        weak var weakAutoPropertyDecoration: AutoPropertyDecoratoring?
        weak var weakSocketManager: SocketManaging?
        weak var weakRemoteSource: UserpilotRemoteSourcing?
        weak var weakExperiencesPublisher: ExperiencesPublishing?
        weak var weakLinkOpener: LinkOpening?
        weak var weakThemeHandler: ThemeHandling?
        weak var weakImageLoader: ImageLoading?
        weak var weakPushNotificationMonitor: PushNotificationMonitoring?

        // Act
        autoreleasepool {
            let userpilot = Userpilot(
                config: Userpilot.Config(token: "NX-\(UUID().uuidString)").defaultInstance(false)
            )

            weakUserpilot = userpilot
            weakConfig = userpilot.container.resolve(Userpilot.Config.self)
            weakAnalyticsPublishing = userpilot.container.resolve(AnalyticsPublishing.self)
            weakDataStoring = userpilot.container.resolve(DataStoring.self)
            weakSessionMonitoring = userpilot.container.resolve(SessionMonitoring.self)
            weakAutoPropertyDecoration = userpilot.container.resolve(AutoPropertyDecoratoring.self)
            weakSocketManager = userpilot.container.resolve(SocketManaging.self)
            weakRemoteSource = userpilot.container.resolve(UserpilotRemoteSourcing.self)
            weakExperiencesPublisher = userpilot.container.resolve(ExperiencesPublishing.self)
            weakLinkOpener = userpilot.container.resolve(LinkOpening.self)
            weakThemeHandler = userpilot.container.resolve(ThemeHandling.self)
            weakImageLoader = userpilot.container.resolve(ImageLoading.self)
            weakPushNotificationMonitor = userpilot.container.resolve(PushNotificationMonitoring.self)

            XCTAssertNotNil(weakUserpilot)
        }

        let cleanup = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            weakUserpilot == nil && weakConfig == nil && weakAnalyticsPublishing == nil
                && weakDataStoring == nil && weakSessionMonitoring == nil && weakSocketManager == nil
                && weakExperiencesPublisher == nil && weakPushNotificationMonitor == nil
        }, object: nil)
        wait(for: [cleanup], timeout: 2)

        // Assert
        XCTAssertNil(weakUserpilot)
        XCTAssertNil(weakAnalyticsPublishing)
        XCTAssertNil(weakDataStoring)
        XCTAssertNil(weakSessionMonitoring)
        XCTAssertNil(weakAutoPropertyDecoration)
        XCTAssertNil(weakSocketManager)
        XCTAssertNil(weakRemoteSource)
        XCTAssertNil(weakExperiencesPublisher)
        XCTAssertNil(weakLinkOpener)
        XCTAssertNil(weakThemeHandler)
        XCTAssertNil(weakImageLoader)
        XCTAssertNil(weakPushNotificationMonitor)
        XCTAssertNil(weakConfig)
    }

    /// Verifies DI container is thread-safe during concurrent access
    func testDIContainer_allowsThreadSafeAccess() throws {
        // Arrange
        let dispatchGroup = DispatchGroup()
        let completeExpectation = expectation(description: "multi thread")
        completeExpectation.expectedFulfillmentCount = 100

        // Act
        let container = DIContainer()

        for _ in 0..<100 {
            dispatchGroup.enter()
            DispatchQueue.global().async {
                let dep = Userpilot.Config(token: "<app_token>")
                container.register(Userpilot.Config.self, value: dep)
                _ = container.resolve(Userpilot.Config.self)
                completeExpectation.fulfill()
                dispatchGroup.leave()
            }
        }

        // Assert
        waitForExpectations(timeout: 2)
    }
}

// swiftlint:enable all
