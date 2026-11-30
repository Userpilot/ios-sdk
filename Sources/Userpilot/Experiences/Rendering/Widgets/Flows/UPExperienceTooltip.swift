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
        VStack(spacing: 0) {
            if showsClose {
                UPExperienceClose(color: closeColor, isTooltip: true, action: close)
                    .accessibility(sortPriority: 1)
            }
            viewport
                .padding(.horizontal, Constants.Theme.tooltipContentInset)
                .padding(.top, showsClose ? 0 : Constants.Theme.tooltipContentInset)
            if hasFooter, let progress {
                UPExperienceProgress(count: progress.stepsCount, current: progress.index, isTooltip: true)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Constants.Theme.tooltipContentInset)
                    .padding(.top, Constants.Theme.tooltipActionSpacing)
            }
        }
        .padding(.bottom, Constants.Theme.tooltipContentInset)
        .overlay(progressBar, alignment: .top)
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

    @ViewBuilder private var progressBar: some View {
        if let progress, !hasFooter {
            UPExperienceProgress(count: progress.stepsCount, current: progress.index, isTooltip: true)
                .frame(height: Constants.Theme.tooltipProgressBarHeight)
        }
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title = content.title {
                textRow(title)
            }
            if !content.body.isEmpty {
                VStack(spacing: 0) {
                    ForEach(content.body.indices, id: \.self) { index in
                        textRow(content.body[index])
                    }
                }
                .padding(.top, content.title == nil ? 0 : UPExperienceLayout.tooltipSectionSpacing)
            }
            if let button = content.button {
                UPExperienceButton(
                    title: button.buttonLabel, fontSize: button.buttonFontSize, bold: button.isButtonBold,
                    italic: button.isButtonItalic, textAlignment: button.buttonTextAlignment,
                    alignment: button.buttonFrameAlignment,
                    verticalPadding: Constants.Theme.tooltipButtonVerticalPadding
                ) {
                    action(content.buttonAction)
                }
                .padding(.top, content.title != nil || !content.body.isEmpty ? Constants.Theme.tooltipActionSpacing : 0)
            }
        }
        .frame(width: width, alignment: .leading)
    }

    private func textRow(_ line: Line) -> some View {
        UPExperienceRichText(line: line, width: width)
            .frame(width: width)
    }
}
