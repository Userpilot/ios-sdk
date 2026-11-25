//
//  NPSContent.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/02/2025.
//  Copyright © 2025 Userpilot. All rights reserved.
//
//  Decodes NPS content, feedback options and presentation settings received from the backend.
//

import Foundation
import UIKit

// MARK: - NPSContentData
internal struct NPSContentData: Codable {
    // A response can contain another content type; absence is not a decoding failure.
    let npsContent: NPSContent?

    enum CodingKeys: String, CodingKey {
        case npsContent = "nps"
    }
}

// MARK: - NPSContent
internal struct NPSContent: Codable {
    let localeCode: String
    let timeDelay: Int
    let content: NPSStep
    let npsTheme: NPSTheme
    let screens: [String]
    let screenType: ScreenType

    private enum CodingKeys: String, CodingKey {
        case content, screens
        case npsTheme = "theme_data"
        case screenType = "screen_type"
        case localeCode = "locale_code"
        case timeDelay = "time_delay"
    }

    var isForAllScreens: Bool {
        return screenType == .all
    }

    var delayDuration: TimeInterval {
        return TimeInterval(timeDelay)
    }

    /// The follow-up question for a score as chosen on screen (1–11 for the shown 0–10): one question for everyone,
    /// or one per category, 0–6 detractors, 7–8 passives and 9–10 promoters.
    func followUp(forSelection selection: Int) -> FollowUpQuestion? {
        let followUp = content.followUp
        if followUp.type == .universal, let all = followUp.all { return all }
        switch selection {
        case 1...7: return followUp.detractors
        case 8...9: return followUp.passives
        default: return followUp.promoters
        }
    }

    /// The closing message for a score, by the same categories as the follow-up question.
    func completed(forSelection selection: Int) -> CompletedData? {
        let completed = content.completed
        if completed.type == .universal, let all = completed.all { return all }
        switch selection {
        case 1...7: return completed.detractors
        case 8...9: return completed.passives
        default: return completed.promoters
        }
    }
}

// MARK: - String Extension for JSON Deserialization

internal extension String {
    /// Converts a JSON string into an `NPSContentData`; a failure is logged through `logger` and returns `nil`.
    func toNPSContent(logger: Logging? = nil) -> NPSContentData? {
        let data: NPSContentData? = toObject(logger: logger)
        return data?.npsContent == nil ? nil : data
    }
}
