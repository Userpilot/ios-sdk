//
//  UPFloatingPillDocking.swift
//  Userpilot SDK
//
//  Created by Userpilot on 26/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Where a floating pill rests after a drag, shared by the Builder capture pill and the debugger pill.
//

import UIKit

// MARK: - UPFloatingPillDocking

/// Where a floating pill (`UPFloatingPill`) rests after a drag; the Builder capture pill and the debugger pill share
/// it, as on Android. Positions are the pill's centre in its container's points, velocities points per second.
///
/// The pill rests inside the resting rectangle: the container less the safe area, less half the pill and
/// `edgeMargin`. A release is projected along its velocity the way a scroll view decelerates. A short projection, a
/// slow release, docks to the nearer side at the same height; a longer one, a throw, travels to where its line meets
/// the rectangle. The pill always rests on the left or right edge: a throw that meets the top or bottom slides to the
/// nearer side. Hosts keep the rest as a `fraction(point:rect:)` of the rectangle, so rotation and resizing keep its
/// place, and move the pill there with `settle(_:from:to:velocity:)`.
internal enum UPFloatingPillDocking {

    // MARK: Constants

    /// Space between the pill and the edge of the safe area.
    static let edgeMargin: CGFloat = 16

    /// UIScrollView's normal deceleration rate, per millisecond.
    static let decelerationRate: CGFloat = 0.998

    /// A projection shorter than this, in points, is a slow release.
    static let flickThreshold: CGFloat = 500

    static let springDamping: CGFloat = 0.75
    static let springDuration: TimeInterval = 0.45

    private static let millisecondsPerSecond: CGFloat = 1_000

    // MARK: Geometry

    /// The rectangle the pill's centre rests in. An axis with no room for the pill collapses to the middle of the
    /// safe area on that axis, so the pill centres there.
    static func restingRect(container: CGSize, insets: UIEdgeInsets, pill: CGSize) -> CGRect {
        let horizontal = axis(
            start: insets.left + pill.width / 2 + edgeMargin,
            end: container.width - insets.right - pill.width / 2 - edgeMargin
        )
        let vertical = axis(
            start: insets.top + pill.height / 2 + edgeMargin,
            end: container.height - insets.bottom - pill.height / 2 - edgeMargin
        )
        return CGRect(
            x: horizontal.start,
            y: vertical.start,
            width: horizontal.end - horizontal.start,
            height: vertical.end - vertical.start
        )
    }

    /// Where a pill released at `release` with `velocity` rests in `rect`: always on its left or right edge.
    static func restingPoint(release: CGPoint, velocity: CGPoint, rect: CGRect) -> CGPoint {
        let projected = CGPoint(x: release.x + project(velocity.x), y: release.y + project(velocity.y))
        let point: CGPoint
        if !isInside(release, rect) {
            // Dragged outside, under a bar for example: the nearest point inside.
            point = CGPoint(x: clamp(release.x, rect.minX, rect.maxX), y: clamp(release.y, rect.minY, rect.maxY))
        } else if hypot(projected.x - release.x, projected.y - release.y) < flickThreshold {
            point = CGPoint(x: nearerSide(release.x, rect), y: release.y)
        } else {
            point = edgeIntersection(from: release, to: projected, rect: rect)
        }
        // Never rest on the top or bottom edge: slide to the nearer side. Both edges were set exactly above.
        guard point.y == rect.minY || point.y == rect.maxY else { return point }
        return CGPoint(x: nearerSide(point.x, rect), y: point.y)
    }

    /// How far a release at `velocity` travels while decelerating at a scroll view's normal rate.
    static func project(_ velocity: CGFloat) -> CGFloat {
        velocity / millisecondsPerSecond * decelerationRate / (1 - decelerationRate)
    }

    /// `point` as a fraction of `rect`; nil when `rect` has no room on an axis, so the host keeps its fraction.
    static func fraction(point: CGPoint, rect: CGRect) -> CGPoint? {
        guard rect.width > 0, rect.height > 0 else { return nil }
        return CGPoint(x: (point.x - rect.minX) / rect.width, y: (point.y - rect.minY) / rect.height)
    }

