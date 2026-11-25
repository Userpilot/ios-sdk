//
//  UPExperienceTooltipController+Accessibility.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  VoiceOver for the tooltip: where focus goes on first reveal, and what the escape gesture does.
//

import UIKit

extension UPExperienceTooltipController {

    /// The first reveal animates the card in and moves VoiceOver to it; the step is unsettled while it appears.
    /// Later steps post `.layoutChanged` instead, because the tooltip has not left its screen.
    func revealForTheFirstTime() {
        wrapperView.animateReveal()
        settleGate.beginTransition(duration: UPExperienceTooltipWrapper.revealDuration)
        UIAccessibility.post(notification: .screenChanged, argument: wrapperView.cardView)
    }

    /// VoiceOver's two-finger Z closes the tooltip like its close button, with the same dismissal, but only while
    /// the card shows with that button. Otherwise it does nothing, like the close-less experiences.
    override func accessibilityPerformEscape() -> Bool {
        guard hasRevealed, !isParked, !wrapperView.isHidden, !hasReachedTerminalState,
              viewModel.tooltipTheme.isDismissButtonEnabled else { return false }
        onClose()
        return true
    }
}
