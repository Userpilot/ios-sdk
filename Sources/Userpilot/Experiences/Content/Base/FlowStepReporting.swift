//
//  FlowStepReporting.swift
//  Userpilot SDK
//
//  Created by Userpilot on 01/12/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Reports Flow step outcomes through the publisher that owns the run.
//

import Foundation

/// A view model that can show part of a Flow walk; its steps then report through `FlowStepEvents`.
internal protocol FlowStepReporting: ExperienceReporting {
    /// The presented segment with the run currently owned by the publisher.
    var flowSegment: FlowSegment? { get }
}

extension FlowStepReporting {

    /// `link` reports like `next`; only the Flow's last step records `deepLink` before its events go out.
    func reportFlowAction(_ segment: FlowSegment, _ step: Step, isLink: Bool, deepLink: String?) {
        let outcome = isLink ? FlowStepEvents.linked(segment, step) : FlowStepEvents.advanced(segment, step)
        if outcome.opensDeepLink { setCompletionDeepLink(deepLink) }
        reportFlowStep(outcome)
    }

    /// Hands the outcome's run and events to the publisher in one call, then fires its callbacks, so a host
    /// reacting inside a callback already finds the outcome published. An outcome without events reports nothing.
    func reportFlowStep(_ outcome: FlowStepOutcome) {
        guard !outcome.events.isEmpty else { return }
        experiencesPublisher.publishFlowStepOutcome(outcome, rendererID: rendererID)
        notifyHost(outcome.callbacks)
    }
}