    /// The centre `fraction` places in `rect`.
    static func position(fraction: CGPoint, rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + fraction.x * rect.width, y: rect.minY + fraction.y * rect.height)
    }

    /// The release `velocity`'s part along the path from `from` to `to`, so the spring keeps the pill on that path.
    static func springVelocity(from start: CGPoint, to rest: CGPoint, velocity: CGPoint) -> CGPoint {
        let path = CGPoint(x: rest.x - start.x, y: rest.y - start.y)
        let length = hypot(path.x, path.y)
        guard length > 0 else { return .zero }
        let along = (velocity.x * path.x + velocity.y * path.y) / length
        return CGPoint(x: path.x / length * along, y: path.y / length * along)
    }

    /// `springVelocity(from:to:velocity:)` as UIKit's spring takes it: in path lengths per second, negative when the
    /// release moves away from the rest.
    static func initialSpringVelocity(from start: CGPoint, to rest: CGPoint, velocity: CGPoint) -> CGFloat {
        let path = CGPoint(x: rest.x - start.x, y: rest.y - start.y)
        let lengthSquared = path.x * path.x + path.y * path.y
        guard lengthSquared > 0 else { return 0 }
        let along = springVelocity(from: start, to: rest, velocity: velocity)
        return (along.x * path.x + along.y * path.y) / lengthSquared
    }

    // MARK: Animation

    /// Springs `view`'s centre from `from` to `to`, starting at the release `velocity` along that path.
    /// With Reduce Motion on, the pill moves straight to its rest, as Android does with animations off.
    static func settle(
        _ view: UIView,
        from start: CGPoint,
        to rest: CGPoint,
        velocity: CGPoint,
        reduceMotion: Bool = UIAccessibility.isReduceMotionEnabled
    ) {
        guard !reduceMotion else {
            view.center = rest
            return
        }
        view.center = start
        UIView.animate(
            withDuration: springDuration,
            delay: 0,
            usingSpringWithDamping: springDamping,
            initialSpringVelocity: initialSpringVelocity(from: start, to: rest, velocity: velocity),
            options: [.beginFromCurrentState, .allowUserInteraction],
            animations: { [weak view] in view?.center = rest },
            completion: nil
        )
    }

    /// Stops a settling spring and leaves `view` where it is on screen, so a new drag catches it there.
    static func catchSettling(_ view: UIView) {
        guard let presented = view.layer.presentation()?.position else { return }
        view.layer.removeAllAnimations()
        view.center = presented
    }

    // MARK: Helpers

    private static func axis(start: CGFloat, end: CGFloat) -> (start: CGFloat, end: CGFloat) {
        guard start > end else { return (start, end) }
        let middle = (start + end) / 2
        return (middle, middle)
    }

    /// Inside or on the edge, right and bottom included (`CGRect.contains` excludes them and every collapsed rect).
    private static func isInside(_ point: CGPoint, _ rect: CGRect) -> Bool {
        (rect.minX...rect.maxX).contains(point.x) && (rect.minY...rect.maxY).contains(point.y)
    }

    private static func clamp(_ value: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        min(max(value, lower), upper)
    }

    private static func nearerSide(_ centreX: CGFloat, _ rect: CGRect) -> CGFloat {
        centreX < rect.midX ? rect.minX : rect.maxX
    }

    /// Where the line from `from` (inside `rect`) through `to` first meets `rect`'s edge. The edge it meets is set
    /// exactly, so a top or bottom hit is recognised without comparing computed coordinates.
    private static func edgeIntersection(from: CGPoint, to projected: CGPoint, rect: CGRect) -> CGPoint {
        let deltaX = projected.x - from.x
        let deltaY = projected.y - from.y
        // How far along the throw, in throw lengths, the side and the top or bottom it heads for are.
        let toSide = deltaX > 0 ? (rect.maxX - from.x) / deltaX
            : deltaX < 0 ? (rect.minX - from.x) / deltaX : .infinity
        let toEnd = deltaY > 0 ? (rect.maxY - from.y) / deltaY
            : deltaY < 0 ? (rect.minY - from.y) / deltaY : .infinity
        if toSide <= toEnd {
            return CGPoint(
                x: deltaX > 0 ? rect.maxX : rect.minX,
                y: clamp(from.y + deltaY * toSide, rect.minY, rect.maxY)
            )
        }
        return CGPoint(
            x: clamp(from.x + deltaX * toEnd, rect.minX, rect.maxX),
            y: deltaY > 0 ? rect.maxY : rect.minY
        )
    }
}
