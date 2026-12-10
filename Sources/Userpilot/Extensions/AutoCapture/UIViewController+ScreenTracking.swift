//
//  UIViewController+ScreenTracking.swift
//  Userpilot SDK
//
//  Created by Userpilot on 05/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Provides controller screen names and metadata through ScreenNameResolver,
//  and stores the custom screen name supplied by the SwiftUI bridge.
//

import UIKit

// The stable address of this private variable identifies the property's associated storage.
private var swiftUIScreenNameKey: UInt8 = 0

internal extension UIViewController {

    var userpilotSwiftUIScreenName: String? {
        get { objc_getAssociatedObject(self, &swiftUIScreenNameKey) as? String }
        set {
            objc_setAssociatedObject(
                self, &swiftUIScreenNameKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }

    func resolvedScreenNameForCapture() -> String {
        ScreenNameResolver.resolvedName(for: self)
    }

    func buildScreenHierarchy() -> String? {
        ScreenNameResolver.buildScreenHierarchy(for: self)
    }

    func buildScreenStack() -> String? {
        ScreenNameResolver.buildScreenStack(for: self)
    }

    /// Children this container shows: a navigation stack's top, the selected tab, the
    /// displayed pages, else the children whose views are in a window and not hidden.
    var visibleScreenHierarchyChildren: [UIViewController] {
        switch self {
        case let navigation as UINavigationController:
            return navigation.topViewController.map { [$0] } ?? []
        case let tabs as UITabBarController:
            return tabs.selectedViewController.map { [$0] } ?? []
        case let pages as UIPageViewController:
            return pages.viewControllers ?? []
        default:
            return children.filter { child in
                guard let view = child.viewIfLoaded else { return false }
                return view.window != nil && !view.isHidden
            }
        }
    }

    /// The screen this controller presents itself; alerts are dialogs, not screens.
    var presentedScreenHierarchyController: UIViewController? {
        guard let presented = presentedViewController, presented.presentingViewController === self,
              !presented.isBeingDismissed, !(presented is UIAlertController)
        else { return nil }
        return presented
    }

    /// Code identity in a screen hierarchy: a SwiftUI-owned host's app view type, else the
    /// class without generic arguments, kept to ASCII letters, digits, `_` and `.`. Controllers
    /// SwiftUI defines use their public UIKit base name, because their own class names are
    /// private and can change between iOS releases.
    var screenHierarchyComponent: String {
        let name = ScreenNameResolver.hostedViewTypeName(for: self) ?? screenHierarchyClassName
        return String(name.filter { ($0.isASCII && ($0.isLetter || $0.isNumber)) || $0 == "_" || $0 == "." })
    }

    /// A hierarchy level's name: the code identity, followed by the controller's kind when it
    /// is presented itself, such as `SaveCardView[bottom_sheet]`.
    var screenHierarchyLevelName: String {
        screenHierarchyComponent + screenKindMark
    }

    /// `[bottom_sheet]` for a controller presented as a sheet, `[modal]` for one presented
    /// another way, and empty for a controller that is not presented itself.
    private var screenKindMark: String {
        guard parent == nil, presentingViewController != nil else { return "" }
        if #available(iOS 15.0, *) {
            return sheetPresentationController == nil ? "[modal]" : "[bottom_sheet]"
        }
        switch modalPresentationStyle {
        case .pageSheet, .formSheet, .automatic: return "[bottom_sheet]"
        default: return "[modal]"
        }
    }

    private var screenHierarchyClassName: String {
        guard SwiftUIDetection.isFrameworkController(self) else { return String(screenClassName.prefix { $0 != "<" }) }
        return SwiftUIDetection.isHostingController(self) ? "UIHostingController" : screenType
    }

    func resolveNavigationTitle() -> String? {
        // Use the owning instance's config so navigation titles are gated by the
        // tenant whose VC this is.
        guard let config = UserpilotRuntime.shared.instanceResolver.resolveOwner(from: self)?.config,
              config.enableScreenTitleCapture
        else { return nil }
        return userpilotScreenTitle
    }

    var displayName: String {
        ScreenNameResolver.displayName(self)
    }

    func getViewControllerName() -> String? {
        ScreenNameResolver.getViewControllerName(self)
    }

    var screenClassName: String {
        String(describing: type(of: self))
    }

    var screenType: String {
        if self is UINavigationController { return "UINavigationController" }
        if self is UITabBarController { return "UITabBarController" }
        if self is UISplitViewController { return "UISplitViewController" }
        if self is UIPageViewController { return "UIPageViewController" }
        if String(describing: type(of: self)).contains("UIHostingController") {
            return "UIHostingController"
        }
        return "UIViewController"
    }

    var isRootViewController: Bool {
        if view.window?.rootViewController === self { return true }
        if let nav = navigationController, nav.viewControllers.first === self { return true }
        if parent == nil && presentingViewController == nil { return true }
        return false
    }

    func uiKitScreenNameResolver() -> String {
        resolvedScreenNameForCapture()
    }
}
