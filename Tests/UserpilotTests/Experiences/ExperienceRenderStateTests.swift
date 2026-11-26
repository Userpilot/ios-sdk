//
//  ExperienceRenderStateTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Verifies render-state event identity, native teardown and retained form values.
//

import Combine
import UIKit
import XCTest

@testable import Userpilot

final class ExperienceRenderStateTests: XCTestCase {
    private var userpilot: MockUserpilot!
    /// Survey step outcomes (submitted or skipped) reported so far (`recordStepOutcome`).
    private var stepEvents: [String] = []

    override func setUp() {
        super.setUp()
        userpilot = MockUserpilot(config: Userpilot.Config(token: "RENDER-\(UUID().uuidString)").defaultInstance(false))
        userpilot.themeHandler.onMergeExperienceThemes = { _, theme, _ in
            ThemeData(carousel: theme ?? ExperienceTheme(), slideOut: theme ?? ExperienceTheme(), survey: nil)
        }
        userpilot.themeHandler.onMergeSurveyThemes = { _, theme in theme ?? MockContentFactory.makeSurveyTheme() }
    }

    override func tearDown() {
        userpilot = nil
        stepEvents = []
        super.tearDown()
    }

    func testRepeatedStartAppearanceAndRedrawReportSeenOnlyOnce() throws {
        let content = try flow()
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .flow(content: content) }
        let state = ExperienceRenderState(.flow(ExperienceViewModel(container: userpilot.container)))
        let seen = expectation(description: "flow and initial step seen")
        seen.expectedFulfillmentCount = 2
        seen.assertForOverFulfill = true
        var events: [String] = []
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { event in
            events.append(event.eventName)
            seen.fulfill()
        }
        state.start()
        state.start()
        state.appeared()
        state.refresh()
        state.appeared()
        wait(for: [seen], timeout: 2)
        XCTAssertEqual(
            events,
            [
                SDKEventsName.flowExperienceSeen.rawValue,
                SDKEventsName.flowExperienceStepSeen.rawValue
            ])
    }

    func testRepeatedCloseWaitsForNativeCompletionAndOnlyReportsOnce() throws {
        let content = try flow()
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .flow(content: content) }
        let state = ExperienceRenderState(.flow(ExperienceViewModel(container: userpilot.container)))
        var nativeCompletion: (() -> Void)?
        var dismissalCount = 0
        var eventCount = 0
        state.dismiss = { nativeCompletion = $0 }
        userpilot.experiencesPublisher.onExperienceDidFinishDismissing = { dismissalCount += 1 }
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { _ in eventCount += 1 }
        state.start()
        state.userClose()
        state.userClose()
        XCTAssertEqual(eventCount, 1)
        XCTAssertEqual(dismissalCount, 0)
        try XCTUnwrap(nativeCompletion)()
        XCTAssertEqual(dismissalCount, 1)
    }

    func testSurveyAnswerSurvivesRootRecreationAndSubmitsExistingPayload() throws {
        let survey = MockContentFactory.makeSurveyContent()
        let step = try XCTUnwrap(survey.modules.first)
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .survey(content: survey) }
        let state = ExperienceRenderState(.survey(SurveyViewModel(container: userpilot.container)))
        var events: [SDKEvent] = []
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { events.append($0) }
        state.start()
        state.updateAnswer(for: step) { $0.rating = 4 }
        _ = UPExperienceRootView(state: state, width: 390)
        _ = UPExperienceRootView(state: state, width: 844)
        state.refresh()
        XCTAssertEqual(state.answer(for: step).rating, 4)
        state.submitSurvey()
        XCTAssertEqual(events.first?.eventName, SDKEventsName.surveyExperienceStepSubmitted.rawValue)
        XCTAssertEqual(state.answer(for: step).payload(for: step)?["value"] as? Int, 4)
    }

    func testListThankYouContinuationStartsOnlyAfterNativeDismissal() throws {
        var payload = MockContentFactory.makeSurveyContentPayload()
        var body = try XCTUnwrap(payload["surveys"] as? [String: Any])
        body["type"] = "list"
        body["modules"] = [
            ["id": 1, "type": "open_text", "is_required": false],
            ["id": 2, "type": "completed", "metadata": ["enabled": true]]
        ]
        payload["surveys"] = body
        let survey = try XCTUnwrap(payload.toJSONString()?.toSurveyContent()?.surveyContent)
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .survey(content: survey) }
        var handoffs = 0
        var finished = 0
        var completion: (() -> Void)?
        userpilot.experiencesPublisher.onHasNextFlowStep = { true }
        userpilot.experiencesPublisher.onShowThankYouMessage = { _, _, _ in handoffs += 1 }
        userpilot.experiencesPublisher.onExperienceDidFinishDismissing = { finished += 1 }
        let state = ExperienceRenderState(.survey(SurveyViewModel(container: userpilot.container)))
        state.dismiss = { completion = $0 }
        state.start()
        state.submitSurvey()
        XCTAssertEqual(handoffs, 0)
        XCTAssertEqual(finished, 0)
        try XCTUnwrap(completion)()
        XCTAssertEqual(handoffs, 1)
        XCTAssertEqual(finished, 0)
    }

    func testNPSBucketBoundariesAndPublishedScoreUseDisplayedZeroBasedScore() throws {
        let nps = try scoreBasedNPS()
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .nps(content: nps) }
        var published: [SDKEvent] = []
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { published.append($0) }
        for (score, key) in [
            (0, "detractors"), (6, "detractors"), (7, "passives"),
            (8, "passives"), (9, "promoters"), (10, "promoters")
        ] {
            let state = ExperienceRenderState(.nps(NPSViewModel(container: userpilot.container)))
            state.start()
            state.selectNPSScore(score + 1)
            XCTAssertEqual(state.followUp?.key, key)
            XCTAssertEqual(state.completedData?.header, key)
            state.submitNPS()
            state.submitNPS()
            XCTAssertEqual(published.last?.eventPayload["score"] as? Int, score)
            XCTAssertEqual(published.last?.eventPayload["follow_up_question_key"] as? String, key)
        }
        XCTAssertEqual(published.count, 6)
    }

    /// The outcome goes out at the tap, before the card starts closing; the release follows native removal.
    func testSlideoutCompletionEventIsReportedAtTheTap_beforeNativeRemoval() throws {
        let original = try flow()
        let slideout = FlowContent(id: original.id, type: .slideout, steps: original.steps,
                                   mobileTheme: original.mobileTheme, screens: [], screenType: .all, localeCode: "en")
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .flow(content: slideout) }
        let state = ExperienceRenderState(.flow(ExperienceViewModel(container: userpilot.container)))
        var nativeCompletion: (() -> Void)?
        var calls: [String] = []
        state.dismiss = { nativeCompletion = $0 }
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { calls.append($0.eventName) }
        userpilot.experiencesPublisher.onExperienceDidFinishDismissing = { calls.append("removed") }
        state.start()
        state.flowAction()
        XCTAssertEqual(calls, [SDKEventsName.flowExperienceStepCompleted.rawValue,
                               SDKEventsName.flowExperienceCompleted.rawValue])
        try XCTUnwrap(nativeCompletion)()
        XCTAssertEqual(calls.last, "removed")
    }

    func testNPSCloseSubmitsScoreButDoesNotSubmitUnsentFeedback() throws {
        let nps = try XCTUnwrap(MockContentFactory.makeNPSContentPayload().toJSONString()?.toNPSContent()?.npsContent)
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .nps(content: nps) }
        var events: [SDKEvent] = []
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { events.append($0) }
        let state = ExperienceRenderState(.nps(NPSViewModel(container: userpilot.container)))
        state.start()
        state.selectNPSScore(8)
        state.npsFeedback = "Draft feedback"
        state.userClose()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.eventPayload["score"] as? Int, 7)
        XCTAssertEqual(events.first?.eventPayload["feedback"] as? String, "")
        XCTAssertEqual(events.first?.eventPayload["follow_up_question_key"] as? String, "nps_followup")
    }

    /// A score tap landing after the score stage, such as on the scale still sliding out, is ignored, as on Android.
    func testNPSScoreTap_countsOnlyOnTheScoreStage() throws {
        let nps = try scoreBasedNPS()
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .nps(content: nps) }
        var published: [SDKEvent] = []
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { published.append($0) }
        let state = ExperienceRenderState(.nps(NPSViewModel(container: userpilot.container)))
        state.start()

        state.selectNPSScore(9)
        state.selectNPSScore(2)
        XCTAssertEqual(state.npsStep, 1)
        XCTAssertEqual(state.npsScore, 9)

        state.submitNPS()
        state.selectNPSScore(2)
        state.submitNPS()
        XCTAssertEqual(state.npsStep, 2)
        XCTAssertEqual(published.count, 1)
        XCTAssertEqual(published.first?.eventPayload["score"] as? Int, 8)

        // "Update score" returns to the score stage, where a tap counts again.
        let revised = ExperienceRenderState(.nps(NPSViewModel(container: userpilot.container)))
        revised.start()
        revised.selectNPSScore(9)
        revised.updateNPSScore()
        revised.selectNPSScore(2)
        XCTAssertEqual(revised.npsScore, 2)
        XCTAssertEqual(revised.npsStep, 1)
    }

    /// "Update score" goes back only from the feedback stage, as Android's `reviseNPSScore` does; a late tap on the
    /// thank-you stage would reopen the scale and let the answer be submitted twice.
    func testUpdateScore_returnsToTheScaleOnlyFromTheFeedbackStage() throws {
        let nps = try scoreBasedNPS()
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .nps(content: nps) }
        var published: [SDKEvent] = []
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { published.append($0) }
        let state = ExperienceRenderState(.nps(NPSViewModel(container: userpilot.container)))
        state.start()
        state.selectNPSScore(9)
        state.submitNPS()

        state.updateNPSScore()
        state.selectNPSScore(2)
        state.submitNPS()

        XCTAssertEqual(state.npsStep, 2)
        XCTAssertEqual(state.npsScore, 9)
        XCTAssertEqual(published.count, 1)
    }

    private func flow() throws -> FlowContent {
        try XCTUnwrap(MockContentFactory.makeFlowContentPayload().toJSONString()?.toFlowContent()?.flowContent)
    }

    private func scoreBasedNPS() throws -> NPSContent {
        var payload = MockContentFactory.makeNPSContentPayload()
        var nps = try XCTUnwrap(payload["nps"] as? [String: Any])
        var content = try XCTUnwrap(nps["content"] as? [String: Any])
        var followUp: [String: Any] = ["type": "score_based"]
        var completed: [String: Any] = ["type": "score_based"]
        for key in ["detractors", "passives", "promoters"] {
            followUp[key] = ["key": key, "question": key]
            completed[key] = ["header": key, "button": ["enabled": true]]
        }
        content["follow_up"] = followUp
        content["completed"] = completed
        nps["content"] = content
        payload["nps"] = nps
        return try XCTUnwrap(payload.toJSONString()?.toNPSContent()?.npsContent)
    }
}

