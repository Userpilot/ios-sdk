//
//  UPExperienceTooltipWrapper.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Hosts a tooltip: the keyhole backdrop, and the card positioned against its
//  target. Owns everything visual that is not the card's own content — the
//  rounded clip, the border, the shadow, and the glide between placements.
//
//  Placement maths live in `TooltipLayoutEngine` so they can be reasoned about
//  on their own.
//
//  The motion here is the part most likely to be "simplified" by mistake, so it
//  is worth stating plainly:
//
//  * **One glide.** After the first placement, the card's frame, its shadow
//    path and the cutout move together, linearly over 300 ms, each from what is
//    on screen (`CALayer+TooltipGlide`). A change during a glide continues it
//    from where it is. Reduce Motion moves them at once.
//  * **The outline is the card's own rounded bounds.** The clip and the border
//    follow the gliding bounds by themselves, so a card changing size keeps its
//    rounded corners; only the shadow path glides explicitly.
//  * **The first placement is instant.** The card is laid out before any target
//    rect exists, at a bottom-anchored fallback position, so animating the first
//    real placement would make every tooltip visibly fly up from the bottom of
//    the screen.
//

import UIKit

// MARK: - UPExperienceTooltipWrapper

/// Root view of a tooltip presentation.
internal final class UPExperienceTooltipWrapper: UIView {

    // MARK: Nested Types

    private enum LayoutValues {
        /// Corner radius of the card. Follows the precedent set by the existing
        /// containers, which hardcode their radius rather than theming it.
        static let cornerRadius = UPExperienceLayout.tooltipCardRadius
    }

    // MARK: Subviews

    /// Dim plus keyhole. Sits behind everything.
    let backdropView = UPExperienceTooltipBackdrop()

    /// Carries the drop shadow. Separate from `contentWrapperView` because a
    /// shadow needs an unclipped layer while the card itself must clip to its
    /// tooltip shape — one view cannot do both.
    ///
    /// Passthrough, and that is not optional: it wraps the clipped card, so if it
    /// claimed hits itself, every tap the card's outline correctly rejected — a
    /// rounded corner — would die here instead of reaching the backdrop. The
    /// outline would produce dead zones rather than passthrough.
    let shadowWrappingView = UPExperienceTooltipPassthroughView()

    /// Clipped to the tooltip outline. Holds the card.
    let contentWrapperView = UPExperienceTooltipMaskedView()

    /// The card's content.
    let cardView = UPExperienceTooltipCard()

    // MARK: Placement Inputs

    /// Target rect in this view's space. `nil` until the selector resolves.
    var targetRect: CGRect? {
        didSet {
            guard targetRect != oldValue else { return }
            positionContent(animated: hasPositionedOnce)
        }
    }

    /// Author's preferred side.
    var preferredPlacement: TooltipPlacement?

    /// Gap between target and card.
    var distanceFromTarget: CGFloat = 0

    /// Length an enabled pointer keeps in the layout. No pointer is drawn.
    var pointerLength: CGFloat = 0

    /// Size the card's content asked for.
    private var preferredContentSize: CGSize?

    // MARK: Placement Results

    /// The side actually chosen. `nil` before the first real placement.
    private(set) var resolvedPlacement: TooltipPlacement?

    /// Whether a real target has been placed yet. Gates the first-placement
    /// instant rule. Cleared by a parked Flow overlay, which returns in place.
    var hasPositionedOnce = false

    /// Reduce Motion, read by every glide and appearance; replaceable in tests.
    var isReduceMotionEnabled: () -> Bool = { UIAccessibility.isReduceMotionEnabled }

    // MARK: Initialization

