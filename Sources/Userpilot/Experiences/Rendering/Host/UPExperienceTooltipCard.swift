//
//  UPExperienceTooltipCard.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import SwiftUI
import UIKit

/// Bridges the position chosen by the tooltip layout engine to one hosted SwiftUI card.
internal final class UPExperienceTooltipCard: UIView {

    var onAction: ((ButtonAction?) -> Void)?
    var onClose: (() -> Void)?
    var onPreferredContentSizeChanged: ((CGSize) -> Void)?
    private(set) var reportedContentSize: CGSize?

    /// Measure against the whole overlay so a wide step can grow after a narrow one.
    var maximumWidth: CGFloat = 0 {
        didSet {
            if abs(maximumWidth - oldValue) > 0.5 { setNeedsLayout() }
        }
    }

    private let controller = UIHostingController(rootView: AnyView(EmptyView()))
    private var content: TooltipContent?
    private var page = UPExperienceTooltip.Page(id: 0, index: 0)
    private var style = UPExperienceStyle()
    private var closeColor: UIColor?
    private var showsClose = false
    private var progress: FlowStepsProgress?
    private var isRTL = false
    private var textScaling = false
    private var renderedWidth: CGFloat?
    private var scrollsBody = false
    private var measured: (width: CGFloat, size: CGSize)?

    var hasControls: Bool { showsClose || content?.button != nil }

    init() {
        super.init(frame: .zero)
        controller.prepareAsSDKChild()
        addSubview(controller.view)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func attach(to parent: UIViewController, textScaling: Bool) {
        self.textScaling = textScaling
        invalidateContent()
        guard controller.parent == nil else { return }
        parent.addChild(controller)
        controller.didMove(toParent: parent)
    }

    func setupView(step: Step, theme: ExperienceTheme, isRTL: Bool, stepIndex: Int, stepCount: Int) {
        content = TooltipContent(step: step)
        page = UPExperienceTooltip.Page(id: step.id, index: stepIndex)
        style = theme.flowStepExperienceStyle
        closeColor = theme.closeColor
        showsClose = theme.isDismissButtonEnabled
        let steps = FlowStepsProgress(stepsCount: stepCount, stepIndex: stepIndex)
        progress = theme.isStepsProgressEnabled && steps.isShown ? steps : nil
        self.isRTL = isRTL
        semanticContentAttribute = isRTL ? .forceRightToLeft : .forceLeftToRight
        invalidateContent()
    }

    private func invalidateContent() {
        measured = nil
        renderedWidth = nil
        setNeedsLayout()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if textScaling,
           previousTraitCollection?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory {
            invalidateContent()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0 else { return }
        if maximumWidth > 0 {
            let size = measuredContentSize(fittingWidth: maximumWidth)
            if reportedContentSize != size {
                reportedContentSize = size
                onPreferredContentSizeChanged?(size)
            }
        }
        // Reporting the measurement can synchronously resize the card.
        controller.view.frame = bounds
        let needsScroll = reportedContentSize.map { bounds.height < $0.height || bounds.width < $0.width } ?? true
        if renderedWidth != bounds.width || scrollsBody != needsScroll {
            renderedWidth = bounds.width
            scrollsBody = needsScroll
            controller.rootView = card(width: bounds.width, measuring: false)
        }
    }

    /// Measures the same SwiftUI card used on screen, at the width its content wants within the overlay.
    func measuredContentSize(fittingWidth width: CGFloat) -> CGSize {
        if let measured, abs(measured.width - width) < 0.5 { return measured.size }
        let contentWidth = ceil(naturalContentWidth()) + Constants.Theme.tooltipContentInset * 2
        let closeWidth = showsClose ? Constants.Theme.tooltipCloseButtonSize : 0
        let resolved = min(max(contentWidth, closeWidth), width)
        let displayed = controller.rootView
        controller.rootView = card(width: resolved, measuring: true)
        let height = controller.sizeThatFits(in: CGSize(width: resolved, height: .greatestFiniteMagnitude)).height
        controller.rootView = displayed
        let size = CGSize(width: resolved, height: ceil(height))
        measured = (width, size)
        return size
    }

    private func card(width: CGFloat, measuring: Bool) -> AnyView {
        guard let content else { return AnyView(EmptyView()) }
        let card = UPExperienceTooltip(
            content: content, width: width, firstTextFont: firstTextFont, page: page,
            showsClose: showsClose, closeColor: closeColor, progress: progress,
            measuring: measuring, scrolls: scrollsBody,
            action: { [weak self] in self?.onAction?($0) }, close: { [weak self] in self?.onClose?() })
        return AnyView(card
            .environment(\.experienceStyle, style)
            .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
            .environment(\.sizeCategory, textSize)
            .ignoringHostSafeArea())
    }

    private var firstTextFont: UIFont? {
        (content?.title ?? content?.body.first)?.firstTextFont(style: style, category: textSize)
    }

    private var textSize: ContentSizeCategory {
        ExperienceFonts.textSize(systemSizeCategory, scalingEnabled: textScaling)
    }

    /// The widest single line the content would draw, so short content hugs and long content wraps at the cap.
    private func naturalContentWidth() -> CGFloat {
        guard let content else { return 0 }
        let category = textSize
        let unbounded = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        func textWidth(_ line: Line) -> CGFloat {
            line.textRuns(style: style)
                .attributedString(family: style.fontName, category: category, alignment: line.runAlignment)
                .boundingRect(with: unbounded, options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                .width
        }
        var widths = content.body.map(textWidth)
        if let title = content.title { widths.append(textWidth(title)) }
        if let button = content.button {
            let font = ExperienceFonts.font(
                family: style.fontName, size: button.buttonFontSize, bold: button.isButtonBold,
                italic: button.isButtonItalic, category: category)
            let label = (button.buttonLabel as NSString).size(withAttributes: [.font: font]).width
            widths.append(label + UPExperienceLayout.buttonPadding * 2)
        }
        // Every scrolling row stays outside the pinned hit target, including links and the CTA.
        // Progress occupies the full footer width below it.
        if showsClose, firstTextFont != nil {
            widths = widths.map { $0 + Constants.Theme.tooltipCloseButtonSize - Constants.Theme.tooltipContentInset }
        }
        if let progress, style.counter {
            let label = UPExperienceProgress.counterText(current: progress.index, count: progress.stepsCount)
            let font = ExperienceFonts.font(family: style.fontName, size: UPExperienceLayout.progressCounterSize,
                                            category: category)
            widths.append((label as NSString).size(withAttributes: [.font: font]).width)
        } else if let progress, style.dots {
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
}
