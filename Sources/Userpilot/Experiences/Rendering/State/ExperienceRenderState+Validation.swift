//
//  ExperienceRenderState+Validation.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Survey validation feedback and the keyboard's Next chain; Android applies the same rules.
//

import UIKit

extension ExperienceRenderState {
    /// The questions on screen: every question of a list survey, or a step survey's current one.
    var pageQuestions: [SurveyStep] {
        guard case .survey(let model) = content, let survey = model.surveyContent else { return [] }
        if survey.type == .list { return survey.modules.filter { $0.type != .completed } }
        return survey.modules[safe: model.currentStep].map { [$0] } ?? []
    }

    /// A refused submit marks every invalid question on the page with the error color until it is answered
    /// validly. The first is brought into view and VoiceOver moves to it; a text question also takes keyboard focus.
    func refuseSubmit(_ invalid: [SurveyStep]) {
        invalid.forEach { answerModel(for: $0).showsError = true }
        guard let first = invalid.first else { return }
        if first.type == .openText || first.type == .singleInput { requestFocus(SurveyInputKey(questionID: first.id)) }
        didRefuseSubmit?(first.id)
    }

    /// The user left a question's input (another field, Next or Done, or a tap elsewhere). An email holding an
    /// address that isn't valid shows the error color; nothing shows while it is first typed in, or when it is empty.
    func inputDidEndEditing(_ step: SurveyStep) {
        guard !isClosing else { return }
        let model = answerModel(for: step)
        if !model.showsError, model.value.hasInvalidEmail(for: step) { model.showsError = true }
    }

    /// The page's single-line inputs in order: each single input, and a choice question's Other field while Other
    /// is picked. Open text is multi-line: it keeps its newline key and is left out.
    var singleLineInputs: [SurveyInputKey] {
        pageQuestions.compactMap { step in
            switch step.type {
            case .singleInput: return SurveyInputKey(questionID: step.id)
            case .multipleChoice:
                // "Other" takes the index after the last authored choice.
                guard step.metadata?.otherChoice?.enabled == true,
                    answer(for: step).selectedChoices.contains(step.metadata?.choices?.count ?? 0) else { return nil }
                return SurveyInputKey(questionID: step.id, isOther: true)
            case .likert, .openText, .completed: return nil
            }
        }
    }

    /// In a list survey, the single-line input after `key` on the page. A step survey's input has none.
    func nextInput(after key: SurveyInputKey) -> SurveyInputKey? {
        guard case .survey(let model) = content, model.surveyContent?.type == .list else { return nil }
        let inputs = singleLineInputs
        return inputs.firstIndex(of: key).flatMap { inputs[safe: $0 + 1] }
    }

    /// Next while a later single-line input is on the page, Done on the last one and in step surveys.
    func returnKey(for key: SurveyInputKey) -> UIReturnKeyType {
        nextInput(after: key) == nil ? .done : .next
    }

    /// Return on a single-line input moves focus to the next one. False when there is none: the keyboard closes.
    func focusInput(after key: SurveyInputKey) -> Bool {
        guard !isClosing, let next = nextInput(after: key) else { return false }
        requestFocus(next)
        return true
    }

    /// The input takes keyboard focus once its question redraws.
    func requestFocus(_ key: SurveyInputKey) {
        guard let step = pageQuestions.first(where: { $0.id == key.questionID }) else { return }
        answerModel(for: step).focusRequest = key
    }
}
