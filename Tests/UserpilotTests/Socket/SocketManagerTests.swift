//
//  SocketManagerTests.swift
//  Userpilot SDK
//
//  Created by Motasem Hamed on 07/07/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

// swiftlint:disable all
final class SocketManagerTests: XCTestCase {

    private var userpilot: MockUserpilot!
    private var socketManager: SocketManager!
    private var subscription: RecordingSocketSubscriptionDelegate!
    private var transports: [FakePhoenixTransport]!
    private var socketEndpoints: [String]!
    private var socketParams: [SwiftPhoenixClientPayload?]!

    override func setUp() {
        super.setUp()
        userpilot = MockUserpilot.make(config: Userpilot.Config(token: "NX-test-token"))
        userpilot.storage.socketURL = "https://socket.example.com/mobile/v1/events/websocket"
        userpilot.storage.userId = "user-1"
        userpilot.sessionMonitor.isAppActive = true
        subscription = RecordingSocketSubscriptionDelegate()
        transports = []
        socketEndpoints = []
        socketParams = []
        socketManager = makeSocketManager()
    }

    override func tearDown() {
        socketManager?.close()
        drainMainQueue()
        socketManager = nil
        subscription = nil
        transports = nil
        socketEndpoints = nil
        socketParams = nil
        userpilot = nil
        super.tearDown()
    }

    func testInitialStateIsClosed() {
        XCTAssertFalse(socketManager.isSocketOpened)
        XCTAssertFalse(socketManager.isJoiningSocket)
        XCTAssertFalse(socketManager.didCloseFromError)
        XCTAssertFalse(socketManager.isShutdownState)
    }

    func testConnectWithEmptyTokenDoesNotFetchSettingsOrCreateSocket() {
        userpilot = MockUserpilot.make(config: Userpilot.Config(token: ""))
        userpilot.storage.socketURL = "https://socket.example.com/mobile/v1/events/websocket"
        userpilot.storage.userId = "user-1"
        userpilot.remoteSource.onFetchSettings = { _ in
            XCTFail("SocketManager should not fetch settings when token is empty")
        }
        socketManager = makeSocketManager()

        socketManager.connect()
        drainMainQueue()

        XCTAssertTrue(transports.isEmpty)
        XCTAssertFalse(socketManager.isJoiningSocket)
        XCTAssertFalse(socketManager.isSocketOpened)
    }

    func testConnectWithEmptyUserIdDoesNotFetchSettingsOrCreateSocket() {
        userpilot.storage.userId = ""
        userpilot.remoteSource.onFetchSettings = { _ in
            XCTFail("SocketManager should not fetch settings when user id is empty")
        }
        socketManager = makeSocketManager()

        socketManager.connect()
        drainMainQueue()

        XCTAssertTrue(transports.isEmpty)
        XCTAssertFalse(socketManager.isJoiningSocket)
        XCTAssertFalse(socketManager.isSocketOpened)
    }

    func testConnectFetchesSettingsOnlyOnceWhileFetchIsInFlight() {
        var fetchCount = 0
        var completions = [(Result<Void, RemoteSourceError>) -> Void]()
        userpilot.remoteSource.onFetchSettings = { completion in
            fetchCount += 1
            completions.append(completion)
        }
        socketManager = makeSocketManager()

        socketManager.connect()
        socketManager.connect()
        drainMainQueue()

        XCTAssertEqual(fetchCount, 1)
        XCTAssertTrue(transports.isEmpty)

        completions.first?(.success(()))
        drainMainQueue()

        XCTAssertEqual(transports.count, 1)
    }

    func testConnectAfterSettingsFailureCanRetry() {
        var fetchCount = 0
        userpilot.remoteSource.onFetchSettings = { completion in
            fetchCount += 1
            completion(.failure(.networkError("offline")))
        }
        socketManager = makeSocketManager()

        socketManager.connect()
        drainMainQueue()
        socketManager.connect()
        drainMainQueue()

        XCTAssertEqual(fetchCount, 2)
        XCTAssertTrue(transports.isEmpty)
    }

