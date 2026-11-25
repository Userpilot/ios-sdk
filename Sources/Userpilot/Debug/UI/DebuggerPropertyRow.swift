//
//  DebuggerPropertyRow.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  A property and its full value; tapping it copies the value.
//

import SwiftUI

/// A bold property name over its full value. A tap copies the value, highlighting the row like a list selection.
internal struct DebuggerPropertyRow: View {

    private enum Constants {
        static let keyFontSize: CGFloat = 14
        static let valueFontSize: CGFloat = 13
        static let spacing: CGFloat = 2
        static let horizontalInset: CGFloat = 16
        static let verticalInset: CGFloat = 10
    }

    let key: String
    let value: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: Constants.spacing) {
                Text(key)
                    .font(.system(size: Constants.keyFontSize, weight: .bold))
                    .foregroundColor(DebuggerPalette.text)
                Text(value)
                    .font(.system(size: Constants.valueFontSize))
                    .foregroundColor(DebuggerPalette.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Constants.horizontalInset)
            .padding(.vertical, Constants.verticalInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressedRowStyle())
    }
}

/// Greys the row while it is pressed, as a list selection does.
private struct PressedRowStyle: SwiftUI.ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .background(configuration.isPressed ? DebuggerPalette.pressedRow : DebuggerPalette.surface)
    }
}
