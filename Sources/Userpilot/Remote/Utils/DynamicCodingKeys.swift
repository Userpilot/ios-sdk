//
//  DynamicCodingKeys.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/09/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//

import Foundation

/// Encodes arbitrary string keys from payload dictionaries. Integer keys are unsupported.
internal struct DynamicCodingKeys: CodingKey {
    var stringValue: String
    var intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        return nil
    }

    init(key: String) {
        stringValue = key
    }
}