    init() {
        super.init(frame: .zero)
        backgroundColor = .clear
        buildHierarchy()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func buildHierarchy() {
        addSubview(backdropView)
        addSubview(shadowWrappingView)
        shadowWrappingView.addSubview(contentWrapperView)
        contentWrapperView.addSubview(cardView)

        // Belt and braces for the hotspot. Laying the card out against the
        // spread keyhole normally keeps them apart, but the layout engine's
        // shrink-to-fit branch pins an oversized card to the safe edge and *can*
        // still cover the target. Without this, a tooltip whose only exit is the
        // target tap would be inescapable.
        contentWrapperView.hotspotRectProvider = { [weak self] in
            guard let self, self.backdropView.onTargetTapped != nil,
                  let hotspot = self.backdropView.hotspotRect else { return nil }
            return self.backdropView.convert(hotspot, to: self.contentWrapperView)
        }

        // No border, so no border insets: UIKit's default 8 pt margins would reach the layout engine as a border
        // and make every card 16 pt wider and taller than its content. Android's card adds nothing either.
        contentWrapperView.layoutMargins = .zero
        contentWrapperView.insetsLayoutMarginsFromSafeArea = false

        // Clipped to its own rounded bounds, so the outline follows every glide.
        contentWrapperView.clipsToBounds = true
        contentWrapperView.layer.cornerCurve = .continuous

        cardView.onPreferredContentSizeChanged = { [weak self] size in
            self?.updatePreferredContentSize(size)
        }

        // Content first, the target hotspot second. The backdrop is `subviews[0]`,
        // so by default VoiceOver would announce the hotspot *before* reading
        // the tooltip's own title and body.
        accessibilityElements = [shadowWrappingView, backdropView]
    }

    // MARK: Styling

    /// Applies the merged theme's card styling.
    func applyStyle(theme: ExperienceTheme) {
        // The clip follows the on-screen card during a glide. Its content already has the destination size.
        contentWrapperView.backgroundColor = theme.backgroundColor

        // Cleared rather than hidden. A hidden view is skipped by hit testing,
        // which would silently kill the target hotspot — for a step with no close
        // button and no action button, its only exit.
        backdropView.backgroundColor = theme.backdropEnabled
            ? theme.backdropColor.withAlphaComponent(theme.backdropOpacity)
            : .clear

        shadowWrappingView.layer.shadowColor = UIColor.black.cgColor
        shadowWrappingView.layer.shadowOpacity = 0.15
        shadowWrappingView.layer.shadowRadius = 12
        shadowWrappingView.layer.shadowOffset = CGSize(width: 0, height: 4)
    }

    /// Applies a border inside the card's rounded outline, so it follows the
    /// card through every glide.
    func applyBorder(color: UIColor?, width: CGFloat?) {
        guard let color, let width, width > 0 else {
            contentWrapperView.layer.borderWidth = 0
            contentWrapperView.layoutMargins = .zero
            return
        }

        contentWrapperView.layer.borderColor = color.cgColor
        contentWrapperView.layer.borderWidth = width
        contentWrapperView.layoutMargins = UIEdgeInsets(
            top: width, left: width, bottom: width, right: width)
    }

    // MARK: Layout

    override func layoutSubviews() {
        super.layoutSubviews()

        backdropView.frame = bounds
        // The widest the layout engine lets the card be; the card measures its content against it.
        cardView.maximumWidth = max(0, bounds.width - layoutMargins.left - layoutMargins.right)
        positionContent(animated: false)
    }

    /// Rounds the card for its frame and shapes the shadow to match: a plain
    /// rounded rect, since tooltips draw no pointer.
    ///
    /// Set with actions disabled, so neither value picks up an implicit
    /// animation; the shadow path glides explicitly, with the frame.
    private func updateOutline() {
        let bounds = shadowWrappingView.bounds
        guard bounds.width > 0, bounds.height > 0 else { return }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        // Never let the corner radius exceed half of either dimension, or the
        // corner arcs overlap and the outline folds in on itself.
        let radius = max(min(LayoutValues.cornerRadius, bounds.height / 2, bounds.width / 2), 0)
        contentWrapperView.layer.cornerRadius = radius
        shadowWrappingView.layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: radius).cgPath
    }

    // MARK: Positioning

