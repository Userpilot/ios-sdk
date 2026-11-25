//
//  DebuggerHeaderRow.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  A section title in a debugger list.
//

import SwiftUI

/// A section title in a debugger list, in capitals on a grey band.
internal struct DebuggerHeaderRow: View {

    private enum Constants {
        static let fontSize: CGFloat = 12
        static let horizontalInset: CGFloat = 16
        static let verticalInset: CGFloat = 11
        static let minHeight: CGFloat = 44
    }

    let title: String

    var body: some View {
        Text(Self.displayTitle(title))
            .font(.system(size: Constants.fontSize, weight: .bold))
            .foregroundColor(DebuggerPalette.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Constants.horizontalInset)
            .padding(.vertical, Constants.verticalInset)
            .frame(maxWidth: .infinity, minHeight: Constants.minHeight, alignment: .leading)
            .background(DebuggerPalette.headerBackground)
    }

    /// The title as the row shows it.
    static func displayTitle(_ title: String) -> String {
        title.uppercased()
    }
}
