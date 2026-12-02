//
//  UPLogger.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/08/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  `Logging` wrapper that prepends `[<token>]` to every SDK log line.
//

import Foundation
import os.log

/**
 Logging protocol to log SDK logs
 */
internal protocol Logging {
    func debug(_ message: StaticString, _ args: CVarArg...)
    func info(_ message: StaticString, _ args: CVarArg...)
    func log(_ message: StaticString, _ args: CVarArg...)
    func error(_ message: StaticString, _ args: CVarArg...)
    func fault(_ message: StaticString, _ args: CVarArg...)
}

/// Prefixes each message with the owning SDK instance's token.
internal final class UPLogger: Logging {

    private let underlyingLog: OSLog
    private let token: String

    /// Formatting combines the arguments into one string. If any argument is private, protect the entire message.
    static func prefixedFormat(for message: StaticString) -> StaticString {
        "\(message)".contains("%{private}") ? "[%{public}@] %{private}@" : "[%{public}@] %{public}@"
    }

    init(category: String, token: String) {
        self.underlyingLog = OSLog(userpilotCategory: category)
        self.token = token
    }

    func debug(_ message: StaticString, _ args: CVarArg...) {
        forward(message, type: .debug, args: args)
    }

    func info(_ message: StaticString, _ args: CVarArg...) {
        forward(message, type: .info, args: args)
    }

    func log(_ message: StaticString, _ args: CVarArg...) {
        forward(message, type: .default, args: args)
    }

    func error(_ message: StaticString, _ args: CVarArg...) {
        forward(message, type: .error, args: args)
    }

    func fault(_ message: StaticString, _ args: CVarArg...) {
        forward(message, type: .fault, args: args)
    }

    private func forward(
        _ message: StaticString,
        type: OSLogType,
        args: [CVarArg]
    ) {
        tryCatch {
            let formatted = Self.formattedMessage(message, args: args)
            os_log(Self.prefixedFormat(for: message), log: underlyingLog, type: type, token, formatted)
        }
    }

    /// Renders `message` + `args` to a `String`, stripping OSLog privacy
    /// annotations (`{public}` / `{private}`) so `String(format:)` understands
    /// the format specifiers.
    static func formattedMessage(_ message: StaticString, args: [CVarArg]) -> String {
        let raw = "\(message)"
        if args.isEmpty {
            return raw
        }
        let template = raw
            .replacingOccurrences(of: "%{public}", with: "%")
            .replacingOccurrences(of: "%{private}", with: "%")
        return String(format: template, arguments: args)
    }
}
