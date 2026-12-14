//
//  SurveyValidationFeedbackTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  A refused submit marks the page's invalid questions and moves to the first; an email left with an address that
//  isn't valid is marked; a list survey's single-line inputs chain with Next. Android applies the same rules.
//

import UIKit
import XCTest

@testable import Userpilot

final class SurveyValidationFeedbackTests: XCTestCase {
    private var userpilot: MockUserpilot!
    private var events: [SDKEvent] = []
    private var refused: [Int] = []

    override func setUp() {
        super.setUp()
        userpilot = MockUserpilot(
            config: Userpilot.Config(token: "VALIDATE-\(UUID().uuidString)").defaultInstance(false))
        userpilot.themeHandler.onMergeSurveyThemes = { _, theme in theme ?? MockContentFactory.makeSurveyTheme() }
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { [weak self] in self?.events.append($0) }
    }

    override func tearDown() {
        userpilot = nil
        events = []
        refused = []
        super.tearDown()
    }

    // MARK: - Refused submit

    func testAnIncompleteSubmit_marksEveryInvalidQuestion_andSubmitsNothing() throws {
        let (state, survey) = try started(.list)

        state.submitSurvey()

        XCTAssertTrue(events.isEmpty, "Nothing is submitted")
        XCTAssertEqual(marked(state, survey), [1, 5], "The required text and the required rating")
        XCTAssertEqual(refused, [1], "The host brings the first invalid question into view")
    }

    func testAMarkedQuestion_clearsOnceAnsweredValidly_whileTheOthersStayMarked() throws {
        let (state, survey) = try started(.list)
        state.submitSurvey()

        state.updateAnswer(for: try question(5, in: survey)) { $0.rating = 4 }

        XCTAssertEqual(marked(state, survey), [1])
        let name = try question(1, in: survey)
        state.updateText(for: name) { $0.updateText("Jane", for: name) }
        XCTAssertEqual(marked(state, survey), [])
    }

    /// The mark shows only after a refused submit: emptying a question that has cleared doesn't mark it again.
    func testAClearedMark_returnsOnlyWithTheNextRefusedSubmit() throws {
        let (state, survey) = try started(.list)
        let name = try question(1, in: survey)
        state.submitSurvey()
        state.updateText(for: name) { $0.updateText("Jane", for: name) }

        state.updateText(for: name) { $0.updateText("", for: name) }
        XCTAssertEqual(marked(state, survey), [5])

        state.submitSurvey()
        XCTAssertEqual(marked(state, survey), [1, 5])
    }

    func testARefusedSubmit_givesKeyboardFocusToTheFirstInvalidQuestion_whenItIsATextQuestion() throws {
        let (state, survey) = try started(.list)

        state.submitSurvey()

        XCTAssertEqual(state.answerModel(for: try question(1, in: survey)).focusRequest, SurveyInputKey(questionID: 1))
    }

    func testARefusedSubmit_givesNoKeyboardFocus_whenTheFirstInvalidQuestionIsARating() throws {
        let (state, survey) = try started(.list)
        let name = try question(1, in: survey)
        state.updateText(for: name) { $0.updateText("Jane", for: name) }

        state.submitSurvey()

        XCTAssertEqual(refused, [5])
        XCTAssertTrue(survey.modules.allSatisfy { state.answerModel(for: $0).focusRequest == nil })
    }

    func testAStepSurvey_marksItsCurrentQuestion_andAValidPageSubmits() throws {
        let (state, survey) = try started(.step)
        let name = try question(1, in: survey)

        state.submitSurvey()
        XCTAssertEqual(marked(state, survey), [1])
        XCTAssertTrue(events.isEmpty)

        state.updateText(for: name) { $0.updateText("Jane", for: name) }
        state.submitSurvey()
        XCTAssertEqual(events.first?.eventName, SDKEventsName.surveyExperienceStepSubmitted.rawValue)
    }

