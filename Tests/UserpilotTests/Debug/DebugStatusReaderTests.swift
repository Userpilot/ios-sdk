//
//  DebugStatusReaderTests.swift
//  Userpilot SDK
//
//  The Status section's live values: the socket's state, the scheme registration and the deep-link test. The
//  5 s timeout runs on a recorded scheduler, so no test waits.
//

import XCTest
@testable import Userpilot

final class DebugStatusReaderTests: XCTestCase {

    private var socket: MockSocketManager!
    private var scheduler: RecordingScheduler!
    private var opener: RecordingOpener!
    private var reader: DebugStatusReader!

    override func setUp() {
        super.setUp()
        socket = MockSocketManager()
        scheduler = RecordingScheduler()
        opener = RecordingOpener()
        reader = makeReader(token: "STG-NX-AbC123")
    }

    override func tearDown() {
        reader = nil
        opener = nil
        scheduler = nil
        socket = nil
        super.tearDown()
    }

    func testConnection_forEachSocketPhase_readsConnectedConnectingOrDisconnected() {
        socket.isSocketOpened = true
        XCTAssertEqual(reader.connection, .connected)

        socket.isSocketOpened = false
        socket.isJoiningSocket = true
        XCTAssertEqual(reader.connection, .connecting)

        // Idle, closing and failed sockets.
        socket.isJoiningSocket = false
        XCTAssertEqual(reader.connection, .disconnected)
    }

    func testScheme_isTheTokenInLowercaseWithTheStagingPrefixKept() {
        XCTAssertEqual(reader.scheme, "userpilot-stg-nx-abc123")
    }

    func testIsSchemeRegistered_whenAURLTypeListsTheScheme_inAnyCase() {
        let info: [String: Any] = ["CFBundleURLTypes": [
            ["CFBundleURLSchemes": ["myapp"]],
            ["CFBundleURLName": "userpilot", "CFBundleURLSchemes": ["Userpilot-STG-NX-AbC123"]]
        ]]

        XCTAssertTrue(makeReader(token: "STG-NX-AbC123", info: info).isSchemeRegistered())
    }

    func testIsSchemeRegistered_whenNoURLTypeListsTheScheme_isFalse() {
        let otherAccount: [String: Any] = ["CFBundleURLTypes": [["CFBundleURLSchemes": ["userpilot-nx-abc123"]]]]
        let malformed: [String: Any] = ["CFBundleURLTypes": "userpilot-stg-nx-abc123"]

        XCTAssertFalse(makeReader(token: "STG-NX-AbC123", info: otherAccount).isSchemeRegistered())
        XCTAssertFalse(makeReader(token: "STG-NX-AbC123", info: malformed).isSchemeRegistered())
        XCTAssertFalse(makeReader(token: "STG-NX-AbC123", info: [:]).isSchemeRegistered())
        XCTAssertFalse(makeReader(token: "STG-NX-AbC123", info: nil).isSchemeRegistered())
    }

    func testStartDeepLinkCheck_opensThisAccountsDebuggerCheckLink() throws {
        reader.startDeepLinkCheck()

        XCTAssertEqual(reader.deepLinkCheck, .testing)
        let link = try XCTUnwrap(opener.urls.first)
        XCTAssertEqual(opener.urls.count, 1)
        XCTAssertEqual(link.scheme, "userpilot-stg-nx-abc123")
        XCTAssertEqual(link.host, "sdk")
        XCTAssertEqual(link.pathComponents.dropFirst().first, "debugger_check")
        XCTAssertFalse(nonce(link).isEmpty)
        XCTAssertEqual(scheduler.delays, [5])
    }

    func testStartDeepLinkCheck_handlerOfTheOpenedLinkMatchesIt() throws {
        reader.startDeepLinkCheck()
        let link = try XCTUnwrap(opener.urls.first)

        XCTAssertEqual(
            DeepLinkHandler.Action(url: link, token: "STG-NX-AbC123"),
            .debuggerCheck(nonce: nonce(link))
        )
    }

