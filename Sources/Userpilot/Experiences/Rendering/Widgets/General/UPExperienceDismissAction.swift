//
//  UPExperienceDismissAction.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The text chip that dismisses an NPS ("Not now", "Close").
//

import SwiftUI

/// The dismiss chip, shaded against the card as in the previous release and on Android. Scaled text grows the chip
/// instead of clipping, and taps reach Apple's 44 pt target around it without changing the layout.
internal struct UPExperienceDismissAction: View {
    @SwiftUI.Environment(\.experienceStyle) private var style
    let title: String
    let action: () -> Void

    var body: some View {
        let height = Constants.Theme.npsDismissButtonHeight
        let overlay = Self.dismissChipOverlay(brightness: style.background.perceivedBrightness())
        return Button(action: action) {
            Text(title)
                .experienceFont(style.fontName, size: Constants.Theme.npsDismissButtonTextSize)
                .foregroundColor(Color(overlay.withAlphaComponent(1)))
                .padding(.horizontal, Constants.Theme.npsDismissButtonPadding)
                .frame(minHeight: height)
                .background(Color(overlay))
                .clipShape(RoundedRectangle(
                    cornerRadius: min(style.cardRadius, Constants.Theme.npsDismissButtonMaxCornerRadius)))
                // Taps reach 5 pt past the chip's top and bottom.
                .contentShape(Rectangle().inset(by: (height - UPExperienceLayout.touchTargetSize) / 2))
        }
        .buttonStyle(PlainButtonStyle())
    }

    /// The chip over a background of this perceived `brightness` (0 to 1): light over dark, dark otherwise.
    static func dismissChipOverlay(brightness: CGFloat) -> UIColor {
        if brightness < Constants.Theme.npsDismissDarkBackgroundBrightness {
            return UIColor.white.withAlphaComponent(Constants.Theme.npsDismissButtonLightenOpacity)
        }
        return UIColor.black.withAlphaComponent(
            brightness > Constants.Theme.npsDismissLightBackgroundBrightness
                ? Constants.Theme.npsDismissButtonSoftDarkenOpacity
                : Constants.Theme.npsDismissButtonDarkenOpacity)
    }
}
