//
//  Constants+Theme.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Native experience styling defaults, layout values and rich-text style names.
//

import UIKit

extension Constants {

    /// Shared presentation values; theme resolution and caching belong to ThemeHandler.
    enum Theme {
        // Carousels & Slide out
        static let delayTimeForExperience = 0.5
        static let delayTimeForDeepLink = 0.25
        static let headerTextSize = 16
        static let normalTextSize = 16
        static let dimSlideOutDegree = 40
        static let whiteColor = "#FFFFFF"
        static let grayColor = "#ACB5BD".color
        static let contentTopMargin = CGFloat(10)

        static let blurImageSize = CGSize(width: 64, height: 64)
        static let defaultTextMargin = "   "
        static let imageSize = CGFloat(300)
        /// The height of the Flow progress bar.
        static let stepsProgressBarHeight = CGFloat(5)

        /// NPS dismiss (close) button chip styling, as on Android.
        /// The chip is a translucent overlay on top of the NPS background: it darkens that background —
        /// more softly on near white backgrounds (perceived brightness above 217 of 255) — and lightens it
        /// instead when the background is already too dark to be darkened further (below 64 of 255). The
        /// title color follows the color the chip resolves to.
        static let npsDismissButtonDarkenOpacity = CGFloat(0.35)
        static let npsDismissButtonSoftDarkenOpacity = CGFloat(0.16)
        static let npsDismissButtonLightenOpacity = CGFloat(0.15)
        static let npsDismissLightBackgroundBrightness = CGFloat(217) / 255
        static let npsDismissDarkBackgroundBrightness = CGFloat(64) / 255
        static let npsDismissButtonHeight = CGFloat(34)
        static let npsDismissButtonMaxCornerRadius = npsDismissButtonHeight / 2
        static let npsDismissButtonPadding = CGFloat(20)
        static let npsDismissButtonTextSize = CGFloat(14)

        /// NPS header layout: the steps progress bar sits at the very top of the sheet and the dismiss
        /// button hangs below its container, so the button needs a margin to clear the bar.
        static let npsProgressBarTopInset = CGFloat(20)
        static let npsDismissButtonTopMargin = CGFloat(8)
        static let npsDismissButtonBottomOverhang = CGFloat(10)

        /// Survey
        static let surveyItemRatingMinWidth: Int = 80
        static let surveyContentTopMargin: Int = 16
        static let surveyTitleTextSize: CGFloat = 16
        static let surveyDescriptionTextSize: CGFloat = 13
        static let surveyHighLowTextSize: CGFloat = 12
        static let surveyPromptButtonTextSize: CGFloat = 12
        static let surveyDescriptionTextTopMargin: Int = 10
        static let surveyDefaultLikertViewCount: Int = 10
        static let npsDefaultLikertViewCount: Int = 11
        static let surveyMaxTextFieldCharCount: Int = 500
        static let surveyPromptViewButtonMargin: Int = 50
        static let surveyContentTopMargin24: Int = 24
        static let surveyLikertViewMaxCount: Int = 10
        static let surveyOpenTextEditTextHeight: Int = 80
        static let surveyTextSize = 14

        static let surveySingleTextDefaultCountryCode: String = "+1"
        static let surveySingleTextMaxLength: Int = 50
        static let surveyOtherChoice: String = "other"
        static let surveyOtherChoiceTag = 101

        static let textStyle = "textStyle"
        static let textLink = "link"
        static let textBold = "bold"
        static let textItalic = "italic"

        static let manual = "manual"
        static let borderRadius = 0

        // Tooltips
        /// Gap between the target and the card.
        static let tooltipGap: CGFloat = 8
        /// Minimum distance from the card to the screen edges.
        static let tooltipEdgeMargin: CGFloat = 24
        /// A window whose shorter side reaches this is a large screen, such as a tablet, where the card
        /// takes at most half the window. A phone in landscape or an iPad in narrow split view stays below it.
        static let tooltipLargeScreenMinSide: CGFloat = 600
        static let tooltipPointerHeight: CGFloat = 8
        /// How far the lit hole extends beyond the target.
        static let tooltipHighlightPadding: CGFloat = 4
        static let tooltipHighlightCornerRadius: CGFloat = 4
        static let tooltipCornerRadius: CGFloat = 12
        /// The card's padding.
        static let tooltipContentInset: CGFloat = 16
        /// The content's top inset while the close button shows; the first row sits beside the glyph.
        static let tooltipCloseButtonContentTop: CGFloat = 24
        /// Spacing above the action button and progress row.
        static let tooltipActionSpacing: CGFloat = 16
        /// A 44pt hit target with a 24pt close glyph.
        static let tooltipCloseButtonSize: CGFloat = 44
        static let tooltipCloseButtonGlyphInset: CGFloat = 10
        /// How far the glyph sits from the card's top and trailing edges.
        static let tooltipCloseGlyphEdgeInset: CGFloat = 12
        static let tooltipCloseButtonInset = tooltipCloseGlyphEdgeInset - tooltipCloseButtonGlyphInset
        /// Kept free at the end of the first row, so its text stops 8pt short of the glyph.
        static let tooltipCloseButtonClearance = tooltipCloseGlyphEdgeInset + tooltipCloseButtonSize
            - tooltipCloseButtonGlyphInset * 2 + 8 - tooltipContentInset
        /// The `2 of 3` counter's row.
        static let tooltipStepsCounterHeight: CGFloat = 20
        /// The dots' row, as tall as a dot.
        static let tooltipStepsDotsHeight: CGFloat = 6
        /// Delays between target lookups, in milliseconds, consumed in order rather than as a total deadline.
        static let tooltipRetryIntervals = [300, 600, 900, 1_200]
        /// Gap between the two lookups that must agree before a found target reveals.
        static let tooltipStillnessInterval: TimeInterval = 0.1
        /// Longest wait for a moving target to stop; after it the tooltip reveals at the latest position.
        static let tooltipStillnessTimeout: TimeInterval = 2
        /// How far, in points, a target may shift between two lookups and still count as still.
        static let tooltipStillnessTolerance: CGFloat = 0.5
        /// One tooltip transition: the glide to a new target or step, the dim's fade and blend, and how long a step
        /// waits to settle after a reveal or glide starts (Android `ExperienceTooltipState.TRANSITION_MS`).
        static let tooltipTransitionDuration: TimeInterval = 0.3
        /// A held Flow overlay's dim blend between steps, at the glide's pace.
        static let tooltipFlowFadeDuration = tooltipTransitionDuration
    }
}