    func testSuccessfulJoinOpensSocketAndNotifiesSubscribers() throws {
        socketManager.registerCallback(subscription)

        let transport = try openAndJoinSocket()

        XCTAssertTrue(socketManager.isSocketOpened)
        XCTAssertFalse(socketManager.isJoiningSocket)
        XCTAssertEqual(subscription.openCount, 1)
        XCTAssertEqual(transport.connectCallCount, 1)
        XCTAssertEqual(socketEndpoints.last, userpilot.storage.socketURL)
        XCTAssertEqual(socketParams.last??[Constants.Socket.tokenKey] as? String, "NX-test-token")
        XCTAssertEqual(socketParams.last??[Constants.Socket.userIdKey] as? String, "user-1")
        XCTAssertNotNil(socketParams.last??[Constants.Socket.autoPropertiesKey] as? String)
        XCTAssertNotNil(socketParams.last??[Constants.Socket.appPropertiesKey] as? String)
    }

    func testSlowHandshakeLeavesFullJoinWindowAndDeliversPendingIdentify() throws {
        let clock = useManualSocketClock()
        userpilot.storage.userId = ""
        userpilot.container.register(SocketManaging.self, value: try XCTUnwrap(socketManager))
        let analytics = AnalyticsPublisher(container: userpilot.container)
        analytics.testPublish(Event(type: .identify("new-user")))
        drainMainQueue()
        let transport = try XCTUnwrap(transports.last)

        clock.advance(by: 12)
        drainMainQueue()
        XCTAssertEqual(transport.readyState, .connecting)
        XCTAssertTrue(transport.sentPushes.isEmpty)

        transport.open()
        drainMainQueue()
        transport.open() // A duplicate transport notification must not submit a second join.
        drainMainQueue()
        XCTAssertEqual(transport.sentPushes.map(\.event), [ChannelEvent.join])
        let join = try XCTUnwrap(transport.lastSentPush(event: ChannelEvent.join))
        clock.advance(by: 9)
        drainMainQueue()
        XCTAssertFalse(socketManager.isSocketOpened)
        XCTAssertNil(transport.lastSentPush(event: Constants.Event.identifyEvent))

        transport.reply(to: join, status: Constants.Socket.successKey)
        drainMainQueue()
        analytics.testSettle()
        let identify = try XCTUnwrap(transport.lastSentPush(event: Constants.Event.identifyEvent))
        transport.reply(to: identify, status: Constants.Socket.successKey)
        drainMainQueue()
        analytics.testSettle()
        XCTAssertTrue(analytics.mockGetEventsToFlush().isEmpty)
        clock.advance(by: 30) // Neither completed deadline can end this connection.
        drainMainQueue()
        XCTAssertTrue(socketManager.isSocketOpened)
        XCTAssertEqual(transport.disconnectCallCount, 0)
    }

    func testHandshakeTimeoutReleasesAttemptWithoutSendingJoin() throws {
        let clock = useManualSocketClock()
        let logger = recordSocketErrors()
        socketManager.registerCallback(subscription)
        socketManager.connect()
        drainMainQueue()
        let transport = try XCTUnwrap(transports.last)

        clock.advance(by: 29)
        drainMainQueue()
        XCTAssertTrue(socketManager.isJoiningSocket)
        XCTAssertEqual(subscription.closeCount, 0)
        clock.advance(by: 1)
        drainMainQueue()
        XCTAssertTrue(socketManager.didCloseFromError)
        XCTAssertTrue(transport.sentPushes.isEmpty)
        XCTAssertEqual(transport.disconnectCallCount, 1)
        XCTAssertEqual(subscription.closeCount, 1)
        XCTAssertEqual(logger.loggedErrors.filter { $0.contains("timed out") }, ["⏱️ WebSocket connection timed out"])
        _ = try openAndJoinSocket()
        XCTAssertEqual(transports.count, 2)
        XCTAssertTrue(socketManager.isSocketOpened)
    }

