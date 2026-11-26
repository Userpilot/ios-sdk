//
//  CaptureFloatingButtonViewController.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Positions capture controls while passing unrelated touches to the host.
//

import SwiftUI

// MARK: - CaptureFloatingButtonViewController

/// Hosts the floating capture pill and the capture message, both SwiftUI drawings in hosting controllers sized to
/// their content. This controller owns their positions, the drag, the throw to an edge and the long press.
internal final class CaptureFloatingButtonViewController: UIViewController {

    // MARK: Nested Types

    private enum Constants {
        /// Where the pill starts in its resting rectangle: right, three-quarters down, below the debugger pill's
        /// halfway start so the two never start on top of each other.
        static let initialDockFraction = CGPoint(x: 1, y: 0.75)
        static let messageInset: CGFloat = 24
        static let messageBottomInset: CGFloat = 16
        static let messageVisibleDuration: TimeInterval = 2.5
        static let messageFadeDuration: TimeInterval = 0.25
    }

    // MARK: Properties

    /// Called when the operator taps the button.
    private let onCapture: () -> Void

    /// Called when the operator long-presses to leave capture mode.
    private let onExit: () -> Void

    /// Where the button was when the current drag began, in view coordinates.
    private var dragOrigin: CGPoint = .zero

    /// Where the pill rests, as a fraction of its resting rectangle (`UPFloatingPillDocking`).
    private var dockFraction = Constants.initialDockFraction

    /// The resting rectangle the dock fraction was last applied to, so layout only
    /// repositions when the geometry actually changed.
    private var appliedResting: CGRect?

    /// The widget. It owns its own appearance; this controller owns its position.
    private lazy var pillHost = UIHostingController(rootView: UPFloatingPill(
        glyph: .capture,
        primaryLabel: BuilderCaptureStrings.captureButtonAccessibilityLabel,
        primaryHint: BuilderCaptureStrings.captureButtonAccessibilityHint,
        closeLabel: BuilderCaptureStrings.exitAccessibilityLabel,
        onPrimary: { [weak self] in self?.onCapture() },
        onClose: { [weak self] in self?.onExit() }
    ))

    /// Reads a message to VoiceOver; replaceable in tests.
    var announce: (String) -> Void = { UIAccessibility.post(notification: .announcement, argument: $0) }

    /// Transient capture status shown to the operator; it never takes a touch.
    private lazy var messageHost = UIHostingController(rootView: CaptureToast(text: ""))

    /// The pill's view, which this controller positions; visible to tests.
    var pillView: UIView { pillHost.view }

    // MARK: Initialization