// MARK: - Per-question answers

extension ExperienceRenderStateTests {
    func testEditingOneAnswerNotifiesOnlyThatQuestion() throws {
        let (state, survey) = try startedListSurvey()
        let openText = try XCTUnwrap(survey.modules.first { $0.type == .openText })
        let email = try XCTUnwrap(survey.modules.first { $0.type == .singleInput })
        var counts = (state: 0, own: 0, other: 0)
        let subscriptions: [AnyCancellable] = [
            state.objectWillChange.sink { counts.state += 1 },
            state.answerModel(for: openText).objectWillChange.sink { counts.own += 1 },
            state.answerModel(for: email).objectWillChange.sink { counts.other += 1 }
        ]
        var remeasures = 0
        state.didChange = { remeasures += 1 }
        state.updateText(for: openText) { $0.updateText("hello", for: openText) }
        XCTAssertGreaterThan(counts.own, 0)
        XCTAssertEqual(counts.other, 0)
        XCTAssertEqual(counts.state, 0, "Typing doesn't redraw every question")
        XCTAssertEqual(remeasures, 0, "Text inputs have fixed heights, so typing never re-measures the card")
        XCTAssertEqual(state.answer(for: openText).text, "hello")
        let choices = try XCTUnwrap(survey.modules.first { $0.type == .multipleChoice })
        state.updateAnswer(for: choices) { $0.toggleChoice(2, for: choices) }
        XCTAssertEqual(remeasures, 1, "A choice can reveal the Other field, so the host re-measures")
        withExtendedLifetime(subscriptions) {}
    }

