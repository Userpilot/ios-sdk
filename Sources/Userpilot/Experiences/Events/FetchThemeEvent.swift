//
//  FetchThemeEvent.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/08/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  Builds a theme request by ID or by the host app's theme title.
//

internal struct FetchThemeEvent: SDKEvent {

    // MARK: - Properties

    let key: ThemeKey
    let token: String

    // MARK: - SDKEvent Conformance

    var eventName: String {
        return SDKEventsName.fetchExperienceTheme.rawValue
    }

    var eventPayload: [String: Any] {
        switch key {
        case .id(let themeId):
            return ["app_token": token, "theme_id": themeId]
        case .title(let title):
            return ["app_token": token, "theme_title": title]
        }
    }
}
