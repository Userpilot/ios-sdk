//
//  SurveyAnswerStateTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Locks the survey answer rules shared with Android: payload, validation, filtering and length limits.
//

import XCTest

@testable import Userpilot

final class SurveyAnswerStateTests: XCTestCase {
    func testOtherChoicePayloadIncludesTextButBranchValueUsesRawID() throws {
        let step = try question(
            type: "multiple_choice",
            metadata: [
                "is_multi_select": false, "choices": [["id": "a", "value": "A"]],
                "other_choice": ["enabled": true]
            ])
        var answer = SurveyAnswerState()
        answer.toggleChoice(1, for: step)
        answer.otherText = "Detailed answer"
        XCTAssertEqual(answer.answer(for: step) as? String, Constants.Theme.surveyOtherChoice)
        XCTAssertEqual(
            answer.payload(for: step)?["value"] as? [String],
            [Constants.Theme.surveyOtherChoice + "Detailed answer"])
    }

    /// A choice without an ID never becomes a null or invented answer identity.
    func testSingleSelectionOmitsMissingIDAndSubmitsIdentifiedChoice() throws {
        let step = try missingIDChoiceQuestion(multiSelect: false)
        var answer = SurveyAnswerState()
        answer.toggleChoice(0, for: step)

        XCTAssertNil(answer.payload(for: step))
        XCTAssertFalse(answer.isValid(for: step))

        answer.toggleChoice(1, for: step)

        XCTAssertEqual(answer.answer(for: step) as? String, "choice-1")
        XCTAssertEqual(answer.payload(for: step)?["value"] as? [String], ["choice-1"])
        XCTAssertTrue(answer.isValid(for: step))
    }

    func testMultipleSelectionOmitsMissingIDsFromSubmittedAnswers() throws {
        let step = try missingIDChoiceQuestion(multiSelect: true)
        var answer = SurveyAnswerState()
        answer.toggleChoice(0, for: step)
        answer.toggleChoice(1, for: step)

        XCTAssertEqual(answer.answer(for: step) as? [String], ["choice-1"])
        XCTAssertEqual(answer.payload(for: step)?["value"] as? [String], ["choice-1"])
    }

    func testChoiceToggleRetainsBackendOrderAndSwitchesSingleSelection() throws {
        let metadata: [String: Any] = ["choices": [["id": "a"], ["id": "b"]], "is_multi_select": true]
        let multi = try question(type: "multiple_choice", metadata: metadata)
        var answer = SurveyAnswerState()
        answer.toggleChoice(1, for: multi)
        answer.toggleChoice(0, for: multi)
        XCTAssertEqual(answer.answer(for: multi) as? [String], ["a", "b"])
        let single = try question(type: "multiple_choice", metadata: ["choices": [["id": "a"], ["id": "b"]]])
        answer.toggleChoice(0, for: single)
        XCTAssertEqual(answer.answer(for: single) as? String, "a")
    }

    func testPhoneAnswer_takesDigitsOnly_andSubmitsWithItsCountryCode() throws {
        let step = try question(type: "single_input", metadata: ["input_type": "phone_number"])
        var answer = SurveyAnswerState()
        XCTAssertFalse(answer.isValid(for: step))
        answer.countryCode = "+44"
        answer.updateText("1234", for: step)
        XCTAssertTrue(answer.isValid(for: step))
        XCTAssertEqual(answer.payload(for: step)?["value"] as? String, "+441234")
        answer.updateText("1234x", for: step)
        XCTAssertEqual(answer.text, "1234")
    }

    /// Phone and number inputs keep digits and drop every other character, typed or pasted, as Android does.
    func testPhoneAndNumberInputs_keepDigits_andDropOtherCharacters() throws {
        for type in ["phone_number", "number"] {
            let step = try question(type: "single_input", metadata: ["input_type": type])
            var answer = SurveyAnswerState()
            answer.updateText("555-12 34", for: step)
            XCTAssertEqual(answer.text, "5551234", type)
            answer.updateText("5551234+x", for: step)
            XCTAssertEqual(answer.text, "5551234", type)
        }
    }

    /// A blank phone answer is no answer: the country code alone is never submitted.
    func testBlankPhoneAnswer_submitsNothing_forAnOptionalQuestion() throws {
        let step = try question(type: "single_input", required: false, metadata: ["input_type": "phone_number"])
        let answer = SurveyAnswerState()
        XCTAssertTrue(answer.isValid(for: step))
        XCTAssertNil(answer.answer(for: step))
        XCTAssertNil(answer.payload(for: step))
    }

