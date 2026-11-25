//
//  SurveyAnswerState.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Owns form values independently from SwiftUI view identity and serializes the existing answer contract.
//

import Combine
import UIKit

/// A question's value survives layout, keyboard and SwiftUI body updates.
internal struct SurveyAnswerState {
    var text = ""
    var rating: Int?
    var selectedChoices: Set<Int> = []
    var otherText = ""
    var countryCode = "+1"

    /// Preserve the legacy optional-question policy; optional invalid input is still submittable.
    func isValid(for step: SurveyStep) -> Bool {
        guard step.isRequired == true else { return true }
        switch step.type {
        case .likert: return rating != nil
        case .multipleChoice: return !choiceIDs(for: step, includeOtherText: false).isEmpty
        case .openText: return !text.isEmpty
        case .singleInput:
            // A complete dd/MM/yyyy date is 10 characters.
            if step.metadata?.inputType == .date { return text.count == 10 }
            return text.isValidAnswer(keyboardType: step.inputKeyboardType)
        case .completed: return true
        }
    }

    /// Branch rules consume IDs, while the submitted Other option includes its text.
    func answer(for step: SurveyStep) -> Any? {
        switch step.type {
        case .likert: return rating
        case .multipleChoice:
            let values = choiceIDs(for: step, includeOtherText: false)
            guard !values.isEmpty else { return nil }
            if step.metadata?.isMultiSelect == true { return values }
            return values.first
        case .openText, .singleInput:
            // A blank answer is no answer; a phone number is submitted with its country code.
            guard !text.isEmpty else { return nil }
            if step.type == .singleInput, step.metadata?.inputType == .phone { return countryCode + text }
            return text
        case .completed: return nil
        }
    }

    /// An email answer holding text that isn't a valid address (the existing email check). An empty one isn't.
    func hasInvalidEmail(for step: SurveyStep) -> Bool {
        step.type == .singleInput && step.metadata?.inputType == .email && !text.isEmpty && !text.isValidEmail()
    }

    func payload(for step: SurveyStep) -> Payload {
        guard let answer = answer(for: step) else { return nil }
        return [
            "id": step.id, "type": step.type.rawValue,
            "value": step.type == .multipleChoice ? choiceIDs(for: step, includeOtherText: true) : answer
        ]
    }

    mutating func toggleChoice(_ index: Int, for step: SurveyStep) {
        if step.metadata?.isMultiSelect == true {
            if selectedChoices.contains(index) { selectedChoices.remove(index) } else { selectedChoices.insert(index) }
        } else {
            selectedChoices = [index]
        }
    }

    /// Keep the input limits and filtering outside the platform text controls; Android applies the same rules.
    mutating func updateText(_ value: String, for step: SurveyStep) {
        // Open text allows 500 characters; every single input type its own max length (100 by default).
        let limit = max(0, (step.type == .openText ? 500 : step.metadata?.maxLength ?? 100))
        if step.metadata?.inputType == .text {
            // Text keeps letters and spaces; any other character is dropped.
            text = String(value.filter { $0 == " " || $0.unicodeScalars.allSatisfy(CharacterSet.letters.contains) }
                .prefix(limit))
        } else if step.metadata?.inputType == .phone || step.metadata?.inputType == .number {
            // Phone and number keep digits; any other character is dropped.
            text = String(value.filter { $0.unicodeScalars.allSatisfy(CharacterSet.decimalDigits.contains) }
                .prefix(limit))
        } else if step.metadata?.inputType == .date {
            // Typed digits are reformatted as dd/MM/yyyy.
            let digits = Array(value.filter(\.isNumber).prefix(8))
            text = digits.enumerated().map { index, digit in
                (index == 2 || index == 4 ? "/" : "") + String(digit)
            }.joined()
        } else {
            text = String(value.prefix(limit))
        }
    }

    /// The selected choices' IDs in authored order. A choice without an ID is left out, so no null or invented
    /// answer identity is submitted.
    private func choiceIDs(for step: SurveyStep, includeOtherText: Bool) -> [String] {
        let choices = step.metadata?.choices ?? []
        return selectedChoices.sorted().compactMap { index -> String? in
            // "Other" is the extra index right after the authored choices.
            if index == choices.count, step.metadata?.otherChoice?.enabled == true {
                return Constants.Theme.surveyOtherChoice + (includeOtherText ? otherText : "")
            }
            guard choices.indices.contains(index) else { return nil }
            return choices[index].id
        }
    }
}

/// One question's answer. A question view observes only its own model, so typing redraws one question.
internal final class SurveyAnswerModel: ObservableObject {
    @Published var value = SurveyAnswerState()
    /// The question shows the error color: after a refused submit, or once its email input is left holding an
    /// address that isn't valid. It clears when the question is answered validly.
    @Published var showsError = false
    /// The input of this question that takes keyboard focus next; the input clears it once focused.
    @Published var focusRequest: SurveyInputKey?
}

/// A text input on a survey page: a question's own field or box, or the Other field of a choice question.
internal struct SurveyInputKey: Hashable {
    let questionID: Int
    var isOther = false
}
