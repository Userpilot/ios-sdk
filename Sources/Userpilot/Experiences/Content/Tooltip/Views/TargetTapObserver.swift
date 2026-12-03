//
//  TargetTapObserver.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Sees a tap in the host app's window without taking part in its gestures. Main-thread only.
//

import UIKit.UIGestureRecognizerSubclass

/// Reports a single-finger tap in the window it is added to, at the tap's start in window coordinates.
///
/// It never begins, never delays or cancels touches, and can neither prevent nor be prevented, so the
/// app's own controls and recognizers handle the touch exactly as they would without it.
internal final class TargetTapObserver: UIGestureRecognizer {

    private enum Constants {
        /// Movement beyond this makes the touch a drag, not a tap.
        static let tapSlop: CGFloat = 10
    }

    private let onTap: (CGPoint) -> Void
    private var start: CGPoint?

    /// - Parameter onTap: runs as the touch ends, before the app's controls act on it: a control that
    ///   navigates can close the tooltip, which would drop the step's completion.
    init(onTap: @escaping (CGPoint) -> Void) {
        self.onTap = onTap
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard start == nil, touches.count == 1, let touch = touches.first else {
            state = .failed
            return
        }
        start = touch.location(in: nil)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if !isTap(touches) { state = .failed }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        let tapStart = isTap(touches) ? start : nil
        state = .failed
        if let tapStart { onTap(tapStart) }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        state = .failed
    }

    override func reset() {
        super.reset()
        start = nil
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    private func isTap(_ touches: Set<UITouch>) -> Bool {
        guard let start, let point = touches.first?.location(in: nil) else { return false }
        return hypot(point.x - start.x, point.y - start.y) <= Constants.tapSlop
    }
}
