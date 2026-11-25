//
//  UPExperienceTooltipCard.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import SwiftUI
import UIKit

/// The tooltip card's UIKit shell. It scrolls the SwiftUI body (`UPExperienceTooltip`), pins the close row above it
/// and the dots or counter below it, lays the bar over the top edge, and reports the size the content wants. The
/// tooltip wrapper draws the outline, background and shadow and positions the card.
///
/// Frame-based like the wrapper: the layout engine sets the card's size, so nothing here is constraint-driven.
internal final class UPExperienceTooltipCard: UIView {

    /// The step's button, with whatever action the payload carried — including `nil`.
    var onAction: ((ButtonAction?) -> Void)?
    var onClose: (() -> Void)?
    /// Called whenever the content's measured size changes, so the card's frame can follow it.
    var onPreferredContentSizeChanged: ((CGSize) -> Void)?

    /// Last size reported, so an unchanged re-measure does not re-enter layout.
    private(set) var reportedContentSize: CGSize?

    /// Space reserved for a pointer on the edge facing the target, kept out of the content.
    var pointerInset: UIEdgeInsets = .zero {
        didSet {
            guard pointerInset != oldValue else { return }
            measured = nil
            setNeedsLayout()
        }
    }

    private let scrollView = UIScrollView()
    private let bodyController = UIHostingController(rootView: AnyView(EmptyView()))
    private let closeController = UIHostingController(rootView: AnyView(EmptyView()))
    private let progressController = UIHostingController(rootView: AnyView(EmptyView()))
    private let barController = UIHostingController(rootView: AnyView(EmptyView()))

    private var content: TooltipContent?
    private var style = UPExperienceStyle()
    private var closeColor: UIColor?
    private var showsClose = false
    /// Set only while progress shows: enabled by the theme and more than one step in the Flow.
    private var progress: FlowStepsProgress?
    private var isRTL = false
    private var textScaling = false
    /// The width the body was last built for; a new width re-wraps its text.
    private var bodyWidth: CGFloat = 0
    /// The last measurement, valid until the step or the card width changes.
    private var measured: (width: CGFloat, size: CGSize)?

    init() {
        super.init(frame: .zero)
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceVertical = false
        // Embedded in a card, not pinned to a safe area.
        scrollView.contentInsetAdjustmentBehavior = .never
        addSubview(scrollView)
        for controller in [bodyController, closeController, progressController, barController] {
            controller.view.backgroundColor = .clear
            // SDK content is never an app screen.
            objc_setAssociatedObject(controller, &ScreenNameTracker.untrackedScreenKey, true, .OBJC_ASSOCIATION_RETAIN)
            if #available(iOS 16.4, *) { controller.safeAreaRegions = [] }
        }
        scrollView.addSubview(bodyController.view)
        addSubview(closeController.view)
        addSubview(progressController.view)
        addSubview(barController.view)
        // VoiceOver reads the heading and body first, then the close and the progress.
        accessibilityElements = [scrollView, closeController.view, progressController.view].compactMap { $0 }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Adds the SwiftUI controllers to the presenting controller, so they get its trait and appearance updates, and
    /// applies the app's `enableTextScaling` choice.
    func attach(to parent: UIViewController, textScaling: Bool) {
        self.textScaling = textScaling
        for controller in [bodyController, closeController, progressController, barController]
        where controller.parent == nil {
            parent.addChild(controller)
            controller.didMove(toParent: parent)
        }
    }

    // MARK: Binding

    /// Renders the step with its resolved theme and the step's place in the whole Flow.
    func setupView(step: Step, style tooltipStyle: TooltipStyle, isRTL: Bool, stepIndex: Int, stepCount: Int) {
        let theme = tooltipStyle.theme
        content = TooltipContent(step: step)
        style = theme.flowStepExperienceStyle
        closeColor = theme.closeColor
        showsClose = theme.isDismissButtonEnabled
        let steps = FlowStepsProgress(stepsCount: stepCount, stepIndex: stepIndex)
        // A one-step Flow has no sequence to show, even when the theme enables progress.
        progress = theme.isStepsProgressEnabled && steps.isShown ? steps : nil
        self.isRTL = isRTL
        semanticContentAttribute = isRTL ? .forceRightToLeft : .forceLeftToRight
        backgroundColor = theme.backgroundColor

        bodyWidth = 0
        measured = nil
        updateRows()
        setNeedsLayout()
    }

    // MARK: Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutContent()
        reportPreferredContentSizeIfNeeded()
    }

    /// The size this content wants, given at most `width`: its natural width capped at the layout engine's maximum,
    /// then the height at that width. `ceil`'d so the last line is never a sub-pixel short.
    func measuredContentSize(fittingWidth width: CGFloat) -> CGSize {
        if let measured, abs(measured.width - width) < 0.5 { return measured.size }
        let available = min(width, TooltipLayoutEngine.defaultMaxWidth)
        let horizontal = TooltipStyle.contentInset * 2 + pointerInset.left + pointerInset.right
        let resolved = min(ceil(naturalContentWidth()) + horizontal, available)
        let size = CGSize(width: resolved, height: ceil(contentHeight(forWidth: resolved)))
        measured = (width, size)
        return size
    }

    private func reportPreferredContentSizeIfNeeded() {
        guard bounds.width > 0 else { return }
        let size = measuredContentSize(fittingWidth: bounds.width)
        guard size != reportedContentSize else { return }
        reportedContentSize = size
        onPreferredContentSizeChanged?(size)
    }

