//
//  UPExperienceFlow.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  One flow step for a carousel page or slideout: close control, sections and progress.
//

import SwiftUI

/// One flow step for a carousel page or slideout: the close control, its sections and the progress.
internal struct UPExperienceFlow: View {
    @ObservedObject var state: ExperienceRenderState
    let model: ExperienceViewModel
    let width: CGFloat
    let region: ExperienceRenderRegion
    var stepIndex: Int?

    // Carousel pages pass their own index; a slideout follows the current step.
    private var index: Int { stepIndex ?? model.currentStep }

    private var theme: ExperienceTheme {
        model.flowContent?.type == .carousel
            ? model.carouselTheme[safe: index] ?? ExperienceTheme() : model.slideOutTheme
    }

    var body: some View {
        VStack(spacing: UPExperienceLayout.spacing) {
            if region == .header, theme.isDismissButtonEnabled {
                // Without an authored color, the close icon contrasts with the background.
                UPExperienceClose(
                    color: theme.closeColor,
                    action: state.userClose)
            }
            if region != .header, let step = model.flowContent?.steps[safe: index] {
                // A tap on a neighbouring page that is still sliding out is ignored (`flowAction(expectedStep:)`).
                let shownStep = index
                UPExperienceSections(
                    state: state, step: step, theme: theme, loader: model.imageLoader,
                    width: width, region: region, action: { state.flowAction(expectedStep: shownStep) }
                )
                // A new step is a new view, so no state carries over from the previous one.
                .id(index)
            }
            if region == .footer, let progress = footerProgress {
                UPExperienceProgress(count: progress.count, current: progress.current)
            }
        }
    }

    /// A Flow step counts across the whole Flow. A standalone carousel counts its own pages.
    var footerProgress: (count: Int, current: Int)? {
        guard theme.isStepsProgressEnabled else { return nil }
        if let flow = model.flowStepsProgress(index) {
            guard flow.isShown else { return nil }
            return (flow.stepsCount, flow.index)
        }
        return model.carouselStepsCount > 1 ? (model.carouselStepsCount, index) : nil
    }
}
