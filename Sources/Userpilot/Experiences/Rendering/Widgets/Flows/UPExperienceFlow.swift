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
                UPExperienceSections(
                    state: state, step: step, theme: theme, loader: model.imageLoader,
                    width: width, region: region, action: {
                        // Ignore a tap on a neighbouring page that is still sliding out.
                        guard index == model.currentStep else { return }
                        state.flowAction()
                    }
                )
                // A new step is a new view, so no state carries over from the previous one.
                .id(index)
            }
            if region == .footer, let progress = footerProgress {
                UPExperienceProgress(count: progress.count, current: progress.current)
            }
        }
    }

    /// Dots, or a Flow step's counter, under the content. A standalone carousel counts its own pages; a Flow step
    /// counts the whole Flow and is hidden when the Flow has one step. A Flow step's bar runs over the card's top
    /// edge instead (`flowBarProgress`).
    private var footerProgress: (count: Int, current: Int)? {
        guard theme.isStepsProgressEnabled else { return nil }
        if let flow = model.flowStepsProgress(index) {
            guard flow.isShown, !theme.isStepsProgressBar else { return nil }
            return (flow.stepsCount, flow.index)
        }
        return model.carouselStepsCount > 1 ? (model.carouselStepsCount, index) : nil
    }
}

internal extension ExperienceViewModel {
    /// A Flow step's bar over the card's top edge, numbered across the whole Flow, when the step's theme picks a
    /// bar; nil for standalone content, a one-step Flow and every other progress style.
    func flowBarProgress(page: Int, theme: ExperienceTheme) -> FlowStepsProgress? {
        guard theme.isStepsProgressEnabled, theme.isStepsProgressBar,
              let progress = flowStepsProgress(page), progress.isShown else { return nil }
        return progress
    }
}
