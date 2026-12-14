//
//  UPExperienceSurvey.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Composes list and step surveys from the shared survey components.
//

import SwiftUI

/// A list survey (every question at once) or a step survey (one question per step) for one region, with its
/// submit button and step progress.
internal struct UPExperienceSurvey: View {
    @ObservedObject var state: ExperienceRenderState
    let model: SurveyViewModel
    let width: CGFloat
    let region: ExperienceRenderRegion

    var availableHeight: CGFloat = .greatestFiniteMagnitude
    @SwiftUI.Environment(\.sizeCategory) private var category

    private var headerTitle: UPExperienceHeaderTitle? {
        let candidate = UPExperienceHeaderTitle.survey(model: model)
        return candidate?.fitting(width: width, availableHeight: availableHeight, style: state.currentStyle,
                                  category: category)
    }

    var body: some View {
        let title = region == .footer ? nil : headerTitle
        return Group {
            if let survey = model.surveyContent, let theme = model.surveyTheme {
                // The body holds only questions, so its spacing is the gap between list questions.
                VStack(spacing: region == .content ? UPExperienceLayout.questionSpacing : UPExperienceLayout.spacing) {
                    if region == .header {
                        UPExperienceHeader(title: title, width: width, close: state.userClose)
                    }
                    // A list survey shows every question at once; a step survey shows the current one.
                    if region == .content, survey.type == .list {
                        ForEach(survey.modules.filter { $0.type != .completed }, id: \.id) { step in
                            UPExperienceSurveyQuestion(
                                state: state, answerModel: state.answerModel(for: step), step: step, width: width,
                                showsTitle: title?.questionID != step.id)
                            .background(frameReader(step.id))
                        }
                    } else if region == .content, let step = survey.modules[safe: model.currentStep] {
                        UPExperienceSurveyQuestion(
                            state: state, answerModel: state.answerModel(for: step), step: step, width: width,
                            showsTitle: title?.questionID != step.id)
                        .background(frameReader(step.id))
                        // A new question is a new view, so pickers and focus don't carry over.
                        .id(step.id)
                    }
                    // Dimmed while the page is incomplete, but tappable and enabled for VoiceOver: a tap then marks
                    // the invalid questions instead of submitting.
                    if region == .footer {
                        // A tap landing after this step has gone is ignored rather than taken for the next one.
                        let shownStep = model.currentStep
                        UPExperienceButton(
                            title: buttonTitle(survey), dimmed: !state.canSubmit,
                            action: { state.submitSurvey(expectedStep: shownStep) })
                    }
                    // Dot progress sits under the button; the bar style is drawn at the top of the card.
                    if region == .footer, survey.type == .step, theme.isStepsProgressEnabled,
                        theme.isStepsProgressBallType,
                        !survey.hasBranchingLogic,
                        survey.modules[safe: model.currentStep]?.type != .completed {
                        UPExperienceProgress(
                            count: survey.modules.count, current: model.currentStep)
                    }
                }
                // The host scrolls a refused submit's first invalid question into view. Only the body holds questions.
                .onPreferenceChange(UPSurveyQuestionFrames.self) { frames in
                    if region == .content { state.questionFrames = frames }
                }
            }
        }
    }

    private func frameReader(_ id: Int) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(
                key: UPSurveyQuestionFrames.self,
                value: [id: proxy.frame(in: .named(UPExperienceRootView.coordinateSpace))])
        }
    }

    private func buttonTitle(_ survey: SurveyContent) -> String {
        survey.type == .list
            ? survey.metadata?.buttonLabel ?? "Next"
            : survey.modules[safe: model.currentStep]?.buttonLabel ?? "Next"
    }
}

/// Each question's frame in the root view, by question id.
private struct UPSurveyQuestionFrames: PreferenceKey {
    static let defaultValue: [Int: CGRect] = [:]

    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}
