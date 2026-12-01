//
//  RedactAndIgnoreTestView.swift
//  UserpilotSwiftUISample
//
//  Created by Userpilot on 15/03/2026.
//
//  This file exercises the userpilotRedactText() and userpilotIgnoreInteractions() APIs
//

import SwiftUI
import Userpilot

struct RedactAndIgnoreTestView: View {
    @State private var password = ""
    @State private var balance = "$12,345.67"
    @State private var accountNumber = "****-1234"
    @State private var debugMode = false
    @State private var showAlert = false
    @State private var tapCount = 0
    @State private var selectedTransaction: String?
    
    // Sample data
    let transactions = [
        "$150.00",
        "$2,500.00",
        "$89.99",
        "$1,200.00"
    ]
    
    let adminActions = [
        "Clear Cache",
        "Reset Settings",
        "Export Logs",
        "Delete All Data"
    ]
    
    var body: some View {
        ScrollView {
            VStack(spacing: 30) {
                Text("Redact & Ignore Test")
                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.1")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .padding(.top)
                
                // MARK: - Example 1: Redact Text in Sensitive Data
                GroupBox("Example 1: Redact Sensitive Text") {
                    VStack(alignment: .leading, spacing: 15) {
                        Text("These values will be redacted (****) in analytics:")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.2")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        // Balance display with redaction
                        HStack {
                            Text("Balance:")
                                .userpilotTarget("sample.RedactAndIgnoreTestView.text.3")
                                .font(.headline)
                            Spacer()
                            Text(balance)
                                .userpilotTarget("sample.RedactAndIgnoreTestView.text.4")
                                .font(.headline)
                                .foregroundStyle(.green)
                                .userpilotRedactText(true)
                        }
                        .padding()
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(8)
                        
                        // Account number with redaction
                        HStack {
                            Text("Account:")
                                .userpilotTarget("sample.RedactAndIgnoreTestView.text.5")
                                .font(.headline)
                            Spacer()
                            Text(accountNumber)
                                .userpilotTarget("sample.RedactAndIgnoreTestView.text.6")
                                .font(.headline)
                                .foregroundStyle(.blue)
                                .userpilotRedactText(true)
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                        
                        // Password field
                        SecureField("Password", text: $password)
                            .userpilotTarget("sample.RedactAndIgnoreTestView.securefield.1")
                            .textFieldStyle(.roundedBorder)
                            .userpilotRedactText(true)
                        
                        Text("☝️ All text above is redacted in captured events")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.7")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                .padding(.horizontal)
                
                // MARK: - Example 2: Redact Transaction List
                GroupBox("Example 2: Redact Items in List") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Transaction values will be redacted:")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.8")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        List(Array(transactions.enumerated()), id: \.offset) { index, transaction in
                            HStack {
                                Image(systemName: "dollarsign.circle.fill")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.image.1.\(index)")
                                    .foregroundColor(.red)
                                
                                Text(transaction)
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.9.\(index)")
                                    .font(.headline)
                                    .foregroundStyle(.red)
                                    .userpilotRedactText(true)
                                
                                Spacer()
                                
                                if selectedTransaction == transaction {
                                    Image(systemName: "checkmark")
                                        .userpilotTarget("sample.RedactAndIgnoreTestView.image.2.\(index)")
                                        .foregroundColor(.green)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedTransaction = transaction
                            }
                        }
                        .frame(height: 200)
                        .listStyle(.plain)
                        
                        Text("☝️ Transaction amounts are redacted but interactions are tracked")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.10")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                .padding(.horizontal)
                
                // MARK: - Example 3: Ignore Interactions - Debug Button
                GroupBox("Example 3: Ignore Button Interactions") {
                    VStack(spacing: 15) {
                        Text("This button won't be tracked:")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.11")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Button(action: {
                            tapCount += 1
                            showAlert = true
                        }) {
                            HStack {
                                Image(systemName: "ladybug.fill")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.image.3")
                                Text("Debug Button (Tapped \(tapCount) times)")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.12")
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.purple)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                        }
                            .userpilotTarget("sample.RedactAndIgnoreTestView.button.1")
                        .userpilotIgnoreInteractions(true)
                        
                        Text("☝️ No interaction events captured for this button")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.13")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                .padding(.horizontal)
                
                // MARK: - Example 4: Ignore Entire Section
                GroupBox("Example 4: Ignore Admin Controls Section") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("All interactions in this section are ignored:")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.14")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        VStack(spacing: 10) {
                            Toggle("Debug Mode", isOn: $debugMode)
                                .userpilotTarget("sample.RedactAndIgnoreTestView.toggle.1")
                            
                            ForEach(adminActions, id: \.self) { action in
                                Button(action: {
                                    print("\(action) tapped")
                                }) {
                                    HStack {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .userpilotTarget("sample.RedactAndIgnoreTestView.image.4.\(action)")
                                            .foregroundColor(.red)
                                        Text(action)
                                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.15.\(action)")
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .userpilotTarget("sample.RedactAndIgnoreTestView.image.5.\(action)")
                                            .foregroundColor(.gray)
                                    }
                                    .padding()
                                    .background(Color.red.opacity(0.1))
                                    .cornerRadius(8)
                                }
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.button.2.\(action)")
                                .buttonStyle(.plain)
                            }
                        }
                        .userpilotIgnoreInteractions(true)
                        
                        Text("☝️ No interactions tracked in admin section")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.16")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                .padding(.horizontal)
                
                // MARK: - Example 5: Combined - Redact + Ignore
                GroupBox("Example 5: Combined Redaction + Ignore") {
                    VStack(alignment: .leading, spacing: 15) {
                        Text("This section has both redacted text AND ignored interactions:")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.17")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        VStack(spacing: 12) {
                            HStack {
                                Text("Secret Code:")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.18")
                                    .font(.headline)
                                Spacer()
                                Text("ABC-123-XYZ")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.19")
                                    .font(.headline)
                                    .foregroundStyle(.purple)
                                    .userpilotRedactText(true)
                            }
                            .padding()
                            .background(Color.purple.opacity(0.1))
                            .cornerRadius(8)
                            
                            Button(action: {
                                print("Secret action")
                            }) {
                                Text("Execute Secret Action")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.20")
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.orange)
                                    .foregroundColor(.white)
                                    .cornerRadius(8)
                            }
                                .userpilotTarget("sample.RedactAndIgnoreTestView.button.3")
                        }
                        .userpilotIgnoreInteractions(true)
                        
                        Text("☝️ Text is redacted AND interactions are not tracked")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.21")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                .padding(.horizontal)
                
                // MARK: - Example 6: Comparison - Normal vs Redacted
                GroupBox("Example 6: Comparison") {
                    HStack(spacing: 15) {
                        // Normal tracking
                        VStack {
                            Text("Normal")
                                .userpilotTarget("sample.RedactAndIgnoreTestView.text.22")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            VStack(spacing: 8) {
                                Image(systemName: "eye")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.image.6")
                                    .font(.title)
                                    .foregroundColor(.green)
                                
                                Text("$999.99")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.23")
                                    .font(.headline)
                                    .foregroundColor(.green)
                                
                                Text("Tracked ✓")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.24")
                                    .font(.caption2)
                            }
                            .padding()
                            .background(Color.green.opacity(0.1))
                            .cornerRadius(8)
                        }
                        
                        // Redacted tracking
                        VStack {
                            Text("Redacted")
                                .userpilotTarget("sample.RedactAndIgnoreTestView.text.25")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            VStack(spacing: 8) {
                                Image(systemName: "eye.slash")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.image.7")
                                    .font(.title)
                                    .foregroundColor(.orange)
                                
                                Text("$999.99")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.26")
                                    .font(.headline)
                                    .foregroundColor(.orange)
                                    .userpilotRedactText(true)
                                
                                Text("Shows ****")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.27")
                                    .font(.caption2)
                            }
                            .padding()
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(8)
                        }
                        
                        // Ignored interactions
                        VStack {
                            Text("Ignored")
                                .userpilotTarget("sample.RedactAndIgnoreTestView.text.28")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            VStack(spacing: 8) {
                                Image(systemName: "hand.raised.slash")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.image.8")
                                    .font(.title)
                                    .foregroundColor(.red)
                                
                                Button(action: {}) {
                                    Text("Click Me")
                                        .userpilotTarget("sample.RedactAndIgnoreTestView.text.29")
                                        .font(.caption)
                                }
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.button.4")
                                .userpilotIgnoreInteractions(true)
                                
                                Text("Not tracked")
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.text.30")
                                    .font(.caption2)
                            }
                            .padding()
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(8)
                        }
                    }
                }
                .padding(.horizontal)
                
                // MARK: - Example 7: Redact in List with Ignore
                GroupBox("Example 7: List with Mixed Behavior") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Some items redacted, some ignored:")
                            .userpilotTarget("sample.RedactAndIgnoreTestView.text.31")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        List {
                            Section("Sensitive Data (Redacted)") {
                                HStack {
                                    Text("SSN:")
                                        .userpilotTarget("sample.RedactAndIgnoreTestView.text.32")
                                    Spacer()
                                    Text("***-**-1234")
                                        .userpilotTarget("sample.RedactAndIgnoreTestView.text.33")
                                        .userpilotRedactText(true)
                                }
                                
                                HStack {
                                    Text("Card:")
                                        .userpilotTarget("sample.RedactAndIgnoreTestView.text.34")
                                    Spacer()
                                    Text("**** **** **** 5678")
                                        .userpilotTarget("sample.RedactAndIgnoreTestView.text.35")
                                        .userpilotRedactText(true)
                                }
                            }
                            
                            Section("Debug Tools (Ignored)") {
                                Button("Clear Cache") {}
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.button.5")
                                    .userpilotIgnoreInteractions(true)
                                
                                Button("Export Data") {}
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.button.6")
                                    .userpilotIgnoreInteractions(true)
                            }
                            
                            Section("Normal Tracking") {
                                Button("Send Feedback") {}
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.button.7")
                                Button("Rate App") {}
                                    .userpilotTarget("sample.RedactAndIgnoreTestView.button.8")
                            }
                        }
                        .frame(height: 400)
                        .listStyle(.insetGrouped)
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle("Redact & Ignore")
        .alert("Debug Action", isPresented: $showAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("This alert was triggered by an ignored button!")
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        RedactAndIgnoreTestView()
    }
}