    func testJoinWithoutReplyTimesOutTenSecondsAfterTransportOpens() throws {
        let clock = useManualSocketClock()
        let logger = recordSocketErrors()
        socketManager.registerCallback(subscription)
        socketManager.connect()
        drainMainQueue()
        let transport = try XCTUnwrap(transports.last)
        clock.advance(by: 12)
        drainMainQueue()
        transport.open()
        drainMainQueue()
        let join = try XCTUnwrap(transport.lastSentPush(event: ChannelEvent.join))
        clock.advance(by: 9)
        drainMainQueue()
        XCTAssertEqual(subscription.closeCount, 0)
        clock.advance(by: 1)
        drainMainQueue()
        XCTAssertEqual(subscription.closeCount, 1)
        XCTAssertTrue(socketManager.didCloseFromError)
        XCTAssertEqual(logger.loggedErrors.filter { $0.contains("timed out") }, ["⏱️ SOCKET channel join timed out"])
        transport.reply(to: join, status: Constants.Socket.successKey)
        drainMainQueue()
        XCTAssertEqual(subscription.openCount, 0)
    }

    func testLateTransportOpenAfterUserSwitchCannotJoinOrExpireReplacement() throws {
        let clock = useManualSocketClock()
        socketManager.registerCallback(subscription)
        socketManager.connect()
        drainMainQueue()
        let oldTransport = try XCTUnwrap(transports.first)
        let oldSocket = try XCTUnwrap(oldTransport.delegate as? Socket)
        let oldOpenCallbacks = oldSocket.stateChangeCallbacks.open.copy().map(\.callback)
        clock.advance(by: 12)
        drainMainQueue()
        socketManager.close()
        drainMainQueue()
        userpilot.storage.userId = "user-2"
        socketManager.connect()
        drainMainQueue()
        let replacement = try XCTUnwrap(transports.last)

        oldOpenCallbacks.forEach { $0.call(nil) }
        clock.advance(by: 18) // The original handshake deadline elapsed; the new one has time left.
        drainMainQueue()
        XCTAssertTrue(oldTransport.sentPushes.isEmpty)
        XCTAssertTrue(replacement.sentPushes.isEmpty)
        XCTAssertTrue(socketManager.isJoiningSocket)
        replacement.open()
        drainMainQueue()
        let join = try XCTUnwrap(replacement.lastSentPush(event: ChannelEvent.join))
        replacement.reply(to: join, status: Constants.Socket.successKey)
        drainMainQueue()
        XCTAssertTrue(socketManager.isSocketOpened)
        XCTAssertEqual(subscription.openCount, 1)
        XCTAssertEqual(subscription.closeCount, 1)
    }

    func testIncomingMessagesIgnoresInvalidAndPublishesValidMessages() throws {
        socketManager.registerCallback(subscription)
        let transport = try openAndJoinSocket()

        transport.receive(
            topic: "phoenix",
            event: "server_event",
            payload: ["request_type": "ignored"]
        )
        drainMainQueue()
        XCTAssertTrue(subscription.messages.isEmpty)

        transport.receive(
            topic: Constants.Socket.channelTopic,
            event: "server_event",
            payload: ["request_type": "valid_message"]
        )
        drainMainQueue()

        XCTAssertEqual(subscription.messages.count, 1)
        XCTAssertEqual(subscription.messages.last?.event, "server_event")
        XCTAssertEqual(subscription.messages.last?.resolvedEvent, "valid_message")
    }

    func testPublishSuccessNotifiesSubscribersWithResolvedEvent() throws {
        socketManager.registerCallback(subscription)
        let transport = try openAndJoinSocket()

        socketManager.publish("track", payload: ["metadata": ["name": "Button clicked"]])
        drainMainQueue()
        let push = try XCTUnwrap(transport.lastSentPush(event: "track"))

        transport.reply(
            to: push,
            status: Constants.Socket.successKey,
            response: ["request_type": "resolved_track"]
        )
        drainMainQueue()

        let sentEvent = try XCTUnwrap(subscription.sentEvents.last)
        XCTAssertEqual(sentEvent.event, "resolved_track")
        XCTAssertTrue(sentEvent.status)
        XCTAssertEqual(sentEvent.payload?["metadata"] as? [String: String], ["name": "Button clicked"])
        XCTAssertEqual(sentEvent.message.resolvedEvent, "resolved_track")
    }

