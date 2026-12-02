//
//  DebuggerList.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  One debugger tab's rows: snapshot properties or recorded events.
//

import SwiftUI

/// One debugger tab's rows in a scroll view, or a centred text when there are none. The store keeps at most 50
/// events per channel, so a `VStack` holds them on iOS 13, which has no lazy stack. A tap on a property row passes
/// its value to `onCopy`; a Status row's button passes its action to `onAction`.
internal struct DebuggerList: View {

    // MARK: Nested Types

    /// What a tab lists.
    enum Content: Equatable {
        /// Section headers and property rows, and the text shown without any.
        case properties([DebugListItem], emptyText: String)
        /// Recorded events, newest first.
        case events([DebugEvent])

        var isEmpty: Bool {
            switch self {
            case .properties(let items, _): return items.isEmpty
            case .events(let events): return events.isEmpty
            }
        }

        var emptyText: String {
            switch self {
            case .properties(_, let emptyText): return emptyText
            case .events: return DebuggerStrings.emptyEvents
            }
        }
    }

    private enum Constants {
        static let emptyFontSize: CGFloat = 17
        static let emptyInset: CGFloat = 24
        static let bottomInset: CGFloat = 16
        static let separatorInset: CGFloat = 16
    }

    // MARK: Properties

    let content: Content
    /// Called with a property's value when its row is tapped.
    let onCopy: (String) -> Void
    /// Called with a Status row's action when its button is tapped.
    let onAction: (DebugStatusAction) -> Void

    // MARK: Body

    var body: some View {
        if content.isEmpty {
            Text(content.emptyText)
                .font(.system(size: Constants.emptyFontSize))
                .foregroundColor(DebuggerPalette.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Constants.emptyInset)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    rows
                }
                .padding(.bottom, Constants.bottomInset)
            }
        }
    }

    @ViewBuilder private var rows: some View {
        switch content {
        case .properties(let items, _):
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                propertyItem(item)
                separator
            }
        case .events(let events):
            // New events arrive at the top; the ID keeps existing rows associated with their events.
            ForEach(events, id: \.id) { event in
                DebuggerEventRow(event: event)
                separator
            }
        }
    }

    @ViewBuilder private func propertyItem(_ item: DebugListItem) -> some View {
        switch item {
        case .header(let title):
            DebuggerHeaderRow(title: title)
        case let .row(key, value, actions):
            DebuggerPropertyRow(key: key, value: value, actions: actions, onTap: { onCopy(value) }, onAction: onAction)
        }
    }

    private var separator: some View {
        DebuggerPalette.separator
            .frame(height: 1 / UIScreen.main.scale)
            .padding(.leading, Constants.separatorInset)
    }
}
