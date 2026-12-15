//
//  SDKEventTests.swift
//  Userpilot SDK
//

import XCTest
@testable import Userpilot

final class SDKEventTests: XCTestCase {

    func testSDKEventCloseHelpersAndContentMetadata() {
        let flowSeen = FlowExperienceActionEvent.seen(flowId: 11)
        let flowDismissed = FlowExperienceActionEvent.dismissed(flowId: 11, stepId: 4)
        let surveySeen = SurveyExperienceActionEvent.seen(surveyId: 22, submissionId: 100)
        let npsDismissed = NPSExperienceActionEvent.dismissed

        XCTAssertTrue(flowDismissed.isEventForCloseExperience())
        XCTAssertFalse(flowSeen.isEventForCloseExperience())
        XCTAssertTrue(npsDismissed.isEventForCloseNPSExperience())
        XCTAssertEqual(flowSeen.experience?.type, .flow)
        XCTAssertEqual(flowSeen.experience?.id, 11)
        XCTAssertEqual(surveySeen.experience?.type, .survey)
        XCTAssertEqual(surveySeen.experience?.id, 22)
        XCTAssertTrue(flowSeen.isSeenContentEvent())
        XCTAssertTrue(surveySeen.isSeenContentEvent())
    }

    func testFlowEventsExposeExpectedNamesPayloadsAndDeepLinkFlags() {
        let seen = FlowExperienceActionEvent.seen(flowId: 10)
        let dismissed = FlowExperienceActionEvent.dismissed(flowId: 10, stepId: 3)
        let completed = FlowExperienceActionEvent.completed(flowId: 10, hasDeepLink: true)
        let stepSeen = FlowExperienceStepActionEvent.seen(flowId: 10, stepId: 2)
        let stepCompleted = FlowExperienceStepActionEvent.completed(flowId: 10, stepId: 2)

        XCTAssertEqual(seen.eventName, SDKEventsName.flowExperienceSeen.rawValue)
        XCTAssertEqual(seen.eventPayload["mobile_content_id"] as? Int, 10)
        XCTAssertEqual(dismissed.eventName, SDKEventsName.flowExperienceDismissed.rawValue)
        XCTAssertEqual(dismissed.eventPayload["step_id"] as? Int, 3)
        XCTAssertEqual(completed.eventName, SDKEventsName.flowExperienceCompleted.rawValue)
        XCTAssertTrue(completed.hasDeepLink)
        XCTAssertEqual(stepSeen.eventName, SDKEventsName.flowExperienceStepSeen.rawValue)
        XCTAssertEqual(stepSeen.eventPayload["step_id"] as? Int, 2)
        XCTAssertEqual(stepCompleted.eventName, SDKEventsName.flowExperienceStepCompleted.rawValue)
    }

    func testSurveyEventsExposeExpectedNamesPayloadsAndDeepLinkFlags() {
        let seen = SurveyExperienceActionEvent.seen(surveyId: 20, submissionId: 300)
        let dismissed = SurveyExperienceActionEvent.dismissed(
            surveyId: 20,
            submissionId: 300,
            moduleId: 5,
            type: "open_text"
        )
        let completed = SurveyExperienceActionEvent.completed(
            surveyId: 20,
            submissionId: 300,
            hasDeepLink: true
        )
        let submitted = SurveyExperienceActionEvent.submitted(
            surveyId: 20,
            submissionId: 300,
            feedback: [["value": "ok"]]
        )
        let stepSeen = SurveyExperienceStepActionEvent.seen(
            surveyId: 20,
            submissionId: 300,
            moduleId: 5,
            type: "open_text"
        )
        let stepSkipped = SurveyExperienceStepActionEvent.skipped(
            surveyId: 20,
            submissionId: 300,
            moduleId: 5,
            type: "open_text"
        )
        let stepSubmitted = SurveyExperienceStepActionEvent.submitted(
            surveyId: 20,
            submissionId: 300,
            moduleId: 5,
            type: "open_text",
            feedback: "answer"
        )

        XCTAssertEqual(seen.eventName, SDKEventsName.surveyExperienceSeen.rawValue)
        XCTAssertEqual(seen.eventPayload["survey_id"] as? Int, 20)
        XCTAssertEqual(seen.eventPayload["submission_id"] as? Int64, 300)
        XCTAssertEqual(dismissed.eventPayload["module_id"] as? Int, 5)
        XCTAssertEqual(dismissed.eventPayload["type"] as? String, "open_text")
        XCTAssertTrue(completed.hasDeepLink)
        XCTAssertEqual(submitted.eventName, SDKEventsName.surveyExperienceSubmitted.rawValue)
        XCTAssertNotNil(submitted.eventPayload["feedback"])
        XCTAssertEqual(stepSeen.eventName, SDKEventsName.surveyExperienceStepSeen.rawValue)
        XCTAssertEqual(stepSkipped.eventName, SDKEventsName.surveyExperienceStepSkipped.rawValue)
        XCTAssertEqual(stepSubmitted.eventName, SDKEventsName.surveyExperienceStepSubmitted.rawValue)
        XCTAssertEqual(stepSubmitted.eventPayload["feedback"] as? String, "answer")
    }

