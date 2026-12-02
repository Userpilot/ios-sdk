//
//  TooltipLayoutOutput.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import UIKit

// MARK: TooltipLayoutOutput

/// Result of placing the measured card within the safe bounds.
internal struct TooltipLayoutOutput {

    /// Card frame in the container's coordinate space.
    let frame: CGRect

    /// The side selected after applying the space constraints and placement preference.
    let placement: TooltipPlacement

    /// How far the card was pushed off centre to stay inside the safe edges.
    let offsetFromCenter: CGFloat
}
