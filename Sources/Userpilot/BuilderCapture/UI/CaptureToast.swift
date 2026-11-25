//
//  CaptureToast.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Draws the transient capture message shown above the bottom of the screen.
//

import SwiftUI

/// A short operator message, dark in light and dark mode. Its UIKit host places it, fades it and lets touches
/// pass through.
internal struct CaptureToast: View {

    private enum Constants {
        static let fontSize: CGFloat = 13
        static let cornerRadius: CGFloat = 8
        static let padding: CGFloat = 12
        static let backgroundOpacity: Double = 0.87
    }

    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: Constants.fontSize, weight: .medium))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(Constants.padding)
            .background(
                RoundedRectangle(cornerRadius: Constants.cornerRadius)
                    .fill(Color(UPFloatingPill.Palette.pill).opacity(Constants.backgroundOpacity))
            )
            .ignoringHostSafeArea()
    }
}
