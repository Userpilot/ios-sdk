//
//  Constants+AutoCapture.swift
//  Userpilot SDK
//
//  Created by Userpilot on 08/07/2026.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  Dictionary / JSON keys for Auto Capture payloads (UIKit, SwiftUI helpers, and screen context).
//

import Foundation

extension Constants {

    /// Dictionary / JSON keys for Auto Capture payloads (UIKit, SwiftUI helpers, and screen context).
    enum AutoCapture {

        // MARK: - Event envelope

        static let internalProperties = "internal_properties"
        static let nestedProperties = "properties"
        static let rawInteractionType = "raw_interaction_type"
        static let uiFramework = "ui_framework"

        // MARK: - Screen context (`buildScreenDictionary` / tracking payload)

        static let screen = "screen"
        static let screenName = "screen_name"
        static let screenClass = "screen_class"
        static let screenComponent = "screen_component"
        static let screenTitle = "title"
        static let screenType = "screen_type"
        static let navigationTitle = "navigation_title"
        static let currentScreen = "current_screen"
        static let isUserpilotContainerClass = "is_userpilot_container_class"
        static let vcAccessibilityIdentifier = "vc_accessibility_identifier"
        static let vcAccessibilityLabel = "vc_accessibility_label"
        static let screenHierarchy = "screen_hierarchy"
        static let screenStack = "screen_stack"

        static let source = "screen_source"
        static let autoCaptureSourceValue = "auto"
        static let manualCaptureSourceValue = "manual"

        static let tabName = "tab_name"
        static let tabIndex = "tab_index"

        /// `true` when a SwiftUI autocaptured screen resolved to the same name/title as the
        /// previous screen context, usually because UIKit exposed a stale navigation title.
        static let screenNameMatchesPreviousScreen = "screen_name_matches_previous_screen"

        // MARK: - Interaction (public properties)

        static let hierarchy = "hierarchy"
        static let interactionType = "interaction_type"
        static let targetClass = ElementPropertyKeys.targetClass.rawValue
        static let targetText = ElementPropertyKeys.targetText.rawValue
        static let accessibilityLabel = ElementPropertyKeys.accessibilityLabel.rawValue
        static let accessibilityIdentifier = ElementPropertyKeys.accessibilityIdentifier.rawValue
        static let targetAction = "target_action"
        static let ownerTargetClass = "owner_target_class"
        static let targetViewName = "target_view_name"
        static let placeholder = "placeholder"
        static let dialogTitle = "dialog_title"
        static let dialogMessage = "dialog_message"
        static let section = "section"

        // MARK: - Interaction (source / internal_properties)

        static let isChecked = "is_checked"
        static let selectedIndex = "selected_index"
        static let selectedValue = "selected_value"
        static let selectedDate = "selected_date"
        static let hasText = "has_text"
        static let textLength = "text_length"

        // MARK: - Element tracking payload

        /// Root segment when no owning `UIViewController` is found for a view (`UIView.userpilotResolvedScreenName()`).
        static let unknownScreenHierarchyPlaceholder = "UnknownScreen"

        // MARK: - SwiftUI resolver

        static let swiftUIView = "swiftui_view"

        // MARK: - Common `element_type` values (UIKit)

        static let elementTypeUIAlertController = "UIAlertController"

        // MARK: - Tab bar fallback label

        /// Prefix when `tabBarItem.title` is nil, e.g. `"Tab 1"`.
        static let defaultTabTitlePrefix = "Tab "

        // MARK: - High-frequency interaction debounce (text field, text view, slider)

        /// Quiet period after the last change before emitting a debounced `mobile_autocapture` event.
        static let interactionDebounceInterval: TimeInterval = 1.0

        // MARK: - Values

        static let reductText = "****"

        /// Upper bound for published `target_text`. Captured text is host content (a cell can
        /// render a whole JSON blob), so it is collapsed to one line and truncated past this
        /// length with `targetTextTruncationSuffix`.
        static let maxTargetTextLength = 256

        /// Marks `target_text` that was cut at `maxTargetTextLength`.
        static let targetTextTruncationSuffix = "…"
    }
}