    func testProtocolConveniencePublishPreservesItsCompletion() throws {
        let transport = try openAndJoinSocket()
        let service: SocketManaging = socketManager
        var replies = 0
        service.publish("track", payload: ["event_name": "Purchase"], shouldSend: { true }, completion: { _, success in
            XCTAssertTrue(success)
            replies += 1
        })
        drainMainQueue()
        let push = try XCTUnwrap(transport.lastSentPush(event: "track"))
        transport.reply(to: push, status: Constants.Socket.successKey)
        drainMainQueue()
        XCTAssertEqual(replies, 1)
    }

    func testProtocolConveniencePublishPreservesCancellationPredicate() throws {
        let transport = try openAndJoinSocket()
        let service: SocketManaging = socketManager
        service.publish("track", payload: nil, shouldSend: { false }, completion: { _, _ in
            XCTFail("Cancelled submission must not deliver a response")
        })
        drainMainQueue()
        XCTAssertNil(transport.lastSentPush(event: "track"))
    }

    func testPublishErrorNotifiesSubscribersWithOriginalEventName() throws {
        socketManager.registerCallback(subscription)
        let transport = try openAndJoinSocket()

        socketManager.publish("track", payload: ["metadata": ["name": "Button clicked"]])
        drainMainQueue()
        let push = try XCTUnwrap(transport.lastSentPush(event: "track"))

        transport.reply(to: push, status: Constants.Socket.errorKey)
        drainMainQueue()

        let sentEvent = try XCTUnwrap(subscription.sentEvents.last)
        XCTAssertEqual(sentEvent.event, "track")
        XCTAssertFalse(sentEvent.status)
    }

    func testPublishTimeoutNotifiesSubscribersWithFailure() throws {
        socketManager.registerCallback(subscription)
        let transport = try openAndJoinSocket()

        socketManager.publish("track", payload: ["metadata": ["name": "Button clicked"]])
        drainMainQueue()
        let push = try XCTUnwrap(transport.lastSentPush(event: "track"))

        transport.reply(to: push, status: Constants.Socket.timeoutKey)
        drainMainQueue()

        let sentEvent = try XCTUnwrap(subscription.sentEvents.last)
        XCTAssertEqual(sentEvent.event, "track")
        XCTAssertFalse(sentEvent.status)
    }

    func testPublishWithoutChannelNotifiesSubscribersWithFailure() throws {
        socketManager.registerCallback(subscription)
        let payload: Payload = ["event_name": "Purchase"]

        socketManager.publish("track", payload: payload)
        drainMainQueue()

        XCTAssertTrue(transports.isEmpty)
        XCTAssertEqual(subscription.sentEvents.count, 1)
        let sentEvent = try XCTUnwrap(subscription.sentEvents.first)
        XCTAssertEqual(sentEvent.event, "track")
        XCTAssertEqual(sentEvent.payload?["event_name"] as? String, "Purchase")
        XCTAssertFalse(sentEvent.status)
        XCTAssertEqual(sentEvent.message.status, Constants.Socket.errorKey)
    }

    func testPublishWithoutChannelSuppressesFailureWhenAppIsInactive() {
        socketManager.registerCallback(subscription)
        userpilot.sessionMonitor.isAppActive = false

        socketManager.publish("track", payload: nil)
        drainMainQueue()

        XCTAssertTrue(subscription.sentEvents.isEmpty)
    }

    func testPublishResolutionIsSuppressedWhenAppIsInactive() throws {
        socketManager.registerCallback(subscription)
        let transport = try openAndJoinSocket()
        userpilot.sessionMonitor.isAppActive = false

        socketManager.publish("track", payload: ["metadata": ["name": "Button clicked"]])
        drainMainQueue()
        let push = try XCTUnwrap(transport.lastSentPush(event: "track"))

        transport.reply(
            to: push,
            status: Constants.Socket.successKey,
            response: ["request_type": "resolved_track"]
        )
        drainMainQueue()

        XCTAssertTrue(subscription.sentEvents.isEmpty)
    }