    /// Capture and exit callbacks run on main; exit is available through close or long press.
    init(onCapture: @escaping () -> Void, onExit: @escaping () -> Void) {
        self.onCapture = onCapture
        self.onExit = onExit
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: Lifecycle

    override func loadView() {
        // Flagged so the SDK's own screen tracking ignores this controller —
        // capture mode must not emit a screen event or overwrite the tracked
        // screen, which is the very value the capture is about to record.
        objc_setAssociatedObject(
            self,
            &ScreenNameTracker.untrackedScreenKey,
            true,
            .OBJC_ASSOCIATION_RETAIN
        )

        let root = CapturePassthroughView()
        root.backgroundColor = .clear
        self.view = root
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        for host in [pillHost, messageHost] as [UIViewController] {
            addChild(host)
            view.addSubview(host.view)
            host.didMove(toParent: self)
        }
        pillHost.prepareAsSDKChild()
        messageHost.prepareAsSDKChild()
        pillView.bounds.size = pillHost.sizeThatFits(in: UPFloatingPill.size)
        messageHost.view.alpha = 0
        messageHost.view.isUserInteractionEnabled = false

        // On the pill rather than on either control, so the whole widget drags as
        // one piece no matter which part of it the finger lands on.
        pillView.addGestureRecognizer(
            UIPanGestureRecognizer(target: self, action: #selector(buttonDragged))
        )
        pillView.addGestureRecognizer(
            UILongPressGestureRecognizer(target: self, action: #selector(buttonLongPressed))
        )
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutMessage()

        // Re-apply the *fractional* dock position whenever the resting rect
        // changes shape (rotation, split-view resize, safe-area change), and only
        // then. Repositioning on every pass would yank the button back after the
        // operator moved it; never repositioning would strand it off-screen after
        // a rotation, with no way to reach it.
        let resting = restingRect
        guard resting != appliedResting else { return }

        appliedResting = resting
        pillView.center = UPFloatingPillDocking.position(fraction: dockFraction, rect: resting)
    }

    // MARK: Visibility

    /// Hides the widget during confirmation to keep it from intercepting sheet touches.
    func setButtonHidden(_ hidden: Bool) {
        pillView.isHidden = hidden
    }

    /// Briefly shows `text` to the operator, then fades it out. VoiceOver reads it, as the toast never takes focus.
    func showMessage(_ text: String) {
        announce(text)
        messageHost.rootView = CaptureToast(text: text)
        layoutMessage()
        messageHost.view.layer.removeAllAnimations()

        UIView.animate(withDuration: Constants.messageFadeDuration) { [weak self] in
            self?.messageHost.view.alpha = 1
        } completion: { _ in
            UIView.animate(
                withDuration: Constants.messageFadeDuration,
                delay: Constants.messageVisibleDuration,
                animations: { [weak self] in self?.messageHost.view.alpha = 0 }
            )
        }
    }

    /// Centres the message above the bottom safe area, sized to its text within the side insets.
    private func layoutMessage() {
        let maxWidth = max(0, view.bounds.width - Constants.messageInset * 2)
        let size = messageHost.sizeThatFits(in: CGSize(width: maxWidth, height: view.bounds.height))
        let width = min(size.width, maxWidth)
        messageHost.view.frame = CGRect(
            x: view.bounds.midX - width / 2,
            y: view.bounds.maxY - view.safeAreaInsets.bottom - Constants.messageBottomInset - size.height,
            width: width,
            height: size.height
        )
    }

    // MARK: Actions

    /// Long press exits on began, alongside the visible close control.
    @objc private func buttonLongPressed(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        onExit()
    }

    /// Drags the widget, and on release throws it to a screen edge.
    @objc private func buttonDragged(_ recognizer: UIPanGestureRecognizer) {
        switch recognizer.state {
        case .began:
            UPFloatingPillDocking.catchSettling(pillView)
            dragOrigin = pillView.center

        case .changed:
            let translation = recognizer.translation(in: view)
            pillView.center = CGPoint(
                x: dragOrigin.x + translation.x,
                y: dragOrigin.y + translation.y
            )

        case .ended, .cancelled:
            let velocity = recognizer.velocity(in: view)
            snapToEdge(from: pillView.center, velocity: velocity)

        default:
            break
        }
    }

    // MARK: Edge Snapping

    /// Where the pill's centre may rest: the view less its safe area, half the pill and the margin.
    private var restingRect: CGRect {
        UPFloatingPillDocking.restingRect(
            container: view.bounds.size,
            insets: view.safeAreaInsets,
            pill: pillView.bounds.size
        )
    }

    /// Springs the widget to its resting edge and records the dock fraction.
    private func snapToEdge(from point: CGPoint, velocity: CGPoint) {
        let resting = restingRect
        let destination = UPFloatingPillDocking.restingPoint(release: point, velocity: velocity, rect: resting)

        // Recorded as a fraction so the position survives a rotation; a rect with
        // no room keeps the previous fraction. See `dockFraction`.
        if let fraction = UPFloatingPillDocking.fraction(point: destination, rect: resting) {
            dockFraction = fraction
        }
        appliedResting = resting
        UPFloatingPillDocking.settle(pillView, from: point, to: destination, velocity: velocity)
    }
}

// MARK: - Passthrough Root View

/// Root view whose own area never claims touches; only its subviews can.
private final class CapturePassthroughView: UIView {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let result = super.hitTest(point, with: event)
        return result === self ? nil : result
    }
}
