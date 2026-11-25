//
//  DebuggerEventRow.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  One recorded event: title, type tag, time and every property in full.
//

import SwiftUI

/// One recorded event: its title, a type tag, the time it was recorded and every property in full, each name bold.
internal struct DebuggerEventRow: View {

    private enum Constants {
        static let titleFontSize: CGFloat = 15
        static let detailFontSize: CGFloat = 12
        static let spacing: CGFloat = 8
        static let tagCornerRadius: CGFloat = 8
        static let tagHorizontalInset: CGFloat = 8
        static let tagVerticalInset: CGFloat = 4
        static let horizontalInset: CGFloat = 16
        static let verticalInset: CGFloat = 12
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    let event: DebugEvent

    var body: some View {
        VStack(alignment: .leading, spacing: Constants.spacing) {
            Text(event.title)
                .font(.system(size: Constants.titleFontSize, weight: .bold))
                .foregroundColor(DebuggerPalette.text)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Constants.spacing) {
                Text(event.typeLabel)
                    .font(.system(size: Constants.detailFontSize, weight: .bold))
                    .foregroundColor(DebuggerPalette.brand)
                    .fixedSize()
                    .padding(.horizontal, Constants.tagHorizontalInset)
                    .padding(.vertical, Constants.tagVerticalInset)
                    .background(
                        RoundedRectangle(cornerRadius: Constants.tagCornerRadius).fill(DebuggerPalette.tagBackground)
                    )
                Text(Self.time(event.timestampMs))
                    .font(.system(size: Constants.detailFontSize))
                    .foregroundColor(DebuggerPalette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !event.properties.isEmpty {
                properties
                    .foregroundColor(DebuggerPalette.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Constants.horizontalInset)
        .padding(.vertical, Constants.verticalInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DebuggerPalette.surface)
        .accessibilityElement(children: .combine)
    }

    /// One line per property, its name bold: `name: value`.
    private var properties: Text {
        let bold = Font.system(size: Constants.detailFontSize, weight: .bold)
        let regular = Font.system(size: Constants.detailFontSize)
        return Self.propertyLines(event.properties).enumerated().reduce(Text("")) { text, line in
            let name = Text((line.offset > 0 ? "\n" : "") + line.element.name).font(bold)
            return text + name + Text(line.element.value).font(regular)
        }
    }

    /// The time the row shows, local time to the millisecond.
    static func time(_ timestampMs: Int64) -> String {
        timeFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(timestampMs) / 1000))
    }

    /// Each property's bold part (`name: `) and its full value, in order.
    static func propertyLines(_ properties: [DebugProperty]) -> [(name: String, value: String)] {
        properties.map { (name: "\($0.key): ", value: $0.value) }
    }
}
