//
//  OSLog+Logging.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/08/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  Logging extra layer over OSLog to custom the logging logic
//

import Foundation
import os.log

/// Adapts SDK logging calls to a single OSLog subsystem and per-category logs.
extension OSLog: Logging {

    convenience init(userpilotCategory category: String) {
        self.init(subsystem: UserpilotLogging.subsystem, category: category)
    }

    func debug(
        _ message: StaticString,
        _ args: CVarArg...
    ) {
        log(message, type: .debug, args)
    }

    func info(
        _ message: StaticString,
        _ args: CVarArg...
    ) {
        log(message, type: .info, args)
    }

    func log(
        _ message: StaticString,
        _ args: CVarArg...
    ) {
        log(message, type: .default, args)
    }

    func error(
        _ message: StaticString,
        _ args: CVarArg...
    ) {
        log(message, type: .error, args)
    }

    func fault(
        _ message: StaticString,
        _ args: CVarArg...
    ) {
        log(message, type: .fault, args)
    }

    private func log(
        _ message: StaticString,
        type: OSLogType,
        _ args: [CVarArg]
    ) {
        tryCatch {
            // os_log takes variadic arguments. Forward up to six explicitly to preserve the static format.
            guard args.count <= 6 else {
                error("Too many log args. 6 are supported, %{public}d passed.", args.count)
                return
            }

            switch args.count {
            case 1:
                os_log(message, log: self, type: type, args[0])
            case 2:
                os_log(message, log: self, type: type, args[0], args[1])
            case 3:
                os_log(message, log: self, type: type, args[0], args[1], args[2])
            case 4:
                os_log(message, log: self, type: type, args[0], args[1], args[2], args[3])
            case 5:
                os_log(message, log: self, type: type, args[0], args[1], args[2], args[3], args[4])
            case 6:
                os_log(message, log: self, type: type, args[0], args[1], args[2], args[3], args[4], args[5])
            default:
                os_log(message, log: self, type: type)
            }
        }
    }
}
