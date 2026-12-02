//
//  CaptureConfirmationView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Draws the confirmation sheet's content: preview, element count (and the targetable guide when nothing is),
//  screen name, Retry and Save.
//

import SwiftUI

/// The confirmation sheet's content. It holds the edited name and reports Retry and Save; its UIKit host draws the
/// card, slides it, moves it above the keyboard and reports the outcome. Semantic colours follow light and dark
/// mode; the actions stay brand purple in both.
internal struct CaptureConfirmationView: View {

    let annotatedScreenshot: UIImage
    let targetableElementCount: Int
    let onRetry: () -> Void
    /// Called with the name as typed; the host trims it and falls back to the suggestion.
    let onSave: (String) -> Void

    /// Space inside the scroll view when a compact vertical size class calls for a two-column sheet.
    var compactViewport: CGSize?
    @SwiftUI.State private var screenName: String

    init(
        annotatedScreenshot: UIImage,
        targetableElementCount: Int,
        suggestedScreenName: String,
        onRetry: @escaping () -> Void,
        onSave: @escaping (String) -> Void
    ) {
        self.annotatedScreenshot = annotatedScreenshot
        self.targetableElementCount = targetableElementCount
        self.onRetry = onRetry
        self.onSave = onSave
        _screenName = SwiftUI.State(initialValue: CaptureDocument.cappedName(suggestedScreenName))
    }

    private var landscapePreviewSize: CGSize? {
        guard let viewport = compactViewport else { return nil }
        let height = max(0, viewport.height - 2 * ConfirmationLayout.inset)
        let contentWidth = max(0, viewport.width - 2 * ConfirmationLayout.inset)
        let size = annotatedScreenshot.size
        let aspectRatio = size.height > 0 ? size.width / size.height : 1
        let width = min(height * aspectRatio, contentWidth * ConfirmationLayout.previewWidthFraction)
        return CGSize(width: width, height: height)
    }

    var body: some View {
        let previewSize = landscapePreviewSize
        let actionsHeight = ConfirmationLayout.controlHeight + ConfirmationLayout.spacing
        return HStack(alignment: .top, spacing: ConfirmationLayout.spacing) {
            if let previewSize {
                preview.frame(width: previewSize.width, height: previewSize.height)
            }
            // Keep the name field in the same subtree across rotation so editing can continue.
            VStack(alignment: .leading, spacing: ConfirmationLayout.spacing) {
                details.frame(
                    minHeight: previewSize.map { max(0, $0.height - actionsHeight) },
                    alignment: .topLeading
                )
                actions
            }
        }
        .padding(ConfirmationLayout.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ignoringHostSafeArea()
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: ConfirmationLayout.spacing) {
            Text(BuilderCaptureStrings.confirmationTitle)
                .font(.system(size: ConfirmationLayout.titleFontSize, weight: .semibold))
                .foregroundColor(Color(UIColor.label))
                .fixedSize(horizontal: false, vertical: true)
            if compactViewport == nil {
                preview.frame(height: ConfirmationLayout.previewHeight)
            }

            Text(BuilderCaptureStrings.targetableSummary(count: targetableElementCount))
                .font(.system(size: ConfirmationLayout.bodyFontSize))
                .foregroundColor(Color(targetableElementCount > 0 ? UIColor.secondaryLabel : UIColor.systemOrange))
                .fixedSize(horizontal: false, vertical: true)

            BuilderCaptureStrings.targetableHelpLink(count: targetableElementCount).map(CaptureHelpLink.init)

            CaptureNameField(text: $screenName)
                .padding(.leading, ConfirmationLayout.fieldTextInset)
                .frame(height: ConfirmationLayout.controlHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: ConfirmationLayout.cornerRadius)
                        .stroke(Color(UIColor.separator), lineWidth: ConfirmationLayout.borderWidth)
                )
        }
    }

    private var preview: some View {
        Image(uiImage: annotatedScreenshot)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .border(Color(UIColor.separator), width: ConfirmationLayout.borderWidth)
            .accessibility(label: Text(BuilderCaptureStrings.previewAccessibilityLabel))
    }

    private var actions: some View {
        HStack(spacing: ConfirmationLayout.spacing) {
            Button(BuilderCaptureStrings.retry, action: onRetry)
                .buttonStyle(CaptureActionButtonStyle(filled: false))
            Button(BuilderCaptureStrings.save) { onSave(screenName) }
                .buttonStyle(CaptureActionButtonStyle(filled: true))
        }
    }
}

