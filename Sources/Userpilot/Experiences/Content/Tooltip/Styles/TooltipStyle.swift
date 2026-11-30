//
//  TooltipStyle.swift
//  Userpilot SDK
//
//  Created by Userpilot on 19/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Keeps tooltip card layout separate from content and engagement state.
//

import UIKit

/// Uses the existing button, colors, dismissContent, general and progress theme fields.
/// Shared components apply those fields themselves; the card's dimensions are in `Constants.Theme`.
internal struct TooltipStyle {
    let theme: ExperienceTheme
}
