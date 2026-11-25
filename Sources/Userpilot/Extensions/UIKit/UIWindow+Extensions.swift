//
//  UIWindow+Extensions.swift
//  Userpilot SDK
//
//  Created by Userpilot on 06/01/2026.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  Identifies SDK-owned overlays when selecting an application window.
//

import UIKit

@objc
public extension UIWindow {
    /// `true` when this window is an internal Userpilot SDK overlay.
    ///
    /// Useful from screen-capture / analytics integrations that need to skip
    /// SDK-owned UI when walking the application's window list. Also used
    /// internally by `ExperienceOverlayWindow`'s scene resolver to avoid
    /// picking its own scene as the fallback host.
    var isUserpilotWindow: Bool {
        return self is ExperienceOverlayWindow || self is DebugUIWindow || self is BuilderCaptureWindow
    }
}
