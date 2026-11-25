//
//  DebuggerFabDocking.swift
//  Userpilot SDK
//
//  Created by Userpilot on 13/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Pure FAB placement: trailing + halfway down initially, snap to nearer edge, clamp to safe area.
//

import UIKit

/// Pure FAB placement: trailing + halfway down initially, snap to nearer edge, clamp to safe area.
internal enum DebuggerFabDocking {
    /// The shared floating pill's size.
    static let size = UPFloatingPill.size
    static let margin: CGFloat = 16
    // Keep the debugger clear of the capture pill's lower default position.
    static let initialYFraction: CGFloat = 0.5

    static func initialOrigin(bounds: CGRect, safeArea: UIEdgeInsets) -> CGPoint {
        let box = clampBox(bounds: bounds, safeArea: safeArea)
        let originY = (bounds.height * initialYFraction) - size.height
        return CGPoint(x: box.maxX, y: min(max(originY, box.minY), box.maxY))
    }

    static func snappedOrigin(current: CGPoint, bounds: CGRect, safeArea: UIEdgeInsets) -> CGPoint {
        let box = clampBox(bounds: bounds, safeArea: safeArea)
        let centerX = current.x + (size.width / 2)
        let originX = centerX < bounds.midX ? box.minX : box.maxX
        let originY = min(max(current.y, box.minY), box.maxY)
        return CGPoint(x: originX, y: originY)
    }

    static func dockedOrigin(
        dockedRight: Bool,
        originY: CGFloat,
        bounds: CGRect,
        safeArea: UIEdgeInsets
    ) -> CGPoint {
        let box = clampBox(bounds: bounds, safeArea: safeArea)
        return CGPoint(
            x: dockedRight ? box.maxX : box.minX,
            y: min(max(originY, box.minY), box.maxY)
        )
    }

    private static func clampBox(bounds: CGRect, safeArea: UIEdgeInsets) -> CGRect {
        let minX = bounds.minX + safeArea.left + margin
        let minY = bounds.minY + safeArea.top + margin
        let maxX = bounds.maxX - safeArea.right - size.width - margin
        let maxY = bounds.maxY - safeArea.bottom - size.height - margin
        return CGRect(
            x: minX,
            y: minY,
            width: max(maxX - minX, 0),
            height: max(maxY - minY, 0)
        )
    }
}
