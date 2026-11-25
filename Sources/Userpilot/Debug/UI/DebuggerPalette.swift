//
//  DebuggerPalette.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Colours of the debugger panel. Matches the Android overlay.
//

import SwiftUI

/// Colours of the debugger panel, light in light and dark mode like the Android overlay. The floating pill takes
/// its colours from `UPFloatingPill.Palette`.
enum DebuggerPalette {
    static let brand = Color(UPFloatingPill.Palette.brand)
    static let surface = Color.white
    static let text = Color.black
    static let icon = Color(red: 12 / 255, green: 3 / 255, blue: 16 / 255)
    static let secondary = Color(red: 101 / 255, green: 101 / 255, blue: 103 / 255)
    static let headerBackground = Color(red: 235 / 255, green: 235 / 255, blue: 235 / 255)
    static let divider = Color.black.opacity(0.1)
    static let tagBackground = brand.opacity(0.08)
    /// The system list separator and pressed-row colours, which follow the app's light or dark style.
    static let separator = Color(UIColor.separator)
    static let pressedRow = Color(UIColor.systemGray4)
    static let toastBackground = Color.black.opacity(0.8)
}