    func testCanSubmitPublishesOnlyWhenValidityChanges() throws {
        let (state, survey) = try startedListSurvey()
        let rating = try XCTUnwrap(survey.modules.first { $0.type == .likert })
        XCTAssertFalse(state.canSubmit, "The rating is required")
        var stateChanges = 0
        let subscription = state.objectWillChange.sink { stateChanges += 1 }
        state.updateAnswer(for: rating) { $0.rating = 4 }
        XCTAssertTrue(state.canSubmit)
        XCTAssertEqual(stateChanges, 1)
        state.updateAnswer(for: rating) { $0.rating = 5 }
        XCTAssertEqual(stateChanges, 1, "Still valid: nothing to publish")
        withExtendedLifetime(subscription) {}
    }

    private func startedListSurvey() throws -> (ExperienceRenderState, SurveyContent) {
        let survey = try MockContentFactory.makeQuestionSurvey(type: .list)
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .survey(content: survey) }
        let state = ExperienceRenderState(.survey(SurveyViewModel(container: userpilot.container)))
        state.start()
        return (state, survey)
    }
}

// MARK: - Stale taps

extension ExperienceRenderStateTests {
    /// A second tap on the Next the user saw for step 0 lands after step 1 is on screen: it is ignored, not taken as
    /// an answer to step 1.
    func testASubmitTapForAStepNoLongerCurrent_isIgnored() throws {
        let (state, model) = try startedStepSurvey()

        state.submitSurvey(expectedStep: 0)
        state.submitSurvey(expectedStep: 0)

        XCTAssertEqual(model.currentStep, 1)
        XCTAssertEqual(stepEvents.count, 1)
    }

