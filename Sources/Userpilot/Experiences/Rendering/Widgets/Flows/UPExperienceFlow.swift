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
    var availableHeight: CGFloat = .greatestFiniteMagnitude
    @SwiftUI.Environment(\.sizeCategory) private var category
    var stepIndex: Int?

    // Carousel pages pass their own index; a slideout follows the current step.
    private var index: Int { stepIndex ?? model.currentStep }

    private var theme: ExperienceTheme {
        model.flowContent?.type == .carousel
            ? model.carouselTheme[safe: index] ?? ExperienceTheme() : model.slideOutTheme
    }

    private var headerTitle: UPExperienceHeaderTitle? {
        let candidate = UPExperienceHeaderTitle.flow(step: model.flowContent?.steps[safe: index], theme: theme,
                                                     carousel: model.flowContent?.type == .carousel)
        let style = model.isFlowSegment ? theme.flowStepExperienceStyle : theme.experienceStyle
        return candidate?.fitting(width: width, availableHeight: availableHeight, style: style, category: category)
    }

    var body: some View {
        VStack(spacing: UPExperienceLayout.spacing) {
            if region == .header, theme.isDismissButtonEnabled {
                // Without an authored color, the close icon contrasts with the background.
                UPExperienceHeader(title: headerTitle, width: width, color: theme.closeColor, close: state.userClose)
            }
            if region != .header, let step = model.flowContent?.steps[safe: index] {
                // A tap on a neighbouring page that is still sliding out is ignored (`flowAction(expectedStep:)`).
                let shownStep = index
                UPExperienceSections(
                    state: state, step: step, theme: theme, loader: model.imageLoader,
                    width: width, region: region, skipsFirstBodyLine: region == .content && headerTitle != nil,
                    action: { state.flowAction(expectedStep: shownStep) }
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
