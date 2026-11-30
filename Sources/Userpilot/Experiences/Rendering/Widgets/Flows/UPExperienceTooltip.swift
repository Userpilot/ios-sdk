//
//  UPExperienceTooltip.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import SwiftUI

/// The tooltip card. Only the body scrolls; the close and progress stay pinned when placement caps its height.
internal struct UPExperienceTooltip: View {
    struct Page: Hashable {
        let id: Int
        let index: Int
    }

    @SwiftUI.Environment(\.experienceStyle) private var style
    let content: TooltipContent
    let width: CGFloat
    let page: Page
    let showsClose: Bool
    let closeColor: UIColor?
    let progress: FlowStepsProgress?
    let measuring: Bool
    let scrolls: Bool
    let action: (ButtonAction?) -> Void
    let close: () -> Void

    private var hasFooter: Bool { progress != nil && (style.dots || style.counter) }

    private var footerHeight: CGFloat {
        style.counter ? Constants.Theme.tooltipStepsCounterHeight : Constants.Theme.tooltipStepsDotsHeight
    }

    var body: some View {
        viewport
            .padding(.horizontal, Constants.Theme.tooltipContentInset)
            .padding(.top, showsClose
                ? Constants.Theme.tooltipCloseButtonContentTop : Constants.Theme.tooltipContentInset)
            .padding(.bottom, Constants.Theme.tooltipContentInset
                + (hasFooter ? footerHeight + Constants.Theme.tooltipActionSpacing : 0))
            .overlay(closeRow, alignment: .top)
            .overlay(progressView, alignment: hasFooter ? .bottom : .top)
    }

    /// A SwiftUI scroll view accepts any proposed height. During the host's synchronous fitting pass only,
    /// the non-scrolling body supplies its ideal height. The scroll view keeps its identity across remeasurement.
    private var viewport: some View {
        ZStack {
            if measuring {
                sections.hidden().accessibility(hidden: true)
            } else {
                Color.clear
            }
        }
        .overlay(visibleBody, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibility(sortPriority: 2)
    }

    @ViewBuilder private var visibleBody: some View {
        if scrolls {
            ScrollView(.vertical) { sections }.id(page)
        } else if !measuring {
            sections
        }
    }

    @ViewBuilder private var closeRow: some View {
        if showsClose {
            UPExperienceClose(
                color: closeColor,
                glyphSize: Constants.Theme.tooltipCloseButtonSize - 2 * Constants.Theme.tooltipCloseButtonGlyphInset,
                trailingPadding: Constants.Theme.tooltipCloseButtonInset, action: close
            )
            .frame(height: Constants.Theme.tooltipCloseButtonSize)
            .padding(.top, Constants.Theme.tooltipCloseButtonInset)
            .accessibility(sortPriority: 1)
        }
    }

    @ViewBuilder private var progressView: some View {
        if let progress {
            if hasFooter {
                UPExperienceProgress(count: progress.stepsCount, current: progress.index,
                                     minimumDotsHeight: Constants.Theme.tooltipStepsDotsHeight)
                    .frame(height: footerHeight)
                    .padding(.horizontal, Constants.Theme.tooltipContentInset)
                    .padding(.bottom, Constants.Theme.tooltipContentInset)
            } else {
                UPExperienceProgress(count: progress.stepsCount, current: progress.index)
                    .frame(height: UPExperienceLayout.progressBarHeight)
            }
        }
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title = content.title {
                textRow(title, isFirst: true)
            }
            if !content.body.isEmpty {
                VStack(spacing: UPExperienceLayout.tooltipParagraphSpacing) {
                    ForEach(content.body.indices, id: \.self) { index in
                        textRow(content.body[index], isFirst: content.title == nil)
                    }
                }
                .padding(.top, content.title == nil ? 0 : UPExperienceLayout.tooltipSectionSpacing)
            }
            if let button = content.button {
                UPExperienceButton(
                    title: button.buttonLabel, fontSize: button.buttonFontSize, bold: button.isButtonBold,
                    italic: button.isButtonItalic, textAlignment: button.buttonTextAlignment,
                    alignment: button.buttonFrameAlignment
                ) {
                    action(content.buttonAction)
                }
                .frame(width: rowWidth(isFirst: content.title == nil && content.body.isEmpty))
                .padding(.top, content.title != nil || !content.body.isEmpty ? Constants.Theme.tooltipActionSpacing : 0)
            }
        }
        .frame(width: width, alignment: .leading)
    }

    private func textRow(_ line: Line, isFirst: Bool) -> some View {
        let textWidth = rowWidth(isFirst: isFirst)
        return UPExperienceRichText(line: line, width: textWidth)
            .frame(width: textWidth)
    }

    private func rowWidth(isFirst: Bool) -> CGFloat {
        max(1, width - (isFirst && showsClose ? Constants.Theme.tooltipCloseButtonClearance : 0))
    }
}