    /// A submit arriving while one is still being handed to the survey (here from inside its own event) is ignored.
    func testASubmitWhileOneIsInFlight_isIgnored() throws {
        let (state, model) = try startedStepSurvey()
        var reentered = false
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { [weak self] event in
            self?.recordStepOutcome(event)
            guard !reentered else { return }
            reentered = true
            state.submitSurvey()
        }

        state.submitSurvey()

        XCTAssertEqual(model.currentStep, 1)
        XCTAssertEqual(stepEvents.count, 1)
        state.submitSurvey()
        XCTAssertEqual(model.currentStep, 2, "The next step submits once the survey has moved on")
    }

    /// Three optional open-text steps; `stepEvents` records each submitted or skipped step.
    private func startedStepSurvey() throws -> (ExperienceRenderState, SurveyViewModel) {
        let survey = try MockContentFactory.makeSurvey(type: .step, modules: (1...3).map {
            ["id": $0, "type": "open_text", "is_required": false]
        })
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .survey(content: survey) }
        userpilot.experiencesPublisher.onPublishInternalSDKEvent = { [weak self] in self?.recordStepOutcome($0) }
        let model = SurveyViewModel(container: userpilot.container)
        let state = ExperienceRenderState(.survey(model))
        state.start()
        return (state, model)
    }

    private func recordStepOutcome(_ event: SDKEvent) {
        let outcomes = [SDKEventsName.surveyExperienceStepSubmitted, .surveyExperienceStepSkipped].map(\.rawValue)
        if outcomes.contains(event.eventName) { stepEvents.append(event.eventName) }
    }
}

// MARK: - Image models

extension ExperienceRenderStateTests {
    /// Sizes come from payload numbers; an absurd natural size must not trap while keying the model.
    func testImageModelKeyToleratesNonFiniteAndHugeSizes() {
        let state = ExperienceRenderState(
            .thankYou(MockContentFactory.makeSurveyContent(), MockContentFactory.makeSurveyTheme()))
        let loader = MockImageLoader()
        for size in [CGSize(width: 10, height: CGFloat.infinity), CGSize(width: 10, height: 1e30)] {
            let model = state.imageModel(url: "https://example.com/a.png", blurHash: nil, size: size, loader: loader)
            XCTAssertTrue(model === state.imageModel(
                url: "https://example.com/a.png", blurHash: nil, size: size, loader: loader))
        }
    }
}

// MARK: - Header spacing

extension ExperienceRenderStateTests {
    /// The close symbol (16 pt in a 44 pt target) or the NPS chip's own edge sits the edge spacing below the
    /// card edge: 24 pt on dialogs and sheets, 16 pt on full-screen content.
    func testHeaderTopPaddingPutsTheCloseSymbolOrNPSChipTheEdgeSpacingBelowTheEdge() {
        let thankYou = ExperienceRenderState(
            .thankYou(MockContentFactory.makeSurveyContent(), MockContentFactory.makeSurveyTheme()))
        XCTAssertEqual(thankYou.headerTopPadding(edge: UPExperienceLayout.cardEdgeSpacing), 10)
        XCTAssertEqual(thankYou.headerTopPadding(edge: UPExperienceLayout.spacing), 2)
        let nps = ExperienceRenderState(.nps(NPSViewModel(container: userpilot.container)))
        XCTAssertEqual(nps.headerTopPadding(edge: UPExperienceLayout.cardEdgeSpacing), 24)
        XCTAssertEqual(nps.headerTopPadding(edge: UPExperienceLayout.spacing), 16)
    }
}