// MARK: - ConfirmationLayout

private enum ConfirmationLayout {
    static let spacing: CGFloat = 16
    static let inset: CGFloat = 20
    static let previewHeight: CGFloat = 320
    static let previewWidthFraction: CGFloat = 0.6
    /// The name field's and the buttons' height.
    static let controlHeight: CGFloat = 48
    static let cornerRadius: CGFloat = 8
    static let titleFontSize: CGFloat = 20
    static let bodyFontSize: CGFloat = 14
    /// The name's and the buttons' text size.
    static let controlFontSize: CGFloat = 16
    static let borderWidth: CGFloat = 1
    /// Space between the field's border and its text.
    static let fieldTextInset: CGFloat = 8
    static let pressedOpacity: Double = 0.7
}

// MARK: - CaptureHelpLink

/// A brand-coloured text button that opens its guide in the browser.
private struct CaptureHelpLink: View {
    let link: BuilderCaptureStrings.HelpLink

    var body: some View {
        Button(
            action: { UIApplication.shared.open(link.url) },
            label: {
                Text(link.title)
                    .font(.system(size: ConfirmationLayout.bodyFontSize, weight: .medium))
                    .foregroundColor(Color(UPFloatingPill.Palette.brand))
                    .frame(minHeight: ConfirmationLayout.controlHeight, alignment: .leading)
                    .contentShape(Rectangle())
            }
        )
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - CaptureActionButtonStyle

/// Retry (outlined) and Save (filled) in brand purple, sharing the row equally. Dims while pressed.
private struct CaptureActionButtonStyle: SwiftUI.ButtonStyle {
    let filled: Bool

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        let brand = Color(UPFloatingPill.Palette.brand)
        let shape = RoundedRectangle(cornerRadius: ConfirmationLayout.cornerRadius)
        return configuration.label
            .font(.system(size: ConfirmationLayout.controlFontSize, weight: .medium))
            .foregroundColor(filled ? .white : brand)
            .frame(maxWidth: .infinity, minHeight: ConfirmationLayout.controlHeight)
            .background(shape.fill(filled ? brand : Color.clear))
            .overlay(shape.stroke(filled ? Color.clear : brand, lineWidth: ConfirmationLayout.borderWidth))
            .contentShape(shape)
            .opacity(configuration.isPressed ? ConfirmationLayout.pressedOpacity : 1)
    }
}

// MARK: - CaptureNameField

/// The screen name. A plain `UITextField`, so it shows a Done key on iOS 13; Done closes the keyboard, and the name
/// is cut at `CaptureDocument.maxNameLength` code points, the `display_name` limit.
private struct CaptureNameField: UIViewRepresentable {
    @SwiftUI.Binding var text: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        field.placeholder = BuilderCaptureStrings.screenNamePlaceholder
        field.font = .systemFont(ofSize: ConfirmationLayout.controlFontSize)
        field.borderStyle = .none
        field.autocorrectionType = .no
        field.tintColor = UPFloatingPill.Palette.brand
        field.clearButtonMode = .whileEditing
        field.returnKeyType = .done
        // Fill the row rather than growing with the text.
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        // Only write back a real change, so the cursor doesn't jump while typing.
        if field.text != text { field.text = text }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: CaptureNameField
        init(_ parent: CaptureNameField) { self.parent = parent }

        @objc func textChanged(_ field: UITextField) { parent.text = field.text ?? "" }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return true
        }

        /// A longer paste is cut at the limit.
        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            guard let text = textField.text, let range = Range(range, in: text) else { return true }
            let updated = text.replacingCharacters(in: range, with: string)
            guard updated.unicodeScalars.count > CaptureDocument.maxNameLength else { return true }
            let capped = CaptureDocument.cappedName(updated)
            textField.text = capped
            parent.text = capped
            return false
        }
    }
}