    /// The sender's in-flight send would otherwise wait for a socket close that may never come.
    func testAReplyAfterTheAppResignsActive_stillCompletesItsSend() throws {
        socketManager.registerCallback(subscription)
        let transport = try openAndJoinSocket()
        var replies: [Bool] = []
        socketManager.publish(
            "track", payload: nil, userID: nil, shouldSend: { true }, completion: { replies.append($1) }
        )
        drainMainQueue()
        let push = try XCTUnwrap(transport.lastSentPush(event: "track"))

        userpilot.sessionMonitor.isAppActive = false
        transport.reply(to: push, status: Constants.Socket.successKey)
        drainMainQueue()

        XCTAssertEqual(replies, [true])
        XCTAssertTrue(subscription.sentEvents.isEmpty)
    }

    func testAPushThatCannotBeCreatedWhileInactive_stillFailsItsSend() {
        userpilot.sessionMonitor.isAppActive = false
        var replies: [Bool] = []

        socketManager.publish(
            "track", payload: nil, userID: nil, shouldSend: { true }, completion: { replies.append($1) }
        )
        drainMainQueue()

        XCTAssertEqual(replies, [false])
    }

    func testPublishResolutionIsSuppressedDuringShutdown() throws {
        socketManager.registerCallback(subscription)
        let transport = try openAndJoinSocket()

        socketManager.publish("track", payload: ["metadata": ["name": "Button clicked"]])
        drainMainQueue()
        let push = try XCTUnwrap(transport.lastSentPush(event: "track"))

        socketManager.close()
        drainMainQueue()
        transport.reply(
            to: push,
            status: Constants.Socket.successKey,
            response: ["request_type": "resolved_track"]
        )
        drainMainQueue()

        XCTAssertTrue(subscription.sentEvents.isEmpty)
    }

    func testCloseDisconnectsTransportAndNotifiesSubscribers() throws {
        socketManager.registerCallback(subscription)
        let transport = try openAndJoinSocket()
        let expectation = expectation(description: "Socket closed")
        subscription.onClose = { expectation.fulfill() }

        socketManager.close()
        drainMainQueue()

        wait(for: [expectation], timeout: 1.0)
        XCTAssertEqual(subscription.closeCount, 1)
        XCTAssertEqual(transport.disconnectCallCount, 1)
        XCTAssertFalse(socketManager.isSocketOpened)
    }

    func testRepeatedConnectWhileJoinedKeepsOneTransport() throws {
        _ = try openAndJoinSocket()
        socketManager.connect()
        socketManager.connect()
        drainMainQueue()
        XCTAssertEqual(transports.count, 1)
        XCTAssertTrue(socketManager.isSocketOpened)
    }

    func testCloseCompletesEvenWhenNoConnectionExists() {
        var completed = 0
        socketManager.close { completed += 1 }
        drainMainQueue()
        XCTAssertEqual(completed, 1)
        XCTAssertFalse(socketManager.isSocketOpened)
    }

    func testStaleSettingsResultCannotCreateTransportAfterUserSwitch() throws {
        var callbacks: [(Result<Void, RemoteSourceError>) -> Void] = []
        userpilot.remoteSource.onFetchSettings = { callbacks.append($0) }
        socketManager.connect()
        drainMainQueue()
        socketManager.close()
        drainMainQueue()
        userpilot.storage.userId = "user-2"
        socketManager.connect()
        drainMainQueue()
        XCTAssertEqual(callbacks.count, 2)
        callbacks[0](.success(()))
        drainMainQueue()
        XCTAssertTrue(transports.isEmpty)
        callbacks[1](.success(()))
        drainMainQueue()
        XCTAssertEqual(transports.count, 1)
        XCTAssertEqual(socketParams.last??[Constants.Socket.userIdKey] as? String, "user-2")
    }