    func testDeepLinkCheck_whenItsNonceArrivesBeforeTheTimeout_passes() {
        reader.startDeepLinkCheck()

        reader.receiveDeepLinkCheck(nonce(opener.urls[0]))
        XCTAssertEqual(reader.deepLinkCheck, .passed)

        scheduler.fireAll()
        XCTAssertEqual(reader.deepLinkCheck, .passed)
    }

    func testDeepLinkCheck_whenItsNonceDoesNotArriveIn5Seconds_failsAndALateOneChangesNothing() {
        reader.startDeepLinkCheck()
        XCTAssertEqual(reader.deepLinkCheck, .testing)

        scheduler.fireAll()
        XCTAssertEqual(reader.deepLinkCheck, .failed)

        reader.receiveDeepLinkCheck(nonce(opener.urls[0]))
        XCTAssertEqual(reader.deepLinkCheck, .failed)
    }

    func testDeepLinkCheck_onlyTheRunningTestsNoncePassesIt() {
        reader.startDeepLinkCheck()
        reader.startDeepLinkCheck()
        let older = nonce(opener.urls[0])
        let newer = nonce(opener.urls[1])

        reader.receiveDeepLinkCheck(older)
        reader.receiveDeepLinkCheck("not-a-nonce")
        XCTAssertEqual(reader.deepLinkCheck, .testing)
        // The older test's timeout passes; the newer test still runs.
        scheduler.fire(0)
        XCTAssertEqual(reader.deepLinkCheck, .testing)

        reader.receiveDeepLinkCheck(newer)
        XCTAssertEqual(reader.deepLinkCheck, .passed)
    }

    func testDeepLinkCheck_eachSDKInstanceAcceptsOnlyItsOwnNonce() {
        let other = makeReader(token: "NX-OTHER")
        reader.startDeepLinkCheck()

        other.receiveDeepLinkCheck(nonce(opener.urls[0]))

        XCTAssertEqual(other.deepLinkCheck, .notRun)
        XCTAssertEqual(reader.deepLinkCheck, .testing)
    }

    func testDeepLinkCheck_whenTheLinkCannotBeOpened_failsAtOnce() {
        opener.result = false

        reader.startDeepLinkCheck()

        XCTAssertEqual(reader.deepLinkCheck, .failed)
    }

    func testDeepLinkCheck_whenTheNonceArrivesOnAnotherThread_passesAndNotifiesOnMain() {
        let notified = expectation(description: "change delivered on main")
        let sut: DebugStatusReader = reader
        sut.startDeepLinkCheck()
        sut.onDeepLinkCheckChange = { [weak sut] in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertEqual(sut?.deepLinkCheck, .passed)
            notified.fulfill()
        }
        let received = nonce(opener.urls[0])

        DispatchQueue.global().async { [weak sut] in
            sut?.receiveDeepLinkCheck(received)
        }

        wait(for: [notified], timeout: 2)
    }

    private func makeReader(token: String, info: [String: Any]? = nil) -> DebugStatusReader {
        DebugStatusReader(
            token: token,
            socket: socket,
            infoDictionary: info,
            openURL: opener.open,
            schedule: scheduler.schedule
        )
    }

    private func nonce(_ link: URL) -> String {
        link.pathComponents.count == 3 ? link.pathComponents[2] : ""
    }
}

/// Records scheduled work so a test runs it without waiting.
private final class RecordingScheduler {
    private(set) var delays: [TimeInterval] = []
    private var works: [() -> Void] = []

    func schedule(_ delay: TimeInterval, _ work: @escaping () -> Void) {
        delays.append(delay)
        works.append(work)
    }

    func fire(_ index: Int) {
        works[index]()
    }

    func fireAll() {
        works.forEach { $0() }
    }
}

/// Records the opened links and reports `result` for each.
private final class RecordingOpener {
    private(set) var urls: [URL] = []
    var result = true

    func open(_ url: URL, _ completion: @escaping (Bool) -> Void) {
        urls.append(url)
        completion(result)
    }
}
