//
//  DebuggerOverlayView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 13/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Full-screen passthrough overlay: dim + sheet + FAB as siblings so the FAB never jumps.
//

import SwiftUI

/// Full-screen passthrough overlay: dim + sheet + FAB as siblings so the FAB never jumps.
///
/// The panel and the floating pill are SwiftUI drawings in hosting controllers; their parent controller adopts
/// them as children. This view owns their frames, the fades, the pill's drag and docking, and hit testing.
internal final class DebuggerOverlayView: UIView {

    // MARK: Nested Types

    private enum Constants {
        static let dim = UIColor(red: 0, green: 0, blue: 0, alpha: 0x99 / 255)
        static let panelMargin: CGFloat = 12
        static let panelHeightFraction: CGFloat = 0.92
    }

    /// The panel fade and the pill's docking slide.
    static let fadeDuration: TimeInterval = 0.2

    // MARK: Properties

    var onExitRequested: (() -> Void)?

    /// What the panel shows; it follows the store only while the panel is open.
    let panelModel: DebuggerPanelModel
    private(set) lazy var panelHost = UIHostingController(rootView: DebuggerPanel(
        model: panelModel,
        onClose: { [weak self] in self?.hidePanel(animated: true) }
    ))
    private(set) lazy var pillHost = UIHostingController(rootView: UPFloatingPill(
        glyph: .debugger,
        primaryLabel: DebuggerStrings.fabAccessibility,
        primaryHint: nil,
        closeLabel: DebuggerStrings.exitAccessibility,
        onPrimary: { [weak self] in self?.onFabTapped() },
        onClose: { [weak self] in self?.onFabExitRequested() }
    ))
    /// `false` once the window host releases the debugger, so a retained pill no longer reaches this overlay.
    private(set) var isPillAttached = true

    var panelView: UIView { panelHost.view }
    var pillView: UIView { pillHost.view }

    private let dimView = UIView()
    private var expanded = false
    private var fabOrigin: CGPoint?
    private var dockedRight = true
    private var lastSize: CGSize = .zero

    // MARK: Initialization

    init(
        frame: CGRect,
        eventStore: DebugEventStoring,
        configFactory: DebugConfigSnapshotMaking,
        userFactory: DebugUserSnapshotMaking
    ) {
        self.panelModel = DebuggerPanelModel(
            eventStore: eventStore,
            configFactory: configFactory,
            userFactory: userFactory
        )
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = true

        dimView.backgroundColor = Constants.dim
        dimView.alpha = 0
        dimView.isUserInteractionEnabled = false
        dimView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(dimTapped)))

        panelHost.prepareAsSDKChild()
        pillHost.prepareAsSDKChild()
        panelView.alpha = 0
        panelView.isUserInteractionEnabled = false
        // On the pill rather than on either control, so a drag cancels either control's tap.
        pillView.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(pillDragged(_:))))

        addSubview(dimView)
        addSubview(panelView)
        addSubview(pillView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Panel

    func showPanel(animated: Bool) {
        expanded = true
        dimView.isUserInteractionEnabled = true
        panelView.isUserInteractionEnabled = true
        panelModel.onShown()
        let apply = {
            self.dimView.alpha = 1
            self.panelView.alpha = 1
        }
        setPanelAlpha(animated: animated, apply: apply)
    }

    func hidePanel(animated: Bool) {
        expanded = false
        panelModel.onHidden()
        let apply = {
            self.dimView.alpha = 0
            self.panelView.alpha = 0
        }
        // Interaction follows current state; no old fade completion can disable a reopened panel.
        dimView.isUserInteractionEnabled = false
        panelView.isUserInteractionEnabled = false
        setPanelAlpha(animated: animated, apply: apply)
    }

    /// Closes the panel and cuts the pill and exit callbacks, for when the window host releases the debugger.
    func detach() {
        hidePanel(animated: false)
        isPillAttached = false
        onExitRequested = nil
    }

    private func setPanelAlpha(animated: Bool, apply: @escaping () -> Void) {
        if animated {
            UIView.animate(
                withDuration: Self.fadeDuration,
                delay: 0,
                options: [.beginFromCurrentState, .allowUserInteraction],
                animations: apply
            )
        } else {
            dimView.layer.removeAllAnimations()
            panelView.layer.removeAllAnimations()
            pillView.layer.removeAllAnimations()
            apply()
        }
    }

    // MARK: Pill

    func onFabExitRequested() {
        guard isPillAttached else { return }
        onExitRequested?()
    }

    func onFabTapped() {
        guard isPillAttached else { return }
        if expanded {
            hidePanel(animated: true)
        } else {
            showPanel(animated: true)
        }
    }

    func onFabDragged(deltaX: CGFloat, deltaY: CGFloat) {
        guard var origin = fabOrigin else { return }
        origin.x += deltaX
        origin.y += deltaY
        fabOrigin = origin
        pillView.frame.origin = origin
    }

    func onFabDragEnded() {
        let snapped = DebuggerFabDocking.snappedOrigin(
            current: fabOrigin ?? pillView.frame.origin,
            bounds: bounds,
            safeArea: safeAreaInsets
        )
        fabOrigin = snapped
        dockedRight = snapped.x + DebuggerFabDocking.size.width / 2 >= bounds.midX
        UIView.animate(withDuration: Self.fadeDuration) {
            self.pillView.frame.origin = snapped
        }
    }

    @objc private func pillDragged(_ gesture: UIPanGestureRecognizer) {
        guard isPillAttached else { return }
        switch gesture.state {
        case .began, .changed:
            let delta = gesture.translation(in: self)
            gesture.setTranslation(.zero, in: self)
            onFabDragged(deltaX: delta.x, deltaY: delta.y)
        case .ended, .cancelled:
            onFabDragEnded()
        default:
            break
        }
    }

    // MARK: Layout and Hit Testing

    override func layoutSubviews() {
        super.layoutSubviews()
        dimView.frame = bounds
        layoutPanel()
        layoutFab()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        if pillView.frame.contains(point) {
            // The whole pill frame takes the touch, so the drag starts anywhere on it.
            return pillView.hitTest(convert(point, to: pillView), with: event) ?? pillView
        }
        guard expanded else { return nil }
        let hit = super.hitTest(point, with: event)
        if hit === self { return nil }
        return hit
    }

    @objc private func dimTapped() {
        hidePanel(animated: true)
    }

    private func layoutPanel() {
        let inset = safeAreaInsets
        let left = Constants.panelMargin + inset.left
        let right = Constants.panelMargin + inset.right
        let bottom = Constants.panelMargin + inset.bottom
        let height = max((bounds.height - bottom) * Constants.panelHeightFraction, 0)
        panelView.frame = CGRect(
            x: left,
            y: bounds.height - bottom - height,
            width: max(bounds.width - left - right, 0),
            height: height
        )
    }

    private func layoutFab() {
        if fabOrigin == nil {
            fabOrigin = DebuggerFabDocking.initialOrigin(bounds: bounds, safeArea: safeAreaInsets)
            dockedRight = true
        } else if lastSize != .zero && lastSize != bounds.size {
            let currentY = fabOrigin?.y ?? 0
            fabOrigin = DebuggerFabDocking.dockedOrigin(
                dockedRight: dockedRight,
                originY: currentY * (bounds.height / max(lastSize.height, 1)),
                bounds: bounds,
                safeArea: safeAreaInsets
            )
        }
        lastSize = bounds.size
        if let origin = fabOrigin {
            pillView.frame = CGRect(origin: origin, size: DebuggerFabDocking.size)
        }
    }
}