    func testOldConnectionReplyCannotCompleteNewConnectionRequest() throws {
        let oldTransport = try openAndJoinSocket()
        var oldReplyCount = 0
        let service: SocketManaging = socketManager
        service.publish("track", payload: nil, shouldSend: { true }, completion: { _, _ in oldReplyCount += 1 })
        drainMainQueue()
        let oldPush = try XCTUnwrap(oldTransport.lastSentPush(event: "track"))
        socketManager.close()
        drainMainQueue()
        userpilot.storage.userId = "user-2"
        let newTransport = try openAndJoinSocket()
        var newReplyCount = 0
        service.publish("track", payload: nil, shouldSend: { true }, completion: { _, _ in newReplyCount += 1 })
        drainMainQueue()
        oldTransport.reply(to: oldPush, status: Constants.Socket.successKey)
        drainMainQueue()
        XCTAssertEqual(oldReplyCount, 0)
        XCTAssertEqual(newReplyCount, 0)
        XCTAssertTrue(socketManager.isSocketOpened)
        let newPush = try XCTUnwrap(newTransport.lastSentPush(event: "track"))
        newTransport.reply(to: newPush, status: Constants.Socket.successKey)
        drainMainQueue()
        XCTAssertEqual(newReplyCount, 1)
    }

    func testPhoenixLogger_isInstalledOnlyWhileSDKLoggingIsEnabled() throws {
        XCTAssertNil(try connectedSocket(loggingEnabled: false).logger,
                     "Without SDK logging, Phoenix must not render each push payload into a log line")
        XCTAssertNotNil(try connectedSocket(loggingEnabled: true).logger)
    }

    private func connectedSocket(loggingEnabled: Bool) throws -> Socket {
        userpilot = MockUserpilot.make(
            config: Userpilot.Config(token: "NX-test-token").logging(enabled: loggingEnabled))
        userpilot.storage.socketURL = "https://socket.example.com/mobile/v1/events/websocket"
        userpilot.storage.userId = "user-1"
        var created: Socket?
        socketManager = SocketManager(container: userpilot.container) { endpoint, params in
            let socket = Socket(endPoint: endpoint, transport: { _ in FakePhoenixTransport() }, paramsClosure: { params })
            created = socket
            return socket
        }
        socketManager.connect()
        drainMainQueue()
        return try XCTUnwrap(created)
    }

    private func makeSocketManager() -> SocketManager {
        return SocketManager(container: userpilot.container) { [weak self] endpoint, params in
            let transport = FakePhoenixTransport()
            self?.transports.append(transport)
            self?.socketEndpoints.append(endpoint)
            self?.socketParams.append(params)
            let socket = Socket(
                endPoint: endpoint,
                transport: { _ in transport },
                paramsClosure: { params }
            )
            socket.heartbeatInterval = 60.0
            return socket
        }
    }

    private func useManualSocketClock() -> ManualSocketClock {
        let previous = TimerQueue.main
        let clock = ManualSocketClock()
        TimerQueue.main = clock
        addTeardownBlock { TimerQueue.main = previous }
        return clock
    }

    private func recordSocketErrors() -> MockLogger {
        userpilot.config.logger = userpilot.mockLogger
        socketManager = makeSocketManager()
        return userpilot.mockLogger
    }

    /// Yields one main-queue turn.
    ///
    /// `SocketManager` serializes all Phoenix lifecycle work onto the main queue (see `openSocket`),
    /// so the socket and transport are created a turn after `connect()` returns. The main queue is
    /// FIFO, so once this block runs the deferred lifecycle work has already run.
    private func drainMainQueue(
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        // Connect may synchronously fetch settings, whose result schedules a second owner turn.
        for _ in 0..<2 {
            let drained = expectation(description: "socket main queue drained")
            DispatchQueue.main.async { drained.fulfill() }
            wait(for: [drained], timeout: 1.0)
        }
    }

    private func openAndJoinSocket(
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> FakePhoenixTransport {
        socketManager.connect()
        drainMainQueue(file: file, line: line)
        let transport = try XCTUnwrap(transports.last, file: file, line: line)
        transport.open()
        drainMainQueue()
        let joinPush = try XCTUnwrap(
            transport.lastSentPush(event: ChannelEvent.join),
            "Expected channel join push",
            file: file,
            line: line
        )
        transport.reply(to: joinPush, status: Constants.Socket.successKey)
        drainMainQueue()
        return transport
    }
}

// swiftlint:enable all
