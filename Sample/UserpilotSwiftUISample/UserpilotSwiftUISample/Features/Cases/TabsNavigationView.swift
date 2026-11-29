//
//  TabsNavigationView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 08/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Tabs & navigation flow. Validates that the SDK captures:
//    - tab-bar selection (tab title) when switching tabs,
//    - screen transitions across NavigationStack pushes,
//    - button / NavigationLink / list-row taps inside tabs,
//    - sheets, alerts and confirmation dialogs.
//
//  (Merged from the former tab samples into a single screen.)
//

import SwiftUI
import Userpilot

struct TabsNavigationView: View {
    var body: some View {
        TabView {
            TabHomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }

            TabBrowseView()
                .tabItem { Label("Browse", systemImage: "list.bullet") }

            TabSettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
    }
}

// MARK: - Home tab (buttons, sheet, alert, confirmation)

private struct TabHomeView: View {
    @State private var showSheet = false
    @State private var showAlert = false
    @State private var showConfirmation = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text("Switch tabs and push screens — each transition is captured automatically.")
                        .userpilotTarget("sample.TabsNavigationView.text.1")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top)

                    Button("Show Sheet") { showSheet = true }
                        .userpilotTarget("sample.TabsNavigationView.button.1")
                        .buttonStyle(.borderedProminent)

                    NavigationLink("Go to Detail") { TabDetailView() }
                        .userpilotTarget("sample.TabsNavigationView.navigationlink.1")
                        .buttonStyle(.bordered)

                    Button("Show Alert") { showAlert = true }
                        .userpilotTarget("sample.TabsNavigationView.button.2")
                        .buttonStyle(.bordered)

                    Button("Show Confirmation") { showConfirmation = true }
                        .userpilotTarget("sample.TabsNavigationView.button.3")
                        .buttonStyle(.bordered)
                }
                .padding()
            }
            .navigationTitle("Home")
            .sheet(isPresented: $showSheet) { TabSheetView(isPresented: $showSheet) }
            .alert("Alert Title", isPresented: $showAlert) {
                Button("OK") { }
                Button("Cancel", role: .cancel) { }
            }
            .confirmationDialog("Choose Option", isPresented: $showConfirmation) {
                Button("Option 1") { }
                Button("Option 2") { }
                Button("Cancel", role: .cancel) { }
            }
        }
    }
}

private struct TabDetailView: View {
    var body: some View {
        VStack(spacing: 16) {
            Text("Detail Screen")
                .userpilotTarget("sample.TabsNavigationView.text.2")
                .font(.title)
            NavigationLink("Go Deeper") {
                Text("Third Level")
                    .userpilotTarget("sample.TabsNavigationView.text.3")
                .navigationTitle("Third Level")
            }
                .userpilotTarget("sample.TabsNavigationView.navigationlink.2")
            .buttonStyle(.bordered)
        }
        .navigationTitle("Detail")
    }
}

private struct TabSheetView: View {
    @Binding var isPresented: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Sheet Content")
                    .userpilotTarget("sample.TabsNavigationView.text.4")
                .font(.title)
                Button("Dismiss") { isPresented = false }
                    .userpilotTarget("sample.TabsNavigationView.button.9")
                    .buttonStyle(.borderedProminent)
            }
            .navigationTitle("Sheet")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { isPresented = false }
                        .userpilotTarget("sample.TabsNavigationView.button.10")
                }
            }
        }
    }
}

// MARK: - Browse tab (list with buttons + navigation links)

private struct TabBrowseView: View {
    private let items = (1...8).map { "Item \($0)" }

    var body: some View {
        NavigationStack {
            List {
                Section("Buttons") {
                    ForEach(items.prefix(4), id: \.self) { name in
                        Button {
                            // captured: target_text == name
                        } label: {
                            HStack {
                                Text(name)
                                    .userpilotTarget("sample.TabsNavigationView.text.5.\(name)")
                                Spacer()
                                Image(systemName: "cart")
                                    .userpilotTarget("sample.TabsNavigationView.image.1.\(name)")
                            }
                        }
                            .userpilotTarget("sample.TabsNavigationView.button.11.\(name)")
                    }
                }

                Section("Navigation links") {
                    ForEach(items.suffix(4), id: \.self) { name in
                        NavigationLink(name) {
                            Text(name)
                                .userpilotTarget("sample.TabsNavigationView.text.6.\(name)").font(.largeTitle)
                .navigationTitle(name)
                        }
                            .userpilotTarget("sample.TabsNavigationView.navigationlink.3.\(name)")
                    }
                }
            }
            .navigationTitle("Browse")
        }
    }
}

// MARK: - Settings tab (nested navigation)

private struct TabSettingsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Account") {
                    NavigationLink("Edit Profile") { settingsDetail("Edit Profile") }
                        .userpilotTarget("sample.TabsNavigationView.navigationlink.4")
                    NavigationLink("Change Password") { settingsDetail("Change Password") }
                        .userpilotTarget("sample.TabsNavigationView.navigationlink.5")
                }
                Section("Preferences") {
                    NavigationLink("Notifications") { settingsDetail("Notifications") }
                        .userpilotTarget("sample.TabsNavigationView.navigationlink.6")
                    NavigationLink("Privacy") { settingsDetail("Privacy") }
                        .userpilotTarget("sample.TabsNavigationView.navigationlink.7")
                }
                Section("About") {
                    NavigationLink("Help") { settingsDetail("Help") }
                        .userpilotTarget("sample.TabsNavigationView.navigationlink.8")
                    NavigationLink("Terms of Service") { settingsDetail("Terms of Service") }
                        .userpilotTarget("sample.TabsNavigationView.navigationlink.9")
                }
            }
            .navigationTitle("Settings")
        }
    }

    private func settingsDetail(_ title: String) -> some View {
        VStack(spacing: 12) {
            Text(title)
                .userpilotTarget("sample.TabsNavigationView.text.7.\(title)")
                .font(.title)
            Text("Each push is captured as a screen transition; the tab title rides along.")
                .userpilotTarget("sample.TabsNavigationView.text.8.\(title)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .navigationTitle(title)
    }
}

// MARK: - Preview

#Preview {
    TabsNavigationView()
}
