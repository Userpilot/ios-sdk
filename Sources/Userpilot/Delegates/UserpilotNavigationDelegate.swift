//
//  UserpilotNavigationDelegate.swift
//  Userpilot SDK
//
//  Created by Userpilot on 03/10/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  This protocol allows the application to control navigation between screens
//  when triggered by a Userpilot experience.
//

import Foundation

/// Asks the host app to open an experience link.
@objc
public protocol UserpilotNavigationDelegate: AnyObject {
    /// Opens the destination, which may be an in-app deep link or an external URL.
    func navigate(to url: URL)
}
