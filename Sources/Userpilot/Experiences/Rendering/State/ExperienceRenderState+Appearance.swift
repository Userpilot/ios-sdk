//
//  ExperienceRenderState+Appearance.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Theme-derived appearance for the current content: colors, direction, close control and progress.
//

import SwiftUI
import UIKit

extension ExperienceRenderState {
    /// The header region holds the close control.
    var hasHeader: Bool { showsCloseControl }

    /// Above the header: the close symbol sits `edge` below the card edge, as the last item sits above it.
    /// The NPS chip is a visible box, so its own edge takes that space.
    func headerTopPadding(edge: CGFloat) -> CGFloat {
        if case .nps = content { return edge }
        return edge - UPExperienceLayout.closeTargetInset
    }

    /// Flows show one when their theme enables it; surveys, NPS and thank-you screens always do.
    var showsCloseControl: Bool {
        if case .flow(let model) = content { return flowTheme(model).isDismissButtonEnabled }
        return true
    }

    /// The theme of what is on screen, rebuilt on each redraw; the root view puts it in the SwiftUI environment for
    /// its widgets (Android: `currentStyle`). Each carousel page puts its own page's style there instead.
    var currentStyle: UPExperienceStyle {
        switch content {
        // A Flow step draws its theme's bar, counter or dots; standalone flows keep their dots.
        case .flow(let model):
            return model.isFlowSegment ? flowTheme(model).flowStepExperienceStyle : flowTheme(model).experienceStyle
        case .survey(let model): return model.surveyTheme?.experienceStyle ?? UPExperienceStyle()
        case .nps(let model): return model.npsTheme?.experienceStyle ?? UPExperienceStyle()
        case .thankYou(_, let theme): return theme.experienceStyle
        case .tooltip(let model): return model.tooltipTheme.flowStepExperienceStyle
        }
    }

    var topProgress: UPExperienceProgress? {
        switch content {
        // Bar progress only; dots are drawn in the footer. Branching surveys have no fixed step count.
        case .survey(let model):
            guard let survey = model.surveyContent, let theme = model.surveyTheme,
                survey.type == .step, !survey.hasBranchingLogic, theme.isStepsProgressEnabled,
                !theme.isStepsProgressBallType, survey.modules[safe: model.currentStep]?.type != .completed
            else { return nil }
            return UPExperienceProgress(count: survey.modules.count, current: model.currentStep)
        // NPS has two stages (score, feedback); the bar hides on the thank-you stage.
        case .nps(let model):
            guard let theme = model.npsTheme, theme.isStepsProgressEnabled,
                !theme.isStepsProgressBallType, npsStep < 2 else { return nil }
            return UPExperienceProgress(count: 2, current: npsStep)
        // A Flow slideout step's bar, numbered across the whole Flow. A carousel page draws its own.
        case .flow(let model):
            return model.flowBarProgress(page: model.currentStep, theme: flowTheme(model))
                .map { UPExperienceProgress(count: $0.stepsCount, current: $0.index) }
        default: return nil
        }
    }

    var isRTL: Bool {
        switch content {
        case .flow(let model): return model.isRTL
        case .survey(let model): return model.isRTL
        case .nps(let model): return model.isRTL
        case .thankYou(let survey, _): return survey.localeCode.isRTL == true
        case .tooltip(let model): return model.isRTL
        }
    }

    var backgroundColor: UIColor {
        switch content {
        case .flow(let model): return flowTheme(model).backgroundColor
        case .survey(let model): return model.surveyTheme?.backgroundColor ?? .white
        case .nps(let model): return model.npsTheme?.backgroundColor ?? .white
        case .thankYou(_, let theme): return theme.backgroundColor
        case .tooltip(let model): return model.tooltipTheme.backgroundColor
        }
    }

    var backdropColor: UIColor {
        switch content {
        case .flow(let model):
            let theme = flowTheme(model)
            return theme.backdropEnabled ? theme.backdropBackground : .clear
        case .survey(let model):
            guard let theme = model.surveyTheme else { return .clear }
            return theme.backdropEnabled ? theme.backdropBackground : .clear
        // NPS themes have no backdrop setting; it always dims the app.
        case .nps: return UIColor.black.withAlphaComponent(0.4)
        case .thankYou(_, let theme): return theme.backdropEnabled ? theme.backdropBackground : .clear
        // The tooltip draws its own dim with the cutout.
        case .tooltip: return .clear
        }
    }

    var cornerRadius: CGFloat {
        switch content {
        case .flow: return 24
        case .survey(let model): return model.surveyTheme?.borderRadius ?? 24
        case .nps(let model): return model.npsTheme?.borderRadius ?? 24
        case .thankYou(_, let theme): return theme.borderRadius
        case .tooltip: return Constants.Theme.tooltipCornerRadius
        }
    }

    // Only carousel pages honor the theme's vertical alignment; everything else is top-aligned.
    var verticalAlignment: ContentAlignmentType {
        guard case .flow(let model) = content, model.flowContent?.type == .carousel else { return .top }
        return flowTheme(model).contentAlignment
    }

    // Carousels theme each page separately; a slideout has one theme.
    private func flowTheme(_ model: ExperienceViewModel) -> ExperienceTheme {
        model.flowContent?.type == .carousel
            ? model.carouselTheme[safe: model.currentStep] ?? ExperienceTheme() : model.slideOutTheme
    }
}
