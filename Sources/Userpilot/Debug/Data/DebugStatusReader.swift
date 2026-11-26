//
//  DebugStatusReader.swift
//  Userpilot SDK
//
//  Created by Userpilot on 26/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Live values for the debugger's Status section, and its deep-link test.
//

import UIKit

/// Runs `work` after `delay` seconds; injected so tests fire it without waiting.
internal typealias DebugScheduling = (_ delay: TimeInterval, _ work: @escaping () -> Void) -> Void

/// The debugger's schedulers.
internal enum DebugScheduler {
    /// Runs the work on main after the delay.
    static let main: DebugScheduling = { delay, work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}

/// Live values for the debugger's Status section, and its deep-link test.
internal protocol DebugStatusReading: AnyObject {

    /// The account's URL scheme: `userpilot-` and the token in lowercase, staging prefix kept.
    var scheme: String { get }

    /// The socket's state now.
    var connection: DebugConnectionState { get }

    /// The deep-link test's state; `.notRun` until the first test.
    var deepLinkCheck: DebugDeepLinkCheckState { get }

    /// Called on main after `deepLinkCheck` changes. Main thread only; the open panel sets it and clears it.
    var onDeepLinkCheckChange: (() -> Void)? { get set }

    /// True when one of the app's URL types (`CFBundleURLTypes`) lists `scheme`.
    func isSchemeRegistered() -> Bool

    /// Opens `<scheme>://sdk/debugger_check/<nonce>` with a new nonce. The test passes when the app hands that link
    /// to the SDK, which calls `receiveDeepLinkCheck(_:)`, within 5 s; it fails after that, or at once when the link
    /// can't be opened. Main thread only.
    func startDeepLinkCheck()

    /// A test link reached this instance's deep-link handler; only the running test's nonce passes it. Any thread.
    func receiveDeepLinkCheck(_ nonce: String)
}

/// Registered for `DebugStatusReading` in each SDK instance's container, so each instance tests its own scheme and
/// accepts only its own nonce. The host app may pass the test link on any thread, so the running test's nonce and
/// state change under `lock`; observers hear about it on main.
internal final class DebugStatusReader: DebugStatusReading {

    // MARK: Nested Types

    private enum Constants {
        static let deepLinkTimeout: TimeInterval = 5
        static let urlTypesKey = "CFBundleURLTypes"
        static let urlSchemesKey = "CFBundleURLSchemes"
        static let host = "sdk"
    }

    /// The route the test link takes: `<scheme>://sdk/debugger_check/<nonce>`.
    static let checkRoute = "debugger_check"

    // MARK: Properties

    let scheme: String
    var onDeepLinkCheckChange: (() -> Void)?

    private weak var socket: SocketManaging?
    private let infoDictionary: [String: Any]?
    private let openURL: (URL, @escaping (Bool) -> Void) -> Void
    private let schedule: DebugScheduling
    private let lock = NSLock()
    /// The running test's nonce; nil when none is running. Guarded by `lock`.
    private var pendingNonce: String?
    /// Guarded by `lock`.
    private var check = DebugDeepLinkCheckState.notRun

    // MARK: Initialization

    init(
        token: String,
        socket: SocketManaging?,
        infoDictionary: [String: Any]? = Bundle.main.infoDictionary,
        openURL: @escaping (URL, @escaping (Bool) -> Void) -> Void = { url, completion in
            UIApplication.shared.open(url, options: [:], completionHandler: completion)
        },
        schedule: @escaping DebugScheduling = DebugScheduler.main
    ) {
        self.scheme = DebugConfigSnapshotFactory.defaultScheme(for: token)
        self.socket = socket
        self.infoDictionary = infoDictionary
        self.openURL = openURL
        self.schedule = schedule
    }

    convenience init(container: DIContainer) {
        self.init(
            token: container.resolve(Userpilot.Config.self).token,
            socket: container.resolve(SocketManaging.self)
        )
    }

    // MARK: DebugStatusReading

    var connection: DebugConnectionState {
        socket.map(DebugConnectionState.init(socket:)) ?? .disconnected
    }

    var deepLinkCheck: DebugDeepLinkCheckState {
        lock.lock()
        defer { lock.unlock() }
        return check
    }

    func isSchemeRegistered() -> Bool {
        let urlTypes = infoDictionary?[Constants.urlTypesKey] as? [[String: Any]] ?? []
        return urlTypes.contains { urlType in
            let schemes = urlType[Constants.urlSchemesKey] as? [String] ?? []
            return schemes.contains { $0.lowercased() == scheme }
        }
    }

    func startDeepLinkCheck() {
        let nonce = UUID().uuidString
        lock.lock()
        pendingNonce = nonce
        check = .testing
        lock.unlock()
        notifyChange()

        schedule(Constants.deepLinkTimeout) { [weak self] in
            self?.finish(nonce, with: .failed)
        }
        guard let link = link(nonce: nonce) else {
            finish(nonce, with: .failed)
            return
        }
        openURL(link) { [weak self] opened in
            guard !opened else { return }
            self?.finish(nonce, with: .failed)
        }
    }

    func receiveDeepLinkCheck(_ nonce: String) {
        finish(nonce, with: .passed)
    }

    // MARK: Private

    /// Ends the test that issued `nonce` with `result`; a stale or unknown nonce changes nothing.
    private func finish(_ nonce: String, with result: DebugDeepLinkCheckState) {
        lock.lock()
        guard pendingNonce == nonce else {
            lock.unlock()
            return
        }
        pendingNonce = nil
        check = result
        lock.unlock()
        notifyChange()
    }

    private func notifyChange() {
        performOnMain { [weak self] in
            self?.onDeepLinkCheckChange?()
        }
    }

    /// `<scheme>://sdk/debugger_check/<nonce>`, the shape of every Userpilot link.
    private func link(nonce: String) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = Constants.host
        components.path = "/\(Self.checkRoute)/\(nonce)"
        return components.url
    }
}
