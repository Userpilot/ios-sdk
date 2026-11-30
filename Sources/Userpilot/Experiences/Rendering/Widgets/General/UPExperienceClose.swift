//
//  UPExperienceClose.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The close (×) control shown in an experience's header.
//

import SwiftUI

/// The close control sits at the trailing edge, mirrored for right-to-left content.
internal struct UPExperienceClose: View {
    @SwiftUI.Environment(\.experienceStyle) private var style
    var color: UIColor?
    var isTooltip = false
    let action: () -> Void

    var body: some View {
        let target = isTooltip ? Constants.Theme.tooltipCloseButtonSize : UPExperienceLayout.touchTargetSize
        return Button(action: action) {
            glyph
                .foregroundColor(Color(color ?? style.text))
                .frame(width: target, height: target)
                .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibility(label: Text("Close"))
        .padding(.trailing, isTooltip ? 0 : -UPExperienceLayout.closeTargetInset)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    @ViewBuilder private var glyph: some View {
        if isTooltip {
            let size = Constants.Theme.tooltipCloseGlyphSize
            let stroke = Constants.Theme.tooltipCloseGlyphStroke
            let near = stroke / 2
            let far = size - near
            Path { path in
                path.move(to: CGPoint(x: near, y: near))
                path.addLine(to: CGPoint(x: far, y: far))
                path.move(to: CGPoint(x: far, y: near))
                path.addLine(to: CGPoint(x: near, y: far))
            }
            .stroke(style: StrokeStyle(lineWidth: stroke, lineCap: .round))
            .frame(width: size, height: size)
        } else {
            Image(systemName: "xmark")
                .font(.system(size: UPExperienceLayout.closeGlyphSize, weight: .semibold))
        }
    }
}
