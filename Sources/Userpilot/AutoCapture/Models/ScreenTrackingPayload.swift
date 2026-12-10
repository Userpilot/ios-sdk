//
//  ScreenTrackingPayload.swift
//  Userpilot SDK
//
//  Created by Userpilot on 28/03/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Describes a captured screen and its controller, title and container metadata.
//

/// Payload containing comprehensive screen tracking information for auto capture events.
internal struct ScreenTrackingPayload: Equatable {
    // MARK: - Properties

    /// The current screen name
    let currentScreen: String

    /// The class name of the current screen's view controller
    let screenClass: String

    /// The type of screen (e.g., "ViewController", "NavigationController")
    let screenType: String

    /// The navigation title of the screen
    let navigationTitle: String?

    /// Whether this view controller is a Userpilot container class
    let isUserpilotContainerClass: Bool

    /// The accessibilityIdentifier of the view controller
    let vcAccessibilityIdentifier: String?

    /// The accessibilityLabel of the view controller
    let vcAccessibilityLabel: String?

    /// True when SwiftUI resolved this screen to the same name/title as the previous screen context.
    var screenNameMatchesPreviousScreen: Bool?

    /// True when this payload represents a `UIAlertController`
    /// (including subclasses) — dialog autocapture instead of a screen event.
    var isDialogPresentation: Bool = false

    /// Alert title from `UIAlertController.title` when `isDialogPresentation` is true.
    var alertTitle: String?

    /// Alert message from `UIAlertController.message`.
    var alertMessage: String?

    /// The framework resolved from the owner and native surface when captured.
    /// Hybrid stores UIKit or SwiftUI here so deferred screens and reloads retain
    /// their origin without reading another instance or the current visible view.
    var appFramework: Userpilot.AppFramework?

    /// The developer name or app view type of a SwiftUI-owned hosting controller. When set,
    /// it is the screen identity and interaction title under every framework setting.
    var hostedScreenName: String?

    /// Root-down hierarchy of the visible controllers, sent as `screen_hierarchy`.
    var screenHierarchy: String?

    /// Back stack of the navigation controller showing the screen, sent as `screen_stack`.
    var screenStack: String?

    /// Wrapper or manual screen's registered component, sent as `screen_component`.
    var screenComponent: String?
}

// MARK: - Screen events

extension ScreenTrackingPayload {
    /// Native screen identity follows the resolved framework; hierarchy and stack never change it.
    func toScreenEvent(framework: Userpilot.AppFramework?) -> Event {
        Event(
            type: .screen(screenEventIdentity(framework: framework)),
            properties: toDictionary(),
            screen: toEventDictionary()
        )
    }

    /// Manual and wrapper screens keep the caller's title and send only their source and a usable
    /// registered component, which additionally identifies the destination.
    func toLightScreenEvent(source: String) -> Event {
        var metadata = [Constants.AutoCapture.source: source]
        if let component = boundedScreenComponent {
            metadata[Constants.AutoCapture.screenComponent] = component
        }
        return Event(type: .screen(currentScreen), properties: metadata)
    }

    /// The trimmed component, or nil when it is blank or longer than 256 UTF-8 bytes.
    private var boundedScreenComponent: String? {
        guard let component = screenComponent?.trim(), !component.isEmpty,
              component.utf8.count <= Self.maxScreenLabelBytes else { return nil }
        return component
    }

    private static let maxScreenLabelBytes = 256
}

// MARK: - Event dictionaries

extension ScreenTrackingPayload {
    /// Screen properties keep optional values when present, including an empty navigation title.
    func toDictionary() -> [String: Any] {
        var dict: [String: Any] = [
            Constants.AutoCapture.screenName: currentScreen,
            Constants.AutoCapture.screenClass: screenClass,
            Constants.AutoCapture.screenType: screenType,
            Constants.AutoCapture.isUserpilotContainerClass: isUserpilotContainerClass,
            Constants.AutoCapture.source: Constants.AutoCapture.autoCaptureSourceValue
        ]

        if let navigationTitle = navigationTitle {
            dict[Constants.AutoCapture.navigationTitle] = navigationTitle
        }

        if let vcAccessibilityIdentifier = vcAccessibilityIdentifier {
            dict[Constants.AutoCapture.vcAccessibilityIdentifier] = vcAccessibilityIdentifier
        }

        if let vcAccessibilityLabel = vcAccessibilityLabel {
            dict[Constants.AutoCapture.vcAccessibilityLabel] = vcAccessibilityLabel
        }

        if let screenNameMatchesPreviousScreen {
            dict[Constants.AutoCapture.screenNameMatchesPreviousScreen] = screenNameMatchesPreviousScreen
        }

        if let appFramework = appFramework {
            dict[Constants.AutoCapture.uiFramework] = appFramework.rawValue
        }

        if let screenHierarchy {
            dict[Constants.AutoCapture.screenHierarchy] = screenHierarchy
        }

        if let screenStack {
            dict[Constants.AutoCapture.screenStack] = screenStack
        }
        return dict
    }

