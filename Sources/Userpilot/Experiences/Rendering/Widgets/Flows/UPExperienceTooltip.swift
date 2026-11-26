//
//  UPExperienceTooltip.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import SwiftUI

/// A tooltip card's scrolling body: the step's first heading, all its paragraphs and its first button, in that order.
/// Only the sections present take space. The close row and the progress sit outside the body, so they stay put
/// while a long body scrolls.
internal struct UPExperienceTooltip: View {
    let content: TooltipContent
    let width: CGFloat
    let action: (ButtonAction?) -> Void

    var body: some View {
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
