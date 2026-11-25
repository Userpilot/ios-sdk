//
//  UPExperienceTextField.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  A one-line input: a plain UITextField that can take focus, show Next or Done and report being left.
//

import SwiftUI

/// A survey's one-line input (a single input's field, or the Other answer typed where the option's title was). A plain
/// `UITextField`, so it can take focus, set its return key and report being left on iOS 13 too. Its colors and font
/// follow the experience style.
internal struct UPExperienceTextField: UIViewRepresentable {
    @SwiftUI.Binding var text: String
    let placeholder: String
    var keyboardType: UIKeyboardType = .default
    /// Takes focus as soon as it is on screen, as a picked Other row does.
    var focusesOnAppear = false
    /// Takes focus while set; `onFocus` reports it taken.
    var focused = false
    /// Read as the field takes focus, so Next or Done matches the inputs on the page at that moment.
    var returnKey: () -> UIReturnKeyType = { .done }
    var onFocus: () -> Void = {}
    /// Return: true when focus moved on to another input; otherwise the keyboard closes.
    var onReturn: () -> Bool = { false }
    /// The user left the field: for another field, with Next or Done, or with a tap elsewhere.
    var onEndEditing: () -> Void = {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        // Answers are sent exactly as typed.
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.autocapitalizationType = .none
        // Fill the row rather than growing with the text.
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        // Once the row is on screen.
        if focusesOnAppear { performOn(.main) { [weak field] in field?.becomeFirstResponder() } }
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        // Only write back a real change, so the cursor doesn't jump while typing.
        if field.text != text { field.text = text }
        let style = context.environment.experienceStyle
        let font = ExperienceFonts.font(
            family: style.fontName, size: UPExperienceLayout.bodySize, category: context.environment.sizeCategory)
        field.font = font
        field.textColor = style.text
        field.keyboardType = keyboardType
        field.attributedPlaceholder = NSAttributedString(
            string: placeholder, attributes: [.foregroundColor: style.placeholder, .font: font])
        field.textAlignment = context.environment.layoutDirection == .rightToLeft ? .right : .left
        // VoiceOver reads the placeholder as the field's name.
        field.accessibilityLabel = placeholder
        guard focused else { return }
        // After this update, once the field is on screen.
        let onFocus = self.onFocus
        performOn(.main) { [weak field] in
            field?.becomeFirstResponder()
            onFocus()
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: UPExperienceTextField
        init(_ parent: UPExperienceTextField) { self.parent = parent }
        @objc func textChanged(_ field: UITextField) { parent.text = field.text ?? "" }

        func textFieldShouldBeginEditing(_ field: UITextField) -> Bool {
            field.returnKeyType = parent.returnKey()
            return true
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            if !parent.onReturn() { field.resignFirstResponder() }
            return false
        }

        func textFieldDidEndEditing(_ field: UITextField) { parent.onEndEditing() }
    }
}
