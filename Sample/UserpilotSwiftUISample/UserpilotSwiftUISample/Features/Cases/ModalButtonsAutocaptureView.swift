//
//  ModalButtonsAutocaptureView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 22/06/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Exercises SwiftUI button capture inside sheets and full-screen modal presentations.
//

import SwiftUI
import Userpilot

struct ModalButtonsAutocaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var counter = 0

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("This screen is presented as a sheet, not pushed with navigationDestination.")
                    .userpilotTarget("sample.ModalButtonsAutocaptureView.text.1")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button("Modal Primary Button") {
                    counter += 1
                }
                    .userpilotTarget("sample.ModalButtonsAutocaptureView.button.1")
                .buttonStyle(.borderedProminent)

                Button {
                    counter += 1
                } label: {
                    Text("Modal Custom Styled Button")
                        .userpilotTarget("sample.ModalButtonsAutocaptureView.text.2")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.purple)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                    .userpilotTarget("sample.ModalButtonsAutocaptureView.button.2")

                Button("Dismiss Modal") {
                    dismiss()
                }
                    .userpilotTarget("sample.ModalButtonsAutocaptureView.button.3")
                .buttonStyle(.bordered)

                Text("Tapped \(counter) times")
                    .userpilotTarget("sample.ModalButtonsAutocaptureView.text.3")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .padding()
            .navigationTitle("Modal Buttons")
            .userpilotScreenName("Modal Buttons")
        }
    }
}