    // MARK: - Email left invalid

    func testAnEmailLeftWithAnInvalidAddress_isMarked_untilTheAddressIsValid() throws {
        let (state, survey) = try started(.list)
        let email = try question(4, in: survey)

        state.updateText(for: email) { $0.updateText("jane", for: email) }
        XCTAssertEqual(marked(state, survey), [], "Nothing shows while the address is first typed")

        state.inputDidEndEditing(email)
        XCTAssertEqual(marked(state, survey), [4])

        state.updateText(for: email) { $0.updateText("jane@", for: email) }
        XCTAssertEqual(marked(state, survey), [4], "Re-checked on every edit")

        state.updateText(for: email) { $0.updateText("jane@example.com", for: email) }
        XCTAssertEqual(marked(state, survey), [])
    }

    func testAnEmptyOrValidEmail_isNotMarkedWhenLeft() throws {
        let (state, survey) = try started(.list)
        let email = try question(4, in: survey)

        state.inputDidEndEditing(email)
        state.updateText(for: email) { $0.updateText("jane@example.com", for: email) }
        state.inputDidEndEditing(email)

        XCTAssertEqual(marked(state, survey), [])
    }

    /// Whether an optional question can be submitted with an invalid address is unchanged: it can.
    func testAnOptionalEmailLeftInvalid_isMarked_butStillSubmittable() throws {
        let (state, survey) = try started(.list)
        let email = try question(4, in: survey)
        state.updateText(for: email) { $0.updateText("jane", for: email) }
        state.inputDidEndEditing(email)

        state.updateAnswer(for: try question(5, in: survey)) { $0.rating = 4 }
        let name = try question(1, in: survey)
        state.updateText(for: name) { $0.updateText("Jane", for: name) }

        XCTAssertEqual(marked(state, survey), [4])
        XCTAssertTrue(state.canSubmit)
    }

    func testARequiredEmailLeftInvalid_isMarked_andClearsOnceValid() throws {
        let survey = try MockContentFactory.makeSurvey(type: .list, modules: [
            ["id": 7, "type": "single_input", "is_required": true, "metadata": ["input_type": "email"]]
        ])
        let state = start(survey)
        let email = try question(7, in: survey)
        state.updateText(for: email) { $0.updateText("jane", for: email) }

        state.inputDidEndEditing(email)
        XCTAssertEqual(marked(state, survey), [7])

        state.updateText(for: email) { $0.updateText("jane@example.com", for: email) }
        XCTAssertEqual(marked(state, survey), [])
    }

    func testOtherInputs_areNotMarkedWhenLeft() throws {
        let (state, survey) = try started(.list)
        let phone = try question(6, in: survey)
        state.updateText(for: phone) { $0.updateText("12", for: phone) }

        state.inputDidEndEditing(phone)
        state.inputDidEndEditing(try question(1, in: survey))

        XCTAssertEqual(marked(state, survey), [])
    }

    // MARK: - Next chain

    /// Open text keeps its newline key and is skipped; Other joins the chain while it is picked.
    func testAListSurveysSingleLineInputs_showNext_andTheLastShowsDone() throws {
        let (state, survey) = try started(.list)
        XCTAssertEqual(state.singleLineInputs.map(\.questionID), [1, 4, 6])
        XCTAssertEqual(state.returnKey(for: SurveyInputKey(questionID: 1)), .next)
        XCTAssertEqual(state.returnKey(for: SurveyInputKey(questionID: 4)), .next)
        XCTAssertEqual(state.returnKey(for: SurveyInputKey(questionID: 6)), .done)

        let choices = try question(3, in: survey)
        state.updateAnswer(for: choices) { $0.toggleChoice(1, for: choices) }

        let other = SurveyInputKey(questionID: 3, isOther: true)
        XCTAssertEqual(state.singleLineInputs, [SurveyInputKey(questionID: 1), other,
                                                SurveyInputKey(questionID: 4), SurveyInputKey(questionID: 6)])
        XCTAssertEqual(state.nextInput(after: SurveyInputKey(questionID: 1)), other)
        XCTAssertEqual(state.returnKey(for: other), .next)
    }