    /// A text input keeps letters and spaces and drops every other character, typed or pasted.
    func testTextInput_keepsLettersAndSpaces_andDropsOtherCharacters() throws {
        let step = try question(type: "single_input", metadata: ["input_type": "text"])
        var answer = SurveyAnswerState()
        answer.updateText("Jane Doe", for: step)
        XCTAssertEqual(answer.text, "Jane Doe")
        answer.updateText("Ja3ne_ D@oe!", for: step)
        XCTAssertEqual(answer.text, "Jane Doe")
        answer.updateText("Zoë Ünal", for: step)
        XCTAssertEqual(answer.text, "Zoë Ünal")
    }

    /// Every single input type stops at `max_length`, or 100 without one; the text type included.
    func testSingleInputLimit_isMaxLengthElse100_forEveryInputType() throws {
        for type in ["text", "general", "email", "number", "phone_number"] {
            let unlimited = try question(type: "single_input", metadata: ["input_type": type])
            let limited = try question(type: "single_input", metadata: ["input_type": type, "max_length": 12])
            var answer = SurveyAnswerState()
            answer.updateText(String(repeating: type == "text" ? "a" : "1", count: 150), for: unlimited)
            XCTAssertEqual(answer.text.count, 100, type)
            answer.updateText(String(repeating: type == "text" ? "a" : "1", count: 40), for: limited)
            XCTAssertEqual(answer.text.count, 12, type)
        }
    }

    /// Open text keeps 500 characters and a date its 10 (dd/MM/yyyy), whatever `max_length` says.
    func testOpenTextKeeps500_andDateKeeps10_whateverMaxLength() throws {
        let open = try question(type: "open_text", metadata: ["max_length": 12])
        let date = try question(type: "single_input", metadata: ["input_type": "date", "max_length": 4])
        var answer = SurveyAnswerState()
        answer.updateText(String(repeating: "a", count: 600), for: open)
        XCTAssertEqual(answer.text.count, 500)
        answer.updateText("091020261234", for: date)
        XCTAssertEqual(answer.text, "09/10/2026")
    }

    /// A multiple-choice question without `is_required` is optional, like every other question type.
    func testMultipleChoiceWithoutIsRequired_isOptional() throws {
        let step = try question(
            type: "multiple_choice", required: nil, metadata: ["choices": [["id": "a", "value": "A"]]])
        XCTAssertNil(step.isRequired)
        XCTAssertTrue(SurveyAnswerState().isValid(for: step))
        XCTAssertNil(SurveyAnswerState().payload(for: step))
    }

    /// A required date is valid only once the full dd/MM/yyyy (10 characters) is entered.
    func testRequiredDate_isValidOnlyWithTenCharacters() throws {
        let date = try question(type: "single_input", metadata: ["input_type": "date"])
        var answer = SurveyAnswerState()
        answer.updateText("0910202", for: date)
        XCTAssertEqual(answer.text, "09/10/202")
        XCTAssertFalse(answer.isValid(for: date))
        answer.updateText("09102026", for: date)
        XCTAssertEqual(answer.text, "09/10/2026")
        XCTAssertTrue(answer.isValid(for: date))
    }

    func testRatingCountBoundsRemoteScaleBeforeRendering() throws {
        XCTAssertEqual(try question(type: "likert_scale").ratingCount, 10)
        for (range, count) in [(Int.min, 10), (0, 10), (1, 1), (11, 11), (100, 100), (Int.max, 100)] {
            XCTAssertEqual(try question(type: "likert_scale", metadata: ["range": range]).ratingCount, count)
        }
    }

    func testOptionalInvalidEmail_isStillSubmittable() throws {
        let email = try question(type: "single_input", required: false, metadata: ["input_type": "email"])
        var answer = SurveyAnswerState()
        answer.text = "invalid"
        XCTAssertTrue(answer.isValid(for: email))
    }

    /// `required` nil leaves `is_required` out of the payload.
    private func question(type: String, required: Bool? = true, metadata: [String: Any] = [:]) throws -> SurveyStep {
        var payload: [String: Any] = ["id": 123, "type": type, "metadata": metadata]
        payload["is_required"] = required
        return try JSONDecoder().decode(SurveyStep.self, from: JSONSerialization.data(withJSONObject: payload))
    }

    private func missingIDChoiceQuestion(multiSelect: Bool) throws -> SurveyStep {
        try question(
            type: "multiple_choice",
            metadata: [
                "is_multi_select": multiSelect,
                "choices": [["value": "Missing ID"], ["id": "choice-1", "value": "First"]]
            ])
    }
}
