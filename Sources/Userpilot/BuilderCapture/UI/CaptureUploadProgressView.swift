//
//  CaptureUploadProgressView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Draws the upload progress card: a spinner and the keep-the-app-open message.
//

import SwiftUI

/// A solid alert-sized card, centred in its host: a brand spinner, "Uploading screenshot" and the request to keep
/// the app open. It has no buttons. The background and text follow light and dark mode; the text follows the text
/// size setting.
internal struct CaptureUploadProgressView: View {

    private enum Constants {
        static let cardWidth: CGFloat = 270
        static let cornerRadius: CGFloat = 14
        static let contentInset: CGFloat = 20
        static let spacing: CGFloat = 12
    }

    var body: some View {
        VStack(spacing: Constants.spacing) {
            CaptureSpinner()
                .fixedSize()
            Text(BuilderCaptureStrings.uploadingTitle)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
                // VoiceOver starts on the title, as it does in an alert.
                .accessibility(sortPriority: 1)
            Text(BuilderCaptureStrings.uploadingMessage)
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(Color(UIColor.label))
        .multilineTextAlignment(.center)
        .padding(Constants.contentInset)
        .frame(width: Constants.cardWidth)
        .background(
            RoundedRectangle(cornerRadius: Constants.cornerRadius).fill(Color(UIColor.systemBackground))
        )
        .accessibilityElement(children: .contain)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoringHostSafeArea()
    }
}

// MARK: - CaptureSpinner

/// The system's large spinner in brand purple, spinning from the start (iOS 13 has no SwiftUI spinner).
private struct CaptureSpinner: UIViewRepresentable {

    func makeUIView(context: Context) -> UIActivityIndicatorView {
        let indicator = UIActivityIndicatorView(style: .large)
        indicator.color = UPFloatingPill.Palette.brand
        indicator.hidesWhenStopped = false
        indicator.startAnimating()
        return indicator
    }

    func updateUIView(_ indicator: UIActivityIndicatorView, context: Context) {}
}
