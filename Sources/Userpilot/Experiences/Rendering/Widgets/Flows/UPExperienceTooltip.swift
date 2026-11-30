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

    var body: some View {
        viewport
            .padding(.horizontal, TooltipStyle.contentInset)
            .padding(.top, showsClose
                ? UPExperienceLayout.closeTopPadding + UPExperienceLayout.touchTargetSize : TooltipStyle.contentInset)
            .padding(.bottom, TooltipStyle.contentInset
                + (hasFooter ? TooltipStyle.stepsProgressHeight + UPExperienceLayout.tooltipSectionSpacing : 0))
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
            UPExperienceClose(color: closeColor, action: close)
                .frame(height: UPExperienceLayout.touchTargetSize)
                .padding(.horizontal, TooltipStyle.contentInset)
                .padding(.top, UPExperienceLayout.closeTopPadding)
                .accessibility(sortPriority: 1)
        }
    }

    @ViewBuilder private var progressView: some View {
        if let progress {
            if hasFooter {
                UPExperienceProgress(count: progress.stepsCount, current: progress.index)
                    .frame(height: TooltipStyle.stepsProgressHeight)
                    .padding(.horizontal, TooltipStyle.contentInset)
                    .padding(.bottom, TooltipStyle.contentInset)
            } else {
                UPExperienceProgress(count: progress.stepsCount, current: progress.index)
                    .frame(height: UPExperienceLayout.progressBarHeight)
            }
        }
    }

    private var sections: some View {
        VStack(spacing: UPExperienceLayout.tooltipSectionSpacing) {
            if let title = content.title {
                UPExperienceRichText(line: title, width: width)
            }
            if !content.body.isEmpty {
                VStack(spacing: UPExperienceLayout.tooltipParagraphSpacing) {
                    ForEach(content.body.indices, id: \.self) { index in
                        UPExperienceRichText(line: content.body[index], width: width)
                    }
                }
            }
            if let button = content.button {
                UPExperienceButton(
                    title: button.buttonLabel, fontSize: button.buttonFontSize, bold: button.isButtonBold,
                    italic: button.isButtonItalic, textAlignment: button.buttonTextAlignment,
                    alignment: button.buttonFrameAlignment
                ) {
                    action(content.buttonAction)
                }
            }
        }
        .frame(width: width)
    }
}
