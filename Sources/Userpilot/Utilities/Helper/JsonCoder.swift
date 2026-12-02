//
//  JsonCoder.swift
//  Userpilot SDK
//
//  Created by Userpilot on 05/11/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//
//  Shared JSON encoder/decoder utilities used by the SDK.
//

import Foundation

/// Event storage encodes timestamps as millisecond values, so it needs no custom date strategy.
internal enum UserpilotEncoder {
    static let shared: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        return encoder
    }()
}

// MARK: - Event Storage Decoder

internal enum UserpilotDecoder {
    static let shared: JSONDecoder = {
        return JSONDecoder()
    }()
}
