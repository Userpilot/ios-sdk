//
//  ScreenNameResolver.swift
//  Userpilot SDK
//
//  Created by Userpilot on 08/04/2026.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  Unified screen name resolution for both SwiftUI and UIKit. Single priority order
//  and one entry point (ScreenNameResolver.resolvedName(for:)).
//

import UIKit

// MARK: - ScreenNameResolver (unified resolution)

/// Unified screen name resolution for SwiftUI and UIKit.
/// Single priority order and one entry point (ScreenNameResolver.resolvedName(for:)).
internal final class ScreenNameResolver {

    /// Single entry point: resolved screen name for the given view controller.
    /// Respects Config (`enableScreenTitleCapture`) for navigation/title fallbacks.
    /**
     developerScreenName(viewController): userpilotSwiftUIScreenName, userpilotScreenName,
       then a view's userpilotScreenNameTag (each if non-empty)
     hostedViewTypeName(for: viewController) — a SwiftUI-owned host's app view type
     tabBarControllerPreferredTitle(viewController) — when embedded in a tab bar, the tab bar
       controller’s title / navigation title (e.g. “Tabs Test”) before the selected tab’s label
     viewController.navigationItem.title (if non-empty, and enableScreenTitleCapture == true)
     extractTabBarTitle(viewController) (tab item title, e.g. “Home”)
     viewController.title (if non-empty, and enableScreenTitleCapture == true)
     navigationStackTitlesString(viewController) (if non-empty)
     Fallback: displayName(viewController)
     */
    static func resolvedName(for viewController: UIViewController) -> String {
        // Resolve via the OWNING Userpilot instance so e.g. an embedded SDK that
        // disabled `enableScreenTitleCapture` is honoured for its own VCs even when
        // the host app's instance has it enabled.
        let config = UserpilotRuntime.shared.instanceResolver.resolveOwner(from: viewController)?.config
        let titleCaptureEnabled = config?.enableScreenTitleCapture ?? true

        if let name = developerScreenName(viewController) { return name }
        if let name = hostedViewTypeName(for: viewController) { return name }

        if let containerTitle = tabBarControllerPreferredTitle(
            viewController, titleCaptureEnabled: titleCaptureEnabled
        ) {
            return containerTitle
        }

        if titleCaptureEnabled, let title = viewController.navigationItem.title, !title.isEmpty {
            return title
        }
        if let tabBarTitle = extractTabBarTitle(viewController) { return tabBarTitle }
        if titleCaptureEnabled, let title = viewController.title, !title.isEmpty { return title }
        if let stackTitles = navigationStackTitlesString(viewController), !stackTitles.isEmpty {
            return stackTitles
        }

        return displayName(viewController)
    }

    /// The name a SwiftUI-owned hosting controller carries on every screen field: a developer
    /// name, else its app view type. Nil for UIKit controllers and app-defined hosting
    /// subclasses, which keep their class identity, and for hosts whose view has no app type.
    static func hostedScreenName(for viewController: UIViewController) -> String? {
        guard SwiftUIDetection.isFrameworkHostingController(viewController) else { return nil }
        return developerScreenName(viewController) ?? SwiftUIReflection.hostedScreenViewName(of: viewController)
    }

    /// The app view type a SwiftUI-owned hosting controller displays; nil for other controllers.
    static func hostedViewTypeName(for viewController: UIViewController) -> String? {
        guard SwiftUIDetection.isFrameworkHostingController(viewController) else { return nil }
        return SwiftUIReflection.hostedScreenViewName(of: viewController)
    }

    /// Bounds the hierarchy walk; real windows show far fewer controllers.
    private static let maxScreenHierarchyControllers = 64

    /// Root-down hierarchy of the controllers visible in the window, one level per `/`, such
    /// as `UITabBarController/UINavigationController/CartView`. A level showing several
    /// controllers lists them sorted and joined by `|`. A presented controller starts a level
    /// below its presenter's visible content. Nil when `viewController` is not visible in the
    /// hierarchy or the window shows more controllers than the walk allows.
    static func buildScreenHierarchy(for viewController: UIViewController) -> String? {
        guard let root = viewController.viewIfLoaded?.window?.rootViewController else { return nil }
        var levels: [String] = []
        var visited = Set<ObjectIdentifier>()
        var level = [root]
        var presented: [UIViewController] = []
        while !level.isEmpty || !presented.isEmpty {
            if level.isEmpty { (level, presented) = (presented, []) }
            var nextLevel: [UIViewController] = []
            for controller in level {
                guard visited.insert(ObjectIdentifier(controller)).inserted else { continue }
                guard visited.count <= maxScreenHierarchyControllers else { return nil }
                nextLevel += controller.visibleScreenHierarchyChildren
                if let modal = controller.presentedScreenHierarchyController { presented.append(modal) }
            }
            levels.append(Set(level.map(\.screenHierarchyComponent)).sorted().joined(separator: "|"))
            level = nextLevel
        }
        return visited.contains(ObjectIdentifier(viewController)) ? levels.joined(separator: "/") : nil
    }

