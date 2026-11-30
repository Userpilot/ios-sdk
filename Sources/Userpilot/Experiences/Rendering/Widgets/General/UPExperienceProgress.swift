//
//  UPExperienceProgress.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Step progress for carousels, step surveys and NPS, drawn as dots or as a bar.
//

import SwiftUI

/// Step progress for carousels, step surveys and NPS, drawn as dots or as a bar.
internal struct UPExperienceProgress: View {
    @SwiftUI.Environment(\.experienceStyle) private var style
    let count: Int
    let current: Int
    var isTooltip = false

    static func counterText(current: Int, count: Int) -> String {
        "\(min(current + 1, count)) of \(count)"
    }

    var body: some View {
        Group {
            if style.counter {
                Text(verbatim: Self.counterText(current: current, count: count))
                    .lineLimit(isTooltip ? 1 : nil)
                    .experienceFont(style.fontName, size: UPExperienceLayout.progressCounterSize, bold: false)
                    .foregroundColor(Color(style.progressColor))
                    .frame(maxWidth: .infinity, minHeight: Constants.Theme.tooltipStepsCounterHeight)
            } else if style.dots {
                // Dots fill up to and including the current step; the rest fade to 20%.
                HStack(spacing: UPExperienceLayout.dotSpacing) {
                    ForEach(0..<max(0, count), id: \.self) { index in
                        Circle()
                            .fill(Color(index <= current ? style.progressColor : style.inactiveProgressColor
                                .withAlphaComponent(UPExperienceLayout.progressInactiveOpacity)))
                            .frame(width: UPExperienceLayout.dotSize, height: UPExperienceLayout.dotSize)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: isTooltip ? Constants.Theme.tooltipStepsDotsHeight : 20)
            } else {
                // The bar's filled share is the steps reached so far.
                GeometryReader { geometry in
                    Group {
                        if isTooltip {
                            Color(style.progressColor)
                        } else {
                            Capsule().fill(Color(style.progressColor))
                        }
                    }
                    .frame(width: geometry.size.width * CGFloat(min(current + 1, count)) / CGFloat(max(1, count)))
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: isTooltip
                    ? Constants.Theme.tooltipProgressBarHeight : UPExperienceLayout.progressBarHeight)
            }
        }
        .contentShape(Rectangle())
        // VoiceOver reads one "Step x of y" instead of every dot.
        .accessibilityElement(children: .ignore)
        .accessibility(label: Text("Step \(min(current + 1, count)) of \(count)"))
    }
}