    func testNPSEventsExposeExpectedNamesAndPayloads() {
        let seen = NPSExperienceActionEvent.seen
        let dismissed = NPSExperienceActionEvent.dismissed
        let submitted = NPSExperienceActionEvent.submitted(
            score: 9,
            npsKey: "score-key",
            feedback: "great",
            feedbackKey: "feedback-key"
        )

        XCTAssertEqual(seen.eventName, SDKEventsName.npsExperienceSeen.rawValue)
        XCTAssertTrue(seen.eventPayload.isEmpty)
        XCTAssertEqual(dismissed.eventName, SDKEventsName.npsExperienceDismissed.rawValue)
        XCTAssertEqual(submitted.eventName, SDKEventsName.npsExperienceSubmitted.rawValue)
        XCTAssertEqual(submitted.eventPayload["score"] as? Int, 9)
        XCTAssertEqual(submitted.eventPayload["survey_question_key"] as? String, "score-key")
        XCTAssertEqual(submitted.eventPayload["feedback"] as? String, "great")
        XCTAssertEqual(submitted.eventPayload["follow_up_question_key"] as? String, "feedback-key")
    }

    func testFetchAndPushEventsExposeExpectedPayloads() {
        let theme = FetchThemeEvent(key: .id(7), token: "app-token")
        let content = FetchExperienceEvent(experienceId: "mobile:1")
        let pushToken = PushNotificationTokenEvent(appToken: "app-token", userId: "user-1", token: "device-token")
        let opened = PushNotificationOpenedEvent(payload: ["notification_id": "n1"])
        let logout = UserLogoutEvent(appToken: "app-token", userId: "user-1", token: "device-token")

        XCTAssertEqual(theme.eventName, SDKEventsName.fetchExperienceTheme.rawValue)
        XCTAssertEqual(theme.eventPayload["theme_id"] as? Int, 7)
        XCTAssertEqual(theme.eventPayload["app_token"] as? String, "app-token")
        XCTAssertEqual(content.eventName, SDKEventsName.fetchExperienceContent.rawValue)
        XCTAssertEqual(content.eventPayload["mobile_content_token"] as? String, "mobile:1")
        XCTAssertEqual(pushToken.eventName, SDKEventsName.pushNotificationToken.rawValue)
        XCTAssertEqual(pushToken.eventPayload["token"] as? String, "device-token")
        XCTAssertEqual(opened.eventName, SDKEventsName.pushNotificationOpened.rawValue)
        XCTAssertEqual(opened.eventPayload["notification_id"] as? String, "n1")
        XCTAssertEqual(logout.eventName, SDKEventsName.userLogout.rawValue)
        XCTAssertEqual(logout.eventPayload["user_id"] as? String, "user-1")
    }

    func testAppThemeFetchSendsTitleInsteadOfId() {
        let theme = FetchThemeEvent(key: .title("Brand Dark"), token: "app-token")

        XCTAssertEqual(theme.eventName, SDKEventsName.fetchExperienceTheme.rawValue)
        XCTAssertEqual(theme.eventPayload["theme_title"] as? String, "Brand Dark")
        XCTAssertEqual(theme.eventPayload["app_token"] as? String, "app-token")
        XCTAssertNil(theme.eventPayload["theme_id"])
    }

    /// Verifies the event kinds eligible for offline persistence and replay.
    private static let offlineEligibleEventNames: Set<String> = [
        "seen_mobile_content",
        "dismissed_mobile_content",
        "complete_mobile_content",
        "seen_mobile_content_step",
        "completed_mobile_content_step",
        "clicked_mobile_content_cta",
        "mobile_content_error",
        "seen_survey",
        "dismissed_survey",
        "completed_survey",
        "completed_survey_module_batch",
        "seen_survey_module",
        "skipped_survey_module",
        "completed_survey_module",
        "seen_NPS",
        "dismiss_NPS",
        "NPS_feedback",
        "opened_push_notification"
    ]

    private static let offlineIneligibleEventNames: Set<String> = [
        "get_mobile_content",
        "fetch_theme",
        "user_token",
        "user_logout"
    ]

    func testOfflineEligibleEventNamesAreExactlyTheCrossPlatformSet() {
        let eligible = Set(SDKEventsName.allCases.filter { $0.isOfflineEligible }.map { $0.rawValue })

        XCTAssertEqual(eligible, Self.offlineEligibleEventNames)
        XCTAssertEqual(Self.offlineEligibleEventNames.count, 18)
        XCTAssertEqual(
            Set(SDKEventsName.allCases.map { $0.rawValue }),
            Self.offlineEligibleEventNames.union(Self.offlineIneligibleEventNames)
        )
    }

    func testEachOfflineEligibleEventResolvesTrueThroughSDKEvent() {
        for name in Self.offlineEligibleEventNames.sorted() {
            XCTAssertTrue(
                MockSDKEvent(eventName: name).isOfflineEligible,
                "\(name) should be offline eligible"
            )
        }
    }

    func testEachIneligibleEventResolvesFalseThroughSDKEvent() {
        for name in Self.offlineIneligibleEventNames.sorted() {
            XCTAssertFalse(
                MockSDKEvent(eventName: name).isOfflineEligible,
                "\(name) should not be offline eligible"
            )
        }
    }

    func testUnknownEventNameIsNotOfflineEligible() {
        XCTAssertFalse(
            MockSDKEvent(eventName: "something_new").isOfflineEligible,
            "something_new is not a known SDK event and must not be offline eligible"
        )
    }
}
