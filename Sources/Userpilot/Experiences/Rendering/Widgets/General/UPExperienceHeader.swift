//
//  UPExperienceHeader.swift
//  Userpilot SDK
//
//  Copyright © 2026 Userpilot. All rights reserved.
//

import SwiftUI

/// Uses the first rendered span, including the authored family, style and the effective Dynamic Type size.
internal extension Line {
    func firstTextFont(style: UPExperienceStyle, category: ContentSizeCategory) -> UIFont? {
        let runs = textRuns(style: style)
        guard let run = runs.first(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        else { return nil }
        return ExperienceFonts.font(family: style.fontName, size: run.size, bold: run.bold, italic: run.italic,
                                    category: category)
    }
}

internal extension UIFont {
    func closeTargetTop(textTop: CGFloat, target: CGFloat) -> CGFloat {
        max(0, textTop + ascender - capHeight / 2 - target / 2)
    }
}

/// A regular card pins only its leading text alongside close. The remaining content can scroll at full width.
internal enum UPExperienceHeaderTitle {
    case flow(Line)
    case survey(SurveyStep)

    static func flow(step: Step?, theme: ExperienceTheme, carousel: Bool) -> Self? {
        guard theme.isDismissButtonEnabled, !carousel || theme.contentAlignment == .top,
            let first = step?.sections.lazy.flatMap(\.lines).first(where: { $0.type != .button }),
            first.type == .heading || first.type == .paragraph,
            first.hasVisibleText else { return nil }
        return .flow(first)
    }

    static func survey(model: SurveyViewModel) -> Self? {
        guard let survey = model.surveyContent else { return nil }
        let step = survey.type == .list ? survey.modules.first { $0.type != .completed }
            : survey.modules[safe: model.currentStep]
        guard let step, step.type != .completed,
            step.question?.isEmpty == false || step.subheader?.isEmpty == false else { return nil }
        return .survey(step)
    }

    var questionID: Int? {
        if case .survey(let step) = self { return step.id }
        return nil
    }

    private static let surveySize = CGFloat(Constants.Theme.surveyTitleTextSize)

    func font(style: UPExperienceStyle, category: ContentSizeCategory) -> UIFont? {
        switch self {
        case .flow(let line): return line.firstTextFont(style: style, category: category)
        case .survey(let step):
            let hasQuestion = step.question?.isEmpty == false
            let size = hasQuestion ? Self.surveySize : CGFloat(Constants.Theme.surveyDescriptionTextSize)
            return ExperienceFonts.font(family: style.fontName, size: size, bold: hasQuestion, category: category)
        }
    }

    static func textWidth(in width: CGFloat) -> CGFloat {
        max(1, width - UPExperienceLayout.touchTargetSize + UPExperienceLayout.closeTargetInset)
    }

    /// A very tall title belongs in the scrolling body, so there is always room to reach later content.
    func fitting(width: CGFloat, availableHeight: CGFloat, style: UPExperienceStyle,
                 category: ContentSizeCategory) -> Self? {
        let string: NSAttributedString
        switch self {
        case .flow(let line):
            string = line.textRuns(style: style).attributedString(family: style.fontName, category: category,
                                                                  alignment: line.runAlignment)
        case .survey(let step):
            guard let font = font(style: style, category: category) else { return nil }
            let text = step.question?.isEmpty == false ? step.question : step.subheader
            string = NSAttributedString(string: (text ?? "") + (step.isRequired == true ? " *" : ""),
                                        attributes: [.font: font])
        }
        let height = UPExperienceLinkText.height(of: string, width: Self.textWidth(in: width))
        return height + UPExperienceLayout.closeTargetInset <= availableHeight / 2 ? self : nil
    }

    @ViewBuilder func text(width: CGFloat) -> some View {
        switch self {
        case .flow(let line): UPExperienceRichText(line: line, width: width)
        case .survey(let step):
            if step.question?.isEmpty == false {
                Self.questionText(step)
            } else {
                UPExperienceText(text: step.subheader ?? "", size: CGFloat(Constants.Theme.surveyDescriptionTextSize),
                                 suffix: step.isRequired == true ? " *" : "")
            }
        }
    }

    static func questionText(_ step: SurveyStep) -> some View {
        UPExperienceText(text: step.question ?? "", size: surveySize, bold: true,
                         suffix: step.isRequired == true ? " *" : "")
    }
}

internal struct UPExperienceHeader: View {
    let title: UPExperienceHeaderTitle?
    let width: CGFloat
    var color: UIColor?
    let close: () -> Void
    @SwiftUI.Environment(\.experienceStyle) private var style
    @SwiftUI.Environment(\.sizeCategory) private var category

    var body: some View {
        Group {
            if let title, let font = title.font(style: style, category: category) {
                let target = UPExperienceLayout.touchTargetSize
                let inset = UPExperienceLayout.closeTargetInset
                let top = max(inset, target / 2 - font.ascender + font.capHeight / 2)
                HStack(alignment: .top, spacing: 0) {
                    title.text(width: UPExperienceHeaderTitle.textWidth(in: width))
                        .accessibility(addTraits: .isHeader)
                        .padding(.top, top)
                    UPExperienceClose(color: color, action: close)
                        .frame(width: target - inset)
                        .padding(.top, font.closeTargetTop(textTop: top, target: target))
                }
            } else {
                UPExperienceClose(color: color, action: close)
            }
        }
    }
}
