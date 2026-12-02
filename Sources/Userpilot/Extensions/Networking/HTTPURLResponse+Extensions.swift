//
//  HTTPURLResponse+Extensions.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/08/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//

import Foundation

internal extension HTTPURLResponse {

    var isSuccessStatusCode: Bool {
        (200...299).contains(statusCode)
    }

}
