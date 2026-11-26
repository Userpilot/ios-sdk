//
//  DebuggerPropertyRow.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  A property and its full value, and any Status buttons; tapping the property copies the value.
//

import SwiftUI

/// A bold property name over its full value, and any buttons under it. A tap on the property copies the value,
/// highlighting it like a list selection.
internal struct DebuggerPropertyRow: View {

    private enum Constants {
        static let keyFontSize: CGFloat = 14
        static let valueFontSize: CGFloat = 13
        static let spacing: CGFloat = 2
        static let horizontalInset: CGFloat = 16
        static let verticalInset: CGFloat = 10
        /// A Status row's buttons: 48 pt targets, this far apart.
        static let actionMinSize: CGFloat = 48
        static let actionSpacing: CGFloat = 24
    }

    let key: String
    let value: String
    let actions: [DebugStatusAction]
    let onTap: () -> Void
    let onAction: (DebugStatusAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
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
            if !actions.isEmpty {
                HStack(spacing: Constants.actionSpacing) {
                    ForEach(actions, id: \.self) { action in
                        actionButton(action)
                    }
                }
                .padding(.horizontal, Constants.horizontalInset)
            }
        }
    }

    /// A brand-coloured text button with a 48 pt touch target.
    private func actionButton(_ action: DebugStatusAction) -> some View {
        Button(
            action: { onAction(action) },
            label: {
                Text(action.title)
                    .font(.system(size: Constants.keyFontSize, weight: .medium))
                    .foregroundColor(DebuggerPalette.brand)
                    .frame(minWidth: Constants.actionMinSize, minHeight: Constants.actionMinSize, alignment: .leading)
                    .contentShape(Rectangle())
            }
        )
        .buttonStyle(PlainButtonStyle())
    }
}

/// Greys the row while it is pressed, as a list selection does.
private struct PressedRowStyle: SwiftUI.ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .background(configuration.isPressed ? DebuggerPalette.pressedRow : DebuggerPalette.surface)
    }
}
