//
//  UIWindow+ModalPresentation.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Limits an element tree to what the user can reach while an alert or sheet is open. Main-thread only.
//

import UIKit

internal extension UIWindow {

    /// `tree` without the elements an open alert, action sheet or sheet keeps from the user.
    ///
    /// They stay drawn in the screenshot, dimmed, but cannot be targeted. The root keeps the
    /// window's frame, without a selector, like an Android Activity under an open dialog.
    func userpilotReachableTree(_ tree: ElementNode) -> ElementNode {
        guard let reachableRoots = userpilotModalReachableRoots else { return tree }
        return tree.keepingOnly { view in reachableRoots.contains { view.isDescendant(of: $0) } }
    }

    /// The views the user can reach while an alert or sheet is open, or nil when none is open.
    var userpilotModalReachableRoots: [UIView]? {
        guard let container = userpilotModalContainer else { return nil }
        // Anything presented later sits above the container, in a window subview of its own.
        guard let index = subviews.firstIndex(where: { $0 === container }) else { return [container] }
        return Array(subviews[index...])
    }

    /// The container of the top-most presentation that takes every touch outside it.
    private var userpilotModalContainer: UIView? {
        var chain: [UIViewController] = []
        var next = rootViewController?.presentedViewController
        while let presented = next, !presented.isBeingDismissed {
            chain.append(presented)
            next = presented.presentedViewController
        }
        guard let modal = chain.last(where: \.userpilotBlocksPresenter),
              let container = modal.presentationController?.containerView,
              container.window === self else { return nil }
        return container
    }
}

private extension UIViewController {

    /// A sheet resting at a detent it does not dim leaves the screen under it usable; any other
    /// presentation, including a popover, blocks it.
    var userpilotBlocksPresenter: Bool {
        guard #available(iOS 15.0, *),
              let sheet = presentationController as? UISheetPresentationController,
              let undimmed = sheet.largestUndimmedDetentIdentifier else { return true }
        guard #available(iOS 16.0, *) else {
            // iOS 15 sheets have only the medium and large detents; nil selects the smallest.
            return undimmed == .medium && sheet.selectedDetentIdentifier == .large
        }
        let detents = sheet.detents.map(\.identifier)
        guard let undimmedIndex = detents.firstIndex(of: undimmed) else { return true }
        let selectedIndex = sheet.selectedDetentIdentifier.flatMap(detents.firstIndex(of:)) ?? 0
        return selectedIndex > undimmedIndex
    }
}

private extension ElementNode {

    /// The root with only the nodes whose views pass `isReachable`, lifted out of the ones that do not.
    func keepingOnly(_ isReachable: (UIView) -> Bool) -> ElementNode {
        let root = ElementNode(
            nodeID: nodeID, nativeType: nativeType, displayName: displayName, bounds: bounds,
            visibleBounds: visibleBounds, selector: nil,
            children: Self.reachable(children, isReachable), view: view, ownershipView: ownershipView
        )
        root.isTransparent = isTransparent
        return root
    }

    static func reachable(_ nodes: [ElementNode], _ isReachable: (UIView) -> Bool) -> [ElementNode] {
        nodes.flatMap { node -> [ElementNode] in
            guard let source = node.ownershipView else { return [] }
            return isReachable(source) ? [node] : reachable(node.children, isReachable)
        }
    }
}
