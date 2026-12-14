//
//  UPExperienceSections.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Lays out one flow step's sections: text, images, icon rows and buttons.
//

import SwiftUI

/// The same line mapping is shared by carousel and slideout, independent of their native host.
internal struct UPExperienceSections: View {
    let state: ExperienceRenderState
    let step: Step
    let theme: ExperienceTheme
    let loader: ImageLoading
    let width: CGFloat
    let region: ExperienceRenderRegion
    var skipsFirstBodyLine = false
    let action: () -> Void

    private var sections: [[Line]] {
        // Buttons go to the pinned footer; everything else scrolls in the body.
        var skip = skipsFirstBodyLine && region == .content
        return step.sections.map { section in
            section.lines.filter { line in
                guard (line.type == .button) == (region == .footer) else { return false }
                if skip { skip = false; return false }
                return true
            }
        }.filter { !$0.isEmpty }
    }

    var body: some View {
        VStack(spacing: UPExperienceLayout.spacing) {
            ForEach(sections.indices, id: \.self) { sectionIndex in
                VStack(spacing: UPExperienceLayout.spacing) {
                    ForEach(sections[sectionIndex].indices, id: \.self) { lineIndex in
                        lineView(sections[sectionIndex][lineIndex])
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func lineView(_ line: Line) -> some View {
        switch line.type {
        case .heading, .paragraph:
            richText(line, width: width)
        case .image:
            image(line)
        case .iconText:
            // As on Android: the icon is centred beside the text, fills its square and shows the blur first.
            HStack(alignment: .center, spacing: UPExperienceLayout.iconTextSpacing) {
                if let icon = line.attrs?.icon {
                    let size = CGSize(width: UPExperienceLayout.iconSize, height: UPExperienceLayout.iconSize)
                    UPExperienceImage(
                        model: state.imageModel(url: icon, blurHash: line.attrs?.hash, size: size, loader: loader),
                        size: size, fills: true, alt: line.attrs?.alt ?? "")
                }
                richText(line, width: max(1, width - UPExperienceLayout.iconSize - UPExperienceLayout.iconTextSpacing))
            }
        case .button:
            UPExperienceButton(
                title: line.buttonLabel, fontSize: line.buttonFontSize, bold: line.isButtonBold,
                italic: line.isButtonItalic, textAlignment: line.buttonTextAlignment,
                alignment: line.buttonFrameAlignment, action: action)
        }
    }

    private func richText(_ line: Line, width: CGFloat) -> some View {
        UPExperienceRichText(line: line, width: width)
    }

    @ViewBuilder
    private func image(_ line: Line) -> some View {
        if let url = line.attrs?.src {
            // Decode and display share the authored size for this width; never a SwiftUI layout proposal.
            let size = line.imageSize(fitting: width)
            UPExperienceImage(
                model: state.imageModel(url: url, blurHash: line.attrs?.hash, size: size, loader: loader),
                size: size, stretches: line.attrs?.style?.objectFit == "fill",
                fills: line.attrs?.style?.objectFit == "cover", picture: line.pictureSize(in: size),
                radius: line.attrs?.imageRadius ?? 0, alt: line.attrs?.alt ?? "")
        }
    }
}
