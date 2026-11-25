//
//  UPExperienceSurveyQuestion.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  One survey question: its title, description and the answer control for its type.
//

import SwiftUI

/// One question: its title, description and answer control, spaced as on Android. Observes only its own answer, so
/// typing in one question doesn't redraw the others.
internal struct UPExperienceSurveyQuestion: View {
    let state: ExperienceRenderState
    @ObservedObject var answerModel: SurveyAnswerModel
    let step: SurveyStep
    let width: CGFloat
    @SwiftUI.Environment(\.experienceStyle) private var style

    var body: some View {
        // Title, description just under it, then the answer control.
        VStack(alignment: .leading, spacing: 0) {
            // Required questions are marked with a red asterisk.
            UPExperienceText(
                text: step.question ?? "", size: CGFloat(Constants.Theme.surveyTitleTextSize), bold: true,
                suffix: step.isRequired == true ? " *" : "")
            if let subtitle = step.subheader, !subtitle.isEmpty {
                UPExperienceText(text: subtitle, size: CGFloat(Constants.Theme.surveyDescriptionTextSize))
                    .padding(.top, UPExperienceLayout.titleSpacing)
            }
            control
                .padding(.top, UPExperienceLayout.controlSpacing)
        }
    }

    @ViewBuilder
    private var control: some View {
        switch step.type {
        case .likert:
            VStack(spacing: UPExperienceLayout.scaleLabelSpacing) {
                UPExperienceRating(
                    count: step.metadata?.range ?? Constants.Theme.surveyDefaultLikertViewCount,
                    selected: answerModel.value.rating, type: step.metadata?.type ?? .numbers, width: width
                ) { rating in
                    state.updateAnswer(for: step) { $0.rating = rating }
                }
                .overlay(errorOutline)
                UPExperienceRatingLabels(low: step.metadata?.lowScore, high: step.metadata?.highScore)
            }
        case .multipleChoice:
            UPExperienceMultipleChoice(state: state, answerModel: answerModel, step: step)
                .overlay(errorOutline)
        case .openText, .singleInput:
            UPExperienceQuestionInput(state: state, answerModel: answerModel, step: step)
        case .completed:
            EmptyView()
        }
    }

    /// A marked choice or rating group: an outline in the error color just outside the group, so nothing moves.
    @ViewBuilder
    private var errorOutline: some View {
        if answerModel.showsError {
            RoundedRectangle(
                cornerRadius: UPExperienceLayout.fieldCornerRadius + UPExperienceLayout.errorOutlineOffset)
                .stroke(Color(style.error), lineWidth: 1)
                .padding(-UPExperienceLayout.errorOutlineOffset)
                .allowsHitTesting(false)
        }
    }
}
