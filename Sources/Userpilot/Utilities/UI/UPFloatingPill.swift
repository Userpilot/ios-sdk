//
//  UPFloatingPill.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The dark floating pill with a primary control and a close control.
//

import SwiftUI

// MARK: - UPFloatingPill

/// The SDK's floating pill: a brand-coloured primary control and a close control, each a 48 × 48 target, on a dark
/// 112 × 56 capsule. It only draws and reports taps; its UIKit host positions, drags and docks it.
internal struct UPFloatingPill: View {

    // MARK: Nested Types

    /// What the primary control shows.
    enum Glyph {
        /// A white ring around a white dot, the Builder capture control.
        case capture
        /// The Userpilot logo filling the purple circle, the debugger's open and close control.
        case debugger
    }

    /// The pill's colours. It stays dark in light and dark mode.
    enum Palette {
        /// Near-black pill — the border that separates the purple control from whatever host-app colour happens
        /// to sit underneath it.
        static let pill = UIColor(red: 16 / 255, green: 24 / 255, blue: 40 / 255, alpha: 1)
        /// Userpilot purple (#6765E8), the sample apps' primary colour and the debugger's accent.
        static let brand = UIColor(red: 103 / 255, green: 101 / 255, blue: 232 / 255, alpha: 1)
    }

    private enum Constants {
        static let height: CGFloat = 56
        /// Padding between the pill's edge and the controls it holds.
        static let padding: CGFloat = 4
        /// Gap between the primary control and the close control.
        static let spacing: CGFloat = 8
        static let targetSize: CGFloat = 48
        static let closeSymbolPointSize: CGFloat = 14
        static let shadowRadius: CGFloat = 8
        static let shadowOpacity: Double = 0.35
    }

    // MARK: Properties

    /// The pill's fixed size, which its host docks by.
    static let size = CGSize(
        width: Constants.padding * 2 + Constants.targetSize * 2 + Constants.spacing,
        height: Constants.height
    )

    let glyph: Glyph
    let primaryLabel: String
    /// Read after the primary label; `nil` adds no hint.
    let primaryHint: String?
    let closeLabel: String
    /// Called on a tap of the primary control, on main.
    let onPrimary: () -> Void
    /// Called on a tap of the close control, on main.
    let onClose: () -> Void

    // MARK: Body

    var body: some View {
        HStack(spacing: Constants.spacing) {
            Button(action: onPrimary) {
                glyphView
                    .frame(width: Constants.targetSize, height: Constants.targetSize)
                    .background(Circle().fill(Color(Palette.brand)))
                    .contentShape(Circle())
            }
            .buttonStyle(PlainButtonStyle())
            .accessibility(label: Text(primaryLabel))
            .accessibilityHint(ifPresent: primaryHint)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: Constants.closeSymbolPointSize, weight: .medium))
                    .foregroundColor(.white)
                    .frame(width: Constants.targetSize, height: Constants.targetSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .accessibility(label: Text(closeLabel))
        }
        .padding(Constants.padding)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(
            Capsule()
                .fill(Color(Palette.pill))
                .shadow(color: Color.black.opacity(Constants.shadowOpacity), radius: Constants.shadowRadius)
        )
        .ignoringHostSafeArea()
    }

    @ViewBuilder private var glyphView: some View {
        switch glyph {
        case .capture:
            CaptureGlyphShape()
                .fill(Color.white, style: FillStyle(eoFill: true))
        case .debugger:
            // The logo is a purple square; the circle crops it to the control.
            if let logo = UIImage.userpilotImage(named: "userpilot_debugger_logo") {
                Image(uiImage: logo)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(Circle())
            }
        }
    }
}

private extension View {

    /// Adds `hint` for VoiceOver, or nothing when there is none.
    @ViewBuilder func accessibilityHint(ifPresent hint: String?) -> some View {
        if let hint {
            accessibility(hint: Text(hint))
        } else {
            self
        }
    }
}

// MARK: - CaptureGlyphShape

/// A ring and a centre dot, filled even-odd: radii 11 and 9 bound the ring, 4 is the dot.
private struct CaptureGlyphShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for radius: CGFloat in [11, 9, 4] {
            path.addEllipse(in: CGRect(
                x: rect.midX - radius, y: rect.midY - radius, width: radius * 2, height: radius * 2))
        }
        return path
    }
}