    /// Bounds the back stack; a deeper stack is omitted rather than cut.
    private static let maxScreenStackControllers = 64

    /// Bottom-up stack of the navigation controller showing `viewController`, one entry per
    /// `/`, such as `HomeViewController/DetailViewController`. Entries use the hierarchy's code
    /// names. Nil outside a navigation controller, when `viewController` is not in its top item,
    /// when the stack is deeper than the bound, or when an entry has no usable name.
    static func buildScreenStack(for viewController: UIViewController) -> String? {
        guard let navigation = viewController.navigationController else { return nil }
        var item = viewController
        while let parent = item.parent, parent !== navigation { item = parent }
        let stack = navigation.viewControllers
        guard item === stack.last, stack.count <= maxScreenStackControllers else { return nil }
        let entries = stack.map(\.screenHierarchyComponent)
        return entries.contains(where: \.isEmpty) ? nil : entries.joined(separator: "/")
    }

    // MARK: Private helpers

    private static func developerScreenName(_ viewController: UIViewController) -> String? {
        if let name = viewController.userpilotSwiftUIScreenName, !name.isEmpty { return name }
        if let name = viewController.userpilotScreenName, !name.isEmpty { return name }
        if let name = findScreenName(in: viewController.view), !name.isEmpty { return name }
        return nil
    }

    /// When `viewController` is inside a `UITabBarController` (but is not the tab bar itself),
    /// prefer the tab bar controller’s explicit titles so screen name and navigation title reflect
    /// the container (e.g. “Tabs Test”) rather than the selected tab’s item title (e.g. “Home”).
    /// Shared by `resolvedName(for:)` and `UIViewController.userpilotScreenTitle`.
    static func tabBarControllerPreferredTitle(
        _ viewController: UIViewController,
        titleCaptureEnabled: Bool
    ) -> String? {
        guard let tab = viewController.tabBarController, tab !== viewController else { return nil }
        if let name = tab.userpilotSwiftUIScreenName, !name.isEmpty { return name }
        if let name = tab.userpilotScreenName, !name.isEmpty { return name }
        guard titleCaptureEnabled else { return nil }
        if let title = tab.navigationItem.title, !title.isEmpty { return title }
        if let title = tab.title, !title.isEmpty { return title }
        return nil
    }

    private static func extractTabBarTitle(_ viewController: UIViewController) -> String? {
        if let item = viewController.tabBarItem, let title = item.title, !title.isEmpty { return title }
        guard let tabBar = viewController.tabBarController else { return nil }
        if let selected = tabBar.selectedViewController,
            isViewController(viewController, containedIn: selected),
            let title = selected.tabBarItem?.title, !title.isEmpty {
            return title
        }
        guard let viewControllers = tabBar.viewControllers else { return nil }
        for (index, tabVC) in viewControllers.enumerated()
        where isViewController(viewController, containedIn: tabVC) {
            if let title = tabVC.tabBarItem?.title, !title.isEmpty { return title }
            return "Tab \(index + 1)"
        }
        return nil
    }

    private static func isViewController(
        _ viewController: UIViewController, containedIn container: UIViewController
    ) -> Bool {
        if viewController === container { return true }
        if let nav = container as? UINavigationController {
            return nav.viewControllers.contains { $0 === viewController }
        }
        if container.children.contains(where: { $0 === viewController }) { return true }
        return container.children.contains { isViewController(viewController, containedIn: $0) }
    }

    private static func findScreenName(in view: UIView) -> String? {
        if let name = view.userpilotScreenNameTag, !name.isEmpty { return name }
        for subview in view.subviews {
            if let name = subview.userpilotScreenNameTag, !name.isEmpty { return name }
        }
        for subview in view.subviews { if let name = findScreenName(in: subview) { return name } }
        return nil
    }

    private static func navigationStackTitlesString(_ viewController: UIViewController) -> String? {
        guard let nav = viewController.navigationController else { return nil }
        let titles = nav.viewControllers.compactMap { $0.navigationItem.title }.filter {
            !$0.isEmpty
        }
        return titles.isEmpty ? nil : titles.joined(separator: " > ")
    }

    static func displayName(_ viewController: UIViewController) -> String {
        var name = getViewControllerName(viewController) ?? String(describing: viewController.classForCoder)
        if name.starts(with: "UIHostingController<") { name = "UIHostingController" }
        return name
    }

    static func getViewControllerName(_ viewController: UIViewController) -> String? {
        var title = String(describing: viewController.classForCoder)
        if title.isEmpty { title = viewController.title ?? "" }
        return title.isEmpty ? nil : title
    }
}