    func testReturn_movesFocusToTheNextInput_andTheLastClosesTheKeyboard() throws {
        let (state, survey) = try started(.list)

        XCTAssertTrue(state.focusInput(after: SurveyInputKey(questionID: 1)))
        XCTAssertEqual(state.answerModel(for: try question(4, in: survey)).focusRequest, SurveyInputKey(questionID: 4))

        XCTAssertFalse(state.focusInput(after: SurveyInputKey(questionID: 6)))
    }

    func testAStepSurveysInput_keepsDone() throws {
        let (state, _) = try started(.step)

        XCTAssertEqual(state.returnKey(for: SurveyInputKey(questionID: 1)), .done)
        XCTAssertFalse(state.focusInput(after: SurveyInputKey(questionID: 1)))
    }

    // MARK: - VoiceOver target

    /// SwiftUI gives no handle on a question's elements; VoiceOver moves to the topmost one inside its frame.
    func testVoiceOverTarget_isTheTopmostElementInsideTheQuestion() {
        let container = UIView()
        let group = UIView()
        let title = element(in: container, top: 100)
        let field = element(in: container, top: 140)
        let nestedTitle = element(in: group, top: 98)
        let below = element(in: container, top: 300)
        group.accessibilityElements = [field, nestedTitle]
        container.accessibilityElements = [below, group, title]

        let target = UPExperienceHostingController.firstAccessibilityElement(
            in: container, within: CGRect(x: 0, y: 95, width: 300, height: 100))

        XCTAssertTrue(target === nestedTitle)
        XCTAssertNil(UPExperienceHostingController.firstAccessibilityElement(
            in: container, within: CGRect(x: 0, y: 400, width: 300, height: 100)))
    }

    func testPinnedQuestionFocusSkipsTheProgressIndicatorAndCloseButton() {
        let header = UIView()
        let progress = element(in: header, top: 0)
        let close = element(in: header, top: 8)
        close.accessibilityTraits = .button
        let title = element(in: header, top: 16)
        title.accessibilityTraits = [.header, .staticText]
        header.accessibilityElements = [progress, close, title]

        XCTAssertIdentical(UPExperienceHostingController.firstAccessibilityElement(
            in: header, within: .infinite, traits: .header), title)
        header.accessibilityElements = [progress, close]
        XCTAssertNil(UPExperienceHostingController.firstAccessibilityElement(in: header, within: .infinite,
                                                                             traits: .header))
    }

    // MARK: - Helpers

    private func started(_ type: SurveyType) throws -> (ExperienceRenderState, SurveyContent) {
        let survey = try MockContentFactory.makeInputSurvey(type: type)
        return (start(survey), survey)
    }

    private func start(_ survey: SurveyContent) -> ExperienceRenderState {
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .survey(content: survey) }
        let state = ExperienceRenderState(.survey(SurveyViewModel(container: userpilot.container)))
        state.didRefuseSubmit = { [weak self] in self?.refused.append($0) }
        state.start()
        return state
    }

    private func question(_ id: Int, in survey: SurveyContent) throws -> SurveyStep {
        try XCTUnwrap(survey.modules.first { $0.id == id })
    }

    private func marked(_ state: ExperienceRenderState, _ survey: SurveyContent) -> [Int] {
        survey.modules.filter { state.answerModel(for: $0).showsError }.map(\.id)
    }

    private func element(in container: UIView, top: CGFloat) -> UIAccessibilityElement {
        let element = UIAccessibilityElement(accessibilityContainer: container)
        element.isAccessibilityElement = true
        element.accessibilityFrame = CGRect(x: 20, y: top, width: 200, height: 20)
        return element
    }
}