    /// Places the card against its target, or at the fallback position when
    /// there is no target yet.
    ///
    /// **Every placement must also resize the card and reshape its outline.**
    /// The frame assigned here is `shadowWrappingView`'s; `contentWrapperView`,
    /// `cardView`, the corner radius and the shadow path all derive from it,
    /// and none of them is constraint-driven. Setting a subview's frame dirties
    /// only that subview, so `layoutSubviews` is *not* re-entered and would never
    /// catch up — the card would keep the size and outline of whatever placement
    /// came before, most visibly the bottom fallback it starts at. The same
    /// sync happens inside `positionContentView`.
    func positionContent(animated: Bool) {
        guard bounds != .zero else { return }
        let glides = shouldGlide(animated)

        guard let targetRect else {
            resolvedPlacement = nil
            applyFrame(
                TooltipLayoutEngine.fallbackFrame(
                    containerBounds: bounds,
                    safeAreaInsets: safeAreaInsets,
                    layoutMargins: layoutMargins,
                    preferredContentSize: preferredContentSize,
                    borderInsets: contentWrapperView.layoutMargins
                ),
                glides: glides
            )
            // Close the keyhole too, or a target that goes away leaves a hole cut
            // where it used to be.
            backdropView.setKeyhole(nil, animated: glides)
            return
        }

        // Laid out against the **spread** keyhole, not the bare target rect. The
        // keyhole is what the user sees as "the target", and whenever its spread
        // exceeds the gap a card placed against the bare rect is drawn *over*
        // the lit hole. That is visibly wrong on its own, and it also kills the target hotspot: the
        // card is a later sibling than the backdrop, so it wins the hit test and
        // the backdrop's recogniser never runs.
        let output = TooltipLayoutEngine.layout(
            TooltipLayoutInput(
                containerBounds: bounds,
                layoutMargins: layoutMargins,
                targetRect: spreadTargetRect(targetRect),
                preferredContentSize: preferredContentSize,
                borderInsets: contentWrapperView.layoutMargins,
                pointerLength: pointerLength,
                distanceFromTarget: distanceFromTarget,
                preferredPlacement: preferredPlacement
            )
        )

        resolvedPlacement = output.placement

        applyFrame(output.frame, glides: glides)
        backdropView.setKeyhole(targetRect, animated: glides)

        // Latched only once a placement has actually happened, so a target rect
        // assigned before the view has bounds cannot consume the single instant
        // placement and leave the first *visible* one animating up from the
        // fallback position.
        hasPositionedOnce = true
    }

    /// The target rect grown by the keyhole's spread — the lit area the card
    /// must stay clear of.
    private func spreadTargetRect(_ rect: CGRect) -> CGRect {
        let spread = backdropView.keyholeSpread
        return rect.insetBy(dx: -spread, dy: -spread)
    }

    /// Whether a move glides: after the first placement, or while a glide is
    /// still running, so a change during it continues from where it is. Never
    /// under Reduce Motion, where the card and cutout still land in the right
    /// place, just without the travel.
    private func shouldGlide(_ animated: Bool) -> Bool {
        (animated || shadowWrappingView.layer.userpilotIsGliding("position")) && !isReduceMotionEnabled()
    }

    /// Assigns the card frame and everything derived from it, then glides them
    /// there from what is on screen, or stops a running glide so they land at
    /// once. An unchanged frame leaves a running glide alone.
    ///
    /// The card's content is laid out for the new frame at once; only its
    /// clip, shadow and position travel.
    private func applyFrame(_ frame: CGRect, glides: Bool) {
        guard frame != shadowWrappingView.frame else { return }
        let glided = glidedValues
        let onScreen = glided.map { $0.layer.userpilotOnScreenValue(forKeyPath: $0.keyPath) }

        // Plain assignments: inside a rotation's animation the card moves with it, as the rounded clip does. A
        // glide added below replaces that motion.
        shadowWrappingView.frame = frame
        contentWrapperView.frame = shadowWrappingView.bounds
        cardView.frame = contentWrapperView.bounds
        updateOutline()

        for (value, from) in zip(glided, onScreen) {
            if glides {
                value.layer.userpilotGlide(value.keyPath, from: from)
            } else {
                value.layer.userpilotStopGlide(value.keyPath)
            }
        }
    }

    /// Every layer value a glide moves: the card's frame, its rounded clip and
    /// its shadow path.
    private var glidedValues: [(layer: CALayer, keyPath: String)] {
        [
            (shadowWrappingView.layer, "position"), (shadowWrappingView.layer, "bounds"),
            (shadowWrappingView.layer, "shadowPath"),
            (contentWrapperView.layer, "position"), (contentWrapperView.layer, "bounds")
        ]
    }

    /// Re-runs placement when the content's measured size changes.
    private func updatePreferredContentSize(_ size: CGSize) {
        guard size != preferredContentSize else { return }
        preferredContentSize = size
        // A content size change is not a reposition, so it starts no glide: an
        // image finishing loading must not slide the card. One already running
        // carries on to the new frame.
        positionContent(animated: false)
    }
}