    private func layoutContent() {
        guard bounds.width > 0 else { return }
        let width = bodyContentWidth(forCardWidth: bounds.width)
        if abs(width - bodyWidth) > 0.5 {
            bodyWidth = width
            bodyController.rootView = bodyView(width: width)
        }
        let leading = TooltipStyle.contentInset + leadingPointerInset
        let top = bodyTop()
        let bottom = bodyBottomSpace()
        let bodyHeight = bodyController.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height

        closeController.view.isHidden = !showsClose
        closeController.view.frame = CGRect(
            x: leading, y: pointerInset.top + UPExperienceLayout.closeTopPadding,
            width: width, height: UPExperienceLayout.touchTargetSize)

        let showsRow = progress != nil && !style.isBarProgress
        progressController.view.isHidden = !showsRow
        let rowHeight = TooltipStyle.stepsProgressHeight
        progressController.view.frame = CGRect(
            x: leading, y: bounds.height - pointerInset.bottom - TooltipStyle.contentInset - rowHeight,
            width: width, height: rowHeight)

        barController.view.isHidden = !(progress != nil && style.isBarProgress)
        barController.view.frame = CGRect(
            x: leadingPointerInset, y: pointerInset.top,
            width: max(0, bounds.width - pointerInset.left - pointerInset.right),
            height: UPExperienceLayout.progressBarHeight)

        // The body takes what is left and scrolls when the engine gives the card less than it asked for.
        scrollView.frame = CGRect(x: leading, y: top, width: width, height: max(0, bounds.height - top - bottom))
        bodyController.view.frame = CGRect(x: 0, y: 0, width: width, height: ceil(bodyHeight))
        scrollView.contentSize = bodyController.view.frame.size
    }

    // MARK: Geometry

    private func bodyContentWidth(forCardWidth width: CGFloat) -> CGFloat {
        max(1, width - TooltipStyle.contentInset * 2 - pointerInset.left - pointerInset.right)
    }

    /// The close has its own row above the body, like the modal and slideout.
    private func bodyTop() -> CGFloat {
        guard showsClose else { return pointerInset.top + TooltipStyle.contentInset }
        return pointerInset.top + UPExperienceLayout.closeTopPadding + UPExperienceLayout.touchTargetSize
    }

    /// The dots or counter sit under the body; the bar lies over the top edge and takes no row.
    private func bodyBottomSpace() -> CGFloat {
        let base = pointerInset.bottom + TooltipStyle.contentInset
        guard progress != nil, !style.isBarProgress else { return base }
        return base + TooltipStyle.stepsProgressHeight + TooltipStyle.sectionSpacing
    }

    private func contentHeight(forWidth cardWidth: CGFloat) -> CGFloat {
        let width = bodyContentWidth(forCardWidth: cardWidth)
        let measuring = UIHostingController(rootView: bodyView(width: width))
        let body = measuring.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude)).height
        return bodyTop() + ceil(body) + bodyBottomSpace()
    }

    /// The widest single line the content would draw, so short content hugs and long content wraps at the cap.
    private func naturalContentWidth() -> CGFloat {
        guard let content else { return 0 }
        let category = ExperienceFonts.textSize(systemSizeCategory, scalingEnabled: textScaling)
        let unbounded = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        var widths = ([content.title].compactMap { $0 } + content.body).map { line -> CGFloat in
            line.textRuns(style: style)
                .attributedString(family: style.fontName, category: category, alignment: line.runAlignment)
                .boundingRect(with: unbounded, options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                .width
        }
        if let button = content.button {
            let font = ExperienceFonts.font(
                family: style.fontName, size: button.buttonFontSize, bold: button.isButtonBold,
                italic: button.isButtonItalic, category: category)
            let label = (button.buttonLabel as NSString).size(withAttributes: [.font: font]).width
            widths.append(label + UPExperienceLayout.buttonPadding * 2)
        }
        if showsClose { widths.append(UPExperienceLayout.touchTargetSize) }
        if let progress, style.dots {
            let count = CGFloat(progress.stepsCount)
            widths.append(count * UPExperienceLayout.dotSize + max(0, count - 1) * UPExperienceLayout.dotSpacing)
        }
        return widths.max() ?? 0
    }

    private var systemSizeCategory: ContentSizeCategory {
        ContentSizeCategory.allCases.first {
            $0.uiContentSizeCategory == traitCollection.preferredContentSizeCategory
        } ?? .large
    }

    private var leadingPointerInset: CGFloat { isRTL ? pointerInset.right : pointerInset.left }

    // MARK: SwiftUI content

    private func updateRows() {
        closeController.rootView = environment(UPExperienceClose(color: closeColor) { [weak self] in self?.onClose?() })
        if let progress {
            let view = UPExperienceProgress(count: progress.stepsCount, current: progress.index)
            progressController.rootView = environment(view)
            barController.rootView = environment(view)
        } else {
            progressController.rootView = AnyView(EmptyView())
            barController.rootView = AnyView(EmptyView())
        }
    }

    private func bodyView(width: CGFloat) -> AnyView {
        guard let content else { return AnyView(EmptyView()) }
        return environment(UPExperienceTooltip(content: content, width: width) { [weak self] action in
            self?.onAction?(action)
        })
    }

    /// The same environment the experience root gives every widget.
    private func environment<Content: View>(_ view: Content) -> AnyView {
        AnyView(view
            .environment(\.experienceStyle, style)
            .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
            .experienceTextSize(scalingEnabled: textScaling))
    }
}

private extension UPExperienceStyle {
    /// Neither dots nor the counter: the bar over the card's top edge.
    var isBarProgress: Bool { !dots && !counter }
}
