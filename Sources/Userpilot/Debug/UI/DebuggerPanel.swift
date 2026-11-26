//
//  DebuggerPanel.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The debugger panel: title, close, tabs and the selected tab's list.
//

import SwiftUI

/// The debugger panel: title and close, the six tabs with a sliding indicator, the selected tab's list and the
/// "Copied" toast. Its UIKit host places it, fades it and tells the model when it opens and closes.
internal struct DebuggerPanel: View {

    // MARK: Nested Types

    private enum Constants {
        static let cornerRadius: CGFloat = 16
        static let titleFontSize: CGFloat = 18
        static let closeSymbolPointSize: CGFloat = 14
        static let closeSize: CGFloat = 48
        static let headerSpacing: CGFloat = 4
        static let headerTopInset: CGFloat = 4
        static let headerLeadingInset: CGFloat = 8
        static let headerTrailingInset: CGFloat = 4
        static let tabFontSize: CGFloat = 13
        static let tabHeight: CGFloat = 44
        static let tabMinimumScale: CGFloat = 0.8
        static let indicatorHeight: CGFloat = 2
        static let indicatorDuration: TimeInterval = 0.2
        static let toastFontSize: CGFloat = 13
        static let toastMinWidth: CGFloat = 88
        static let toastHeight: CGFloat = 32
        static let toastBottomInset: CGFloat = 24
        static let toastFadeDuration: TimeInterval = 0.2
    }

    // MARK: Properties

    @ObservedObject var model: DebuggerPanelModel
    /// Called on a tap of the close control, on main.
    let onClose: () -> Void

    @SwiftUI.Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: Body

    var body: some View {
        VStack(spacing: 0) {
            header
            tabs
            indicator
            DebuggerPalette.divider
                .frame(height: 1 / UIScreen.main.scale)
            DebuggerList(
                content: model.content(for: model.selectedTab),
                onCopy: { value in model.copy(value) },
                onAction: { action in model.perform(action) }
            )
                // A fresh list per tab, so each starts at its top.
                .id(model.selectedTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(DebuggerPalette.surface)
        .overlay(toast, alignment: .bottom)
        .clipShape(RoundedRectangle(cornerRadius: Constants.cornerRadius))
        .ignoringHostSafeArea()
    }

    private var header: some View {
        HStack(spacing: Constants.headerSpacing) {
            Text(DebuggerStrings.panelTitle)
                .font(.system(size: Constants.titleFontSize, weight: .bold))
                .foregroundColor(DebuggerPalette.text)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: Constants.closeSymbolPointSize, weight: .medium))
                    .foregroundColor(DebuggerPalette.icon)
                    .frame(width: Constants.closeSize, height: Constants.closeSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .accessibility(label: Text(DebuggerStrings.closeAccessibility))
        }
        .padding(.top, Constants.headerTopInset)
        .padding(.leading, Constants.headerLeadingInset)
        .padding(.trailing, Constants.headerTrailingInset)
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            ForEach(DebuggerPanelModel.Tab.allCases, id: \.self) { tab in
                Button(action: { model.select(tab) }, label: { tabLabel(tab) })
                    .buttonStyle(PlainButtonStyle())
                    .accessibility(addTraits: Self.tabTraits(isSelected: tab == model.selectedTab))
            }
        }
        .frame(height: Constants.tabHeight)
    }

    private func tabLabel(_ tab: DebuggerPanelModel.Tab) -> some View {
        Text(tab.title)
            .font(.system(size: Constants.tabFontSize, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(Constants.tabMinimumScale)
            .foregroundColor(tab == model.selectedTab ? DebuggerPalette.brand : DebuggerPalette.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }

    /// The selected tab says it is selected.
    static func tabTraits(isSelected: Bool) -> AccessibilityTraits {
        isSelected ? .isSelected : []
    }

    /// A bar under the selected tab that slides to the next one.
    private var indicator: some View {
        GeometryReader { proxy in
            let width = proxy.size.width / CGFloat(DebuggerPanelModel.Tab.allCases.count)
            DebuggerPalette.brand
                .frame(width: width, height: Constants.indicatorHeight)
                .offset(x: width * CGFloat(model.selectedTab.rawValue))
                .frame(width: proxy.size.width, height: Constants.indicatorHeight, alignment: .leading)
        }
        .frame(height: Constants.indicatorHeight)
        .animation(reduceMotion ? nil : .easeInOut(duration: Constants.indicatorDuration), value: model.selectedTab)
    }

    private var toast: some View {
        Text(DebuggerStrings.copied)
            .font(.system(size: Constants.toastFontSize, weight: .medium))
            .foregroundColor(.white)
            .frame(minWidth: Constants.toastMinWidth, minHeight: Constants.toastHeight)
            .background(DebuggerPalette.toastBackground)
            .clipShape(Capsule())
            .padding(.bottom, Constants.toastBottomInset)
            .opacity(model.showsCopied ? 1 : 0)
            // Shows at once, fades out.
            .animation(
                model.showsCopied ? nil : .easeIn(duration: Constants.toastFadeDuration),
                value: model.showsCopied
            )
            .accessibility(hidden: !model.showsCopied)
            .allowsHitTesting(false)
    }
}