    /// Native interaction context omits an empty navigation title and carries the screen name, class,
    /// hierarchy and component sent with the screen event; the stack and other screen-only metadata stay off.
    func toEventDictionary() -> [String: String] {
        var screen = [Constants.AutoCapture.screenTitle: hostedScreenName ?? screenClass]
        // Title-only payloads (manual screens) have no controller, so their name and class just repeat the title.
        if !screenType.isEmpty {
            screen[Constants.AutoCapture.screenName] = currentScreen
            screen[Constants.AutoCapture.screenClass] = screenClass
        }
        if let navigationTitle, !navigationTitle.isEmpty {
            screen[Constants.AutoCapture.navigationTitle] = navigationTitle
        }
        if let screenHierarchy {
            screen[Constants.AutoCapture.screenHierarchy] = screenHierarchy
        }
        if let boundedScreenComponent {
            screen[Constants.AutoCapture.screenComponent] = boundedScreenComponent
        }
        return screen
    }

    /// Wrapper interactions provide their own hierarchy; they repeat the tracked class as title and the
    /// component the screen event sent.
    func toWrapperEventDictionary() -> [String: String] {
        var screen = [Constants.AutoCapture.screenTitle: screenClass]
        if let boundedScreenComponent {
            screen[Constants.AutoCapture.screenComponent] = boundedScreenComponent
        }
        return screen
    }
}

// MARK: - Capture identity and hierarchy

extension ScreenTrackingPayload {
    /// A named SwiftUI-owned host uses its hosted name under every setting. Otherwise UIKit
    /// keeps controller identity and SwiftUI uses its resolved logical name when present.
    func screenEventIdentity(framework: Userpilot.AppFramework?) -> String {
        if let hostedScreenName { return hostedScreenName }
        guard framework == .SwiftUI else { return screenClass }
        let logicalName = currentScreen.trimmingCharacters(in: .whitespacesAndNewlines)
        return logicalName.isEmpty ? screenClass : logicalName
    }

    /// Diagnostic comparison for SwiftUI destinations that inherit a previous navigation title.
    func matchesPreviousScreen(_ previousScreen: ScreenTrackingPayload?, framework: Userpilot.AppFramework?) -> Bool {
        guard framework == .SwiftUI, let previousScreen else { return false }
        let currentScreen = self.currentScreen.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !currentScreen.isEmpty else { return false }

        let previousValues = [
            previousScreen.currentScreen,
            previousScreen.navigationTitle
        ]
        .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }

        return previousValues.contains(currentScreen)
    }

    /// Replaces an unresolved owning controller using the original, untrimmed screen class.
    func replaceUnknownScreenPlaceholder(in hierarchy: String) -> String {
        let placeholder = Constants.AutoCapture.unknownScreenHierarchyPlaceholder
        guard hierarchy.contains(placeholder), !screenClass.isEmpty else { return hierarchy }
        return hierarchy.replacingOccurrences(of: placeholder, with: screenClass)
    }

    /// Appends the escaped screen class only when both the supplied hierarchy and class are nonempty.
    func buildHierarchyPath(_ hierarchy: String) -> String {
        guard !hierarchy.isEmpty else { return hierarchy }
        let screenClass = self.screenClass.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !screenClass.isEmpty else { return hierarchy }
        let escaped = screenClass.replacingOccurrences(of: "\"", with: "\\\"")
        return hierarchy + ";\(escaped)"
    }
}

// MARK: - Manual screen tracking

extension ScreenTrackingPayload {
    init(screenTitle: String, appFramework: Userpilot.AppFramework? = nil, screenComponent: String? = nil) {
        self.init(
            currentScreen: screenTitle,
            screenClass: screenTitle,
            screenType: "",
            navigationTitle: nil,
            isUserpilotContainerClass: false,
            vcAccessibilityIdentifier: nil,
            vcAccessibilityLabel: nil
        )
        self.appFramework = appFramework
        self.screenComponent = screenComponent
    }
}
