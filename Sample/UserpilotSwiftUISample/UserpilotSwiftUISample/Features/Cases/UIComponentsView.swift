//
//  UIComponentsView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 17/03/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Provides sample controls for checking automatic interaction capture and privacy settings.
//

import SwiftUI
import Userpilot

// MARK: - UI Components Class

class ComponentsShowcase {
    struct ComponentScreen<Content: View>: View {
        let targetID: String
        let title: String
        /// One-line note on the UIKit control these SwiftUI views wrap. These
        /// are captured by the SDK's existing UIKit autocapture path — not the
        /// SwiftUI title resolver.
        var subtitle: String?
        @ViewBuilder let content: Content

        var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .userpilotTarget(targetID + ".text.1")
                            .font(.title2.weight(.bold))
                        if let subtitle {
                            Text(subtitle)
                                .userpilotTarget(targetID + ".text.2")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .padding(.bottom, 24)
            }
        }
    }

    struct ComponentSection<Content: View>: View {
        let targetID: String
        let title: String
        @ViewBuilder let content: Content

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .userpilotTarget(targetID + ".text.3")
                    .font(.headline)

                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    // MARK: - Toggle Components

    struct ToggleComponentsView: View {
        @State private var isOn = false
        @State private var isOn2 = true

        var body: some View {
            ComponentScreen(targetID: "sample.ComponentScreen.1", title: "Toggle Components",
                       subtitle: "SwiftUI Toggle → UISwitch under the hood. Captured by the SDK's UIKit path.") {
                // ✅ Basic Toggle - Tracked automatically
                ComponentSection(targetID: "sample.ComponentSection.1", title: "Basic Toggle") {
                    Toggle("Enable Feature", isOn: $isOn)
                        .userpilotTarget("sample.UIComponentsView.toggle.1")
                .accessibilityLabel("Test Label")
                }

                // ✅ Toggle with custom style
                ComponentSection(targetID: "sample.ComponentSection.2", title: "Toggle with Switch Style") {
                    Toggle("Notifications", isOn: $isOn2)
                        .userpilotTarget("sample.UIComponentsView.toggle.2")
                        .toggleStyle(.switch)
                }

                // ✅ Toggle group without nesting List inside ScrollView
                ComponentSection(targetID: "sample.ComponentSection.3", title: "Toggle Group") {
                    VStack(spacing: 12) {
                        Toggle("Enable Feature", isOn: $isOn)
                            .userpilotTarget("sample.UIComponentsView.toggle.3")
                        Toggle("Notifications", isOn: $isOn2)
                            .userpilotTarget("sample.UIComponentsView.toggle.4")
                        Toggle("Airplane Mode", isOn: .constant(false))
                            .userpilotTarget("sample.UIComponentsView.toggle.5")
                    }
                }
            }        }
    }

    // MARK: - Segment Control Components

    struct SegmentComponentsView: View {
        @State private var selectedSegment = 0
        @State private var selectedColor = "Red"
        @State private var selectedSize = "Medium"

        let segments = ["First", "Second", "Third"]
        let colors = ["Red", "Green", "Blue"]
        let sizes = ["Small", "Medium", "Large"]

        var body: some View {
            ComponentScreen(targetID: "sample.ComponentScreen.2", title: "Segment Control Components",
                       subtitle: "SwiftUI Picker(.segmented) → UISegmentedControl. Captured by the SDK's UIKit path.") {
                // ✅ Basic Picker with SegmentedPickerStyle - Tracked automatically
                ComponentSection(targetID: "sample.ComponentSection.4", title: "Basic Segmented Control") {
                    Picker("Options", selection: $selectedSegment) {
                        ForEach(0..<segments.count, id: \.self) { index in
                            Text(segments[index])
                                .userpilotTarget("sample.UIComponentsView.text.4.\(index)")
                .tag(index)
                        }
                    }
                        .userpilotTarget("sample.UIComponentsView.picker.1")
                    .pickerStyle(.segmented)
                }

                // ✅ Segmented Picker with Strings
                ComponentSection(targetID: "sample.ComponentSection.5", title: "Color Selection") {
                    Picker("Color", selection: $selectedColor) {
                        ForEach(colors, id: \.self) { color in
                            Text(color)
                                .userpilotTarget("sample.UIComponentsView.text.5.\(color)")
                .tag(color)
                        }
                    }
                        .userpilotTarget("sample.UIComponentsView.picker.2")
                    .pickerStyle(.segmented)
                }

                // ✅ Multiple segmented controls
                ComponentSection(targetID: "sample.ComponentSection.6", title: "Size Selection") {
                    Picker("Size", selection: $selectedSize) {
                        ForEach(sizes, id: \.self) { size in
                            Text(size)
                                .userpilotTarget("sample.UIComponentsView.text.6.\(size)")
                .tag(size)
                        }
                    }
                        .userpilotTarget("sample.UIComponentsView.picker.3")
                    .pickerStyle(.segmented)
                }

                Text("Selected: \(selectedColor) - \(selectedSize)")
                    .userpilotTarget("sample.UIComponentsView.text.7")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }        }
    }

    // MARK: - Picker Components

    struct PickerComponentsView: View {
        @State private var selectedFruit = "Apple"
        @State private var selectedWheelPicker = "Option 1"
        @State private var selectedMenuPicker = "Choose"

        let fruits = ["Apple", "Banana", "Orange", "Grape", "Pineapple"]
        let wheelOptions = ["Option 1", "Option 2", "Option 3", "Option 4", "Option 5"]
        let menuOptions = ["Choose", "Item A", "Item B", "Item C"]

        var body: some View {
            ComponentScreen(targetID: "sample.ComponentScreen.3", title: "Picker Components",
                       subtitle: "SwiftUI Picker → UIPickerView / menu. Captured by the SDK's UIKit path.") {
                // ✅ Menu Picker Style - Tracked automatically
                ComponentSection(targetID: "sample.ComponentSection.7", title: "Menu Picker") {
                    Picker("Select", selection: $selectedMenuPicker) {
                        ForEach(menuOptions, id: \.self) { option in
                            Text(option)
                                .userpilotTarget("sample.UIComponentsView.text.8.\(option)")
                .tag(option)
                        }
                    }
                        .userpilotTarget("sample.UIComponentsView.picker.4")
                    .pickerStyle(.menu)
                }

                // ✅ Wheel Picker Style - Tracked automatically
                ComponentSection(targetID: "sample.ComponentSection.8", title: "Wheel Picker") {
                    Picker("Fruits", selection: $selectedFruit) {
                        ForEach(fruits, id: \.self) { fruit in
                            Text(fruit)
                                .userpilotTarget("sample.UIComponentsView.text.9.\(fruit)")
                .tag(fruit)
                        }
                    }
                        .userpilotTarget("sample.UIComponentsView.picker.5")
                    .pickerStyle(.wheel)
                    .frame(height: 150)
                }

                // ✅ Inline Picker Style
                ComponentSection(targetID: "sample.ComponentSection.9", title: "Inline Picker") {
                    Picker("Options", selection: $selectedWheelPicker) {
                        ForEach(wheelOptions, id: \.self) { option in
                            Text(option)
                                .userpilotTarget("sample.UIComponentsView.text.10.\(option)")
                .tag(option)
                        }
                    }
                        .userpilotTarget("sample.UIComponentsView.picker.6")
                    .pickerStyle(.inline)
                }

                Text("Selected Fruit: \(selectedFruit)")
                    .userpilotTarget("sample.UIComponentsView.text.11")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }        }
    }

    // MARK: - Slider Components

    struct SliderComponentsView: View {
        @State private var sliderValue = 50.0
        @State private var rangeSliderLowerValue: Double = 0
        @State private var rangeSliderUpperValue: Double = 100
        @State private var stepSliderValue = 5.0

        var body: some View {
            ComponentScreen(targetID: "sample.ComponentScreen.4", title: "Slider Components",
                       subtitle: "SwiftUI Slider → UISlider. Captured by the SDK's UIKit path.") {
                // ✅ Basic Slider - Tracked automatically via onChange
                ComponentSection(targetID: "sample.ComponentSection.10", title: "Basic Slider: \(Int(sliderValue))") {
                    Slider(value: $sliderValue, in: 0...100)
                        .userpilotTarget("sample.UIComponentsView.slider.1")
                }

                // ✅ Slider with range
                ComponentSection(targetID: "sample.ComponentSection.11", title: "Range Slider: \(Int(rangeSliderLowerValue)) - \(Int(rangeSliderUpperValue))") {
                    HStack {
                        Text("Min")
                            .userpilotTarget("sample.UIComponentsView.text.12")
                        Slider(value: $rangeSliderLowerValue, in: 0...rangeSliderUpperValue)
                            .userpilotTarget("sample.UIComponentsView.slider.2")
                        Text("\(Int(rangeSliderLowerValue))")
                            .userpilotTarget("sample.UIComponentsView.text.13")
                            .monospacedDigit()
                    }

                    HStack {
                        Text("Max")
                            .userpilotTarget("sample.UIComponentsView.text.14")
                        Slider(value: $rangeSliderUpperValue, in: rangeSliderLowerValue...100)
                            .userpilotTarget("sample.UIComponentsView.slider.3")
                        Text("\(Int(rangeSliderUpperValue))")
                            .userpilotTarget("sample.UIComponentsView.text.15")
                            .monospacedDigit()
                    }
                }

                // ✅ Slider with step
                ComponentSection(targetID: "sample.ComponentSection.12", title: "Step Slider: \(Int(stepSliderValue))") {
                    Slider(value: $stepSliderValue, in: 0...10, step: 1)
                        .userpilotTarget("sample.UIComponentsView.slider.4")
                }

                // ✅ Slider with custom styling
                ComponentSection(targetID: "sample.ComponentSection.13", title: "Custom Styled Slider") {
                    Slider(value: $sliderValue, in: 0...100) {
                        Text("Volume")
                            .userpilotTarget("sample.UIComponentsView.text.16")
                    } minimumValueLabel: {
                        Image(systemName: "speaker.fill")
                            .userpilotTarget("sample.UIComponentsView.image.1")
                    } maximumValueLabel: {
                        Image(systemName: "speaker.wave.3.fill")
                            .userpilotTarget("sample.UIComponentsView.image.2")
                    }
                    .userpilotTarget("sample.UIComponentsView.slider.5")
                    .tint(.blue)
                }
            }        }
    }

    // MARK: - Stepper Components

    struct StepperComponentsView: View {
        @State private var stepperValue = 0
        @State private var quantity = 1
        @State private var price = 9.99

        var body: some View {
            ComponentScreen(targetID: "sample.ComponentScreen.5", title: "Stepper Components",
                       subtitle: "SwiftUI Stepper → UIStepper. Captured by the SDK's UIKit path.") {
                // ✅ Basic Stepper - Tracked automatically
                ComponentSection(targetID: "sample.ComponentSection.14", title: "Basic Stepper: \(stepperValue)") {
                    Stepper("Value: \(stepperValue)", value: $stepperValue, in: 0...10)
                        .userpilotTarget("sample.UIComponentsView.stepper.1")
                }

                // ✅ Stepper with custom increment
                ComponentSection(targetID: "sample.ComponentSection.15", title: "Quantity: \(quantity)") {
                    Stepper("Quantity", value: $quantity, in: 1...99, step: 1)
                        .userpilotTarget("sample.UIComponentsView.stepper.2")
                }

                // ✅ Stepper with decimal values
                ComponentSection(targetID: "sample.ComponentSection.16", title: "Price: $\(String(format: "%.2f", price))") {
                    Stepper("Price", value: $price, in: 0...100, step: 0.50)
                        .userpilotTarget("sample.UIComponentsView.stepper.3")
                }

                // ✅ Stepper in HStack
                ComponentSection(targetID: "sample.ComponentSection.17", title: "Stepper in HStack") {
                    HStack {
                        Text("Items:")
                            .userpilotTarget("sample.UIComponentsView.text.17")
                        Spacer()
                        Stepper("", value: $quantity, in: 0...10)
                            .userpilotTarget("sample.UIComponentsView.stepper.4")
                        Text("\(quantity)")
                            .userpilotTarget("sample.UIComponentsView.text.18")
                    }
                }
            }        }
    }

    // MARK: - Progress Components

    struct ProgressComponentsView: View {
        @State private var progress = 0.5
        @State private var isAnimating = false

        private let progressSteps: [Double] = [0.0, 0.25, 0.5, 0.75, 1.0]

        var body: some View {
            ComponentScreen(targetID: "sample.ComponentScreen.6", title: "Progress Components",
                       subtitle: "SwiftUI ProgressView → UIProgressView/UIActivityIndicator (display-only).") {
                // ✅ Progress View - Linear
                ComponentSection(targetID: "sample.ComponentSection.18", title: "Linear Progress") {
                    ProgressView(value: progress) {
                        Text("Loading...")
                            .userpilotTarget("sample.UIComponentsView.text.19")
                    }
                        .userpilotTarget("sample.UIComponentsView.progressview.1")
                }

                // ✅ Progress View - Circular
                ComponentSection(targetID: "sample.ComponentSection.19", title: "Circular Progress") {
                    ProgressView("Downloading...")
                        .userpilotTarget("sample.UIComponentsView.progressview.2")
                        .progressViewStyle(.circular)
                }

                // ✅ Indeterminate Progress View
                ComponentSection(targetID: "sample.ComponentSection.20", title: "Indeterminate Progress") {
                    if isAnimating {
                        ProgressView()
                            .userpilotTarget("sample.UIComponentsView.progressview.3")
                            .progressViewStyle(.circular)
                            .scaleEffect(1.5)
                            .frame(maxWidth: .infinity, alignment: .center)
                    } else {
                        Text("Tap to start animation")
                            .userpilotTarget("sample.UIComponentsView.text.20")
                            .foregroundColor(.secondary)
                    }
                }

                // ✅ Custom Progress with controls
                ComponentSection(targetID: "sample.ComponentSection.21", title: "Custom Progress: \(Int(progress * 100))%") {
                    ProgressView(value: progress, total: 1.0)
                        .userpilotTarget("sample.UIComponentsView.progressview.4")
                        .progressViewStyle(.linear)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], spacing: 8) {
                        ForEach(progressSteps, id: \.self) { step in
                            Button("\(Int(step * 100))%") {
                                progress = step
                            }
                                .userpilotTarget("sample.UIComponentsView.button.1.\(step)")
                        }
                    }
                    .buttonStyle(.bordered)

                    Button(isAnimating ? "Stop Animation" : "Start Animation") {
                        isAnimating.toggle()
                    }
                        .userpilotTarget("sample.UIComponentsView.button.2")
                    .buttonStyle(.borderedProminent)
                }
            }        }
    }

    // MARK: - Combined Components View

    struct CombinedUIComponentsView: View {
        var body: some View {
            TabView {
                ToggleComponentsView()
                    .tabItem {
                        Label("Toggles", systemImage: "switch.2")
                            .userpilotTarget("sample.UIComponentsView.label.1")
                    }

                SegmentComponentsView()
                    .tabItem {
                        Label("Segments", systemImage: "rectangle.split.3x1")
                            .userpilotTarget("sample.UIComponentsView.label.2")
                    }

                PickerComponentsView()
                    .tabItem {
                        Label("Pickers", systemImage: "list.bullet")
                            .userpilotTarget("sample.UIComponentsView.label.3")
                    }

                SliderComponentsView()
                    .tabItem {
                        Label("Sliders", systemImage: "slider.horizontal.3")
                            .userpilotTarget("sample.UIComponentsView.label.4")
                    }

                StepperComponentsView()
                    .tabItem {
                        Label("Steppers", systemImage: "plusminus")
                            .userpilotTarget("sample.UIComponentsView.label.5")
                    }

                ProgressComponentsView()
                    .tabItem {
                        Label("Progress", systemImage: "progress.indicator")
                            .userpilotTarget("sample.UIComponentsView.label.6")
                    }
            }
            .navigationTitle("UI Components")
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ComponentsShowcase.CombinedUIComponentsView()
    }
}
