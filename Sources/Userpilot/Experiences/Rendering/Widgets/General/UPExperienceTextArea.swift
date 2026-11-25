//
//  UPExperienceTextArea.swift
//  Userpilot SDK
//
//  Created by Userpilot on 09/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Multiline input: a plain UITextView inside SwiftUI chrome; answers and limits stay in presentation state.
//

import SwiftUI

/// A visible placeholder does not become the answer or overwrite a focused text view.
internal struct UPExperienceTextArea: View {
    @SwiftUI.Environment(\.sizeCategory) private var sizeCategory
    @SwiftUI.Environment(\.experienceStyle) private var style
    @SwiftUI.Binding var text: String
    let placeholder: String
    /// Draws the outline in the error color, for a marked survey question.
    var marked = false
    /// Takes focus while set; `onFocus` reports it taken.
    var focused = false
    var onFocus: () -> Void = {}

    var body: some View {
        VStack(alignment: .trailing, spacing: UPExperienceLayout.counterSpacing) {
            ZStack(alignment: .topLeading) {
                UPExperienceTextView(
                    text: $text, color: style.text, placeholder: placeholder,
                    font: ExperienceFonts.font(
                        family: style.fontName, size: UPExperienceLayout.bodySize, category: sizeCategory),
                    focused: focused, onFocus: onFocus)
                if text.isEmpty {
                    // The text view's own label already carries the placeholder.
                    UPExperienceText(text: placeholder, color: style.placeholder, size: UPExperienceLayout.bodySize)
                    .accessibility(hidden: true)
                    // Taps pass through to the text view underneath.
                    .padding(12).allowsHitTesting(false)
                }
            }
            // Fixed height that grows only with text size, so typing never resizes the card.
            .frame(height: ExperienceFonts.scaledSize(UPExperienceLayout.textAreaHeight, for: sizeCategory))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(
                Color(marked ? style.error : Constants.Theme.grayColor), lineWidth: 1))
            Text("\(text.count)/500")
                .experienceFont(style.fontName, size: UPExperienceLayout.footnoteSize)
                .foregroundColor(Color(style.placeholder))
        }
    }
}

/// iOS 13 has no multiline SwiftUI input, so this is a plain `UITextView` on every OS.
/// Its font comes from the shared resolver.
private struct UPExperienceTextView: UIViewRepresentable {
    @SwiftUI.Binding var text: String
    let color: UIColor
    let placeholder: String
    let font: UIFont
    let focused: Bool
    let onFocus: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.textContainerInset = UIEdgeInsets(top: 12, left: 8, bottom: 12, right: 8)
        // Answers are sent exactly as typed: no autocorrect or smart punctuation.
        view.autocorrectionType = .no
        view.spellCheckingType = .no
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.smartInsertDeleteType = .no
        view.autocapitalizationType = .none
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        // Only write back a real change, so the cursor doesn't jump while typing.
        if view.text != text { view.text = text }
        view.semanticContentAttribute =
            context.environment.layoutDirection == .rightToLeft
            ? .forceRightToLeft : .forceLeftToRight
        view.textAlignment = context.environment.layoutDirection == .rightToLeft ? .right : .left
        view.textColor = color
        view.font = font
        // VoiceOver reads the placeholder as the field's name.
        view.accessibilityLabel = placeholder
        guard focused else { return }
        // After this update, once the view is on screen.
        let onFocus = self.onFocus
        performOn(.main) { [weak view] in
            view?.becomeFirstResponder()
            onFocus()
        }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: UPExperienceTextView
        init(_ parent: UPExperienceTextView) { self.parent = parent }
        func textViewDidChange(_ textView: UITextView) { parent.text = textView.text }
    }
}
