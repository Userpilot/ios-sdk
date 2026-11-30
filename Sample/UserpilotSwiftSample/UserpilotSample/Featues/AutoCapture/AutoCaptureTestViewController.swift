//
//  AutoCaptureTestViewController.swift
//  UserpilotSample
//
//  Created by Userpilot on 17/02/2026.
//
//  [Brief Description]
//  Test screen for all UIKit auto-capture interaction types
//

import UIKit
import Userpilot

// swiftlint:disable all

class AutoCaptureTestViewController: UIViewController {

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        view.assignSampleTargetIdentifiers(prefix: "sample.\(String(describing: type(of: self)))")
    }


    // MARK: - UI Components

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let stackView = UIStackView()

    // Controls
    private let switchControl = UISwitch()
    private let slider = UISlider()
    private let segmentedControl = UISegmentedControl(items: ["First", "Second", "Third"])
    private let stepper = UIStepper()
    private let datePicker = UIDatePicker()
    private let pageControl = UIPageControl()
    private let textField = UITextField()
    private let textView = UITextView()

    // Buttons
    private let normalButton = UIButton(type: .system)
    private let menuButton = UIButton(type: .system)
    private let gestureTestView = UIView()

    // Labels for displaying values
    private let stepperValueLabel = UILabel()

    // How many times the mixed button's UIAction handler ran
    private var mixedUIActionRuns = 0

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Controls test"
        view.backgroundColor = SampleAppearance.screenBackground
        setupUI()
    }

    open override var userpilotScreenName: String? {
        "Main Signup Flow"
    }
    
    override var userpilotScreenTitle: String? {
        "Demo title"
    }

    // MARK: - Setup UI

    private func setupUI() {
        setupScrollView()
        setupStackView()
        addAllControls()
        setupKeyboardDismiss()
    }

    private func setupKeyboardDismiss() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    private func setupScrollView() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(scrollView)
        scrollView.addSubview(contentView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
        ])
    }

    private func setupStackView() {
        stackView.axis = .vertical
        stackView.spacing = 24
        stackView.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            stackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            stackView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20),
        ])
    }

    // swiftlint:disable:next function_body_length
    private func addAllControls() {
        // Header
        addSectionHeader("Test All Auto-Capture Interactions")

        // UIButton
        addSectionHeader("1. UIButton (tap)")
        normalButton.setTitle("Tap Me!", for: .normal)
        normalButton.addTarget(self, action: #selector(onNormalButtonTapped), for: .touchUpInside)
        normalButton.accessibilityLabel = "Test accessibilityLabel"
        normalButton.accessibilityIdentifier = "testAccessibilityIdentifier"
        normalButton.applyLiquidGlassStyle(.prominent, title: "Tap Me!")
        normalButton.heightAnchor.constraint(equalToConstant: SampleAppearance.buttonHeight).isActive = true
        stackView.addArrangedSubview(normalButton)

        addActionButtonSection()

        // UISwitch
        addSectionHeader("2. UISwitch (switch_changed)")
        let switchContainer = createLabeledControl(label: "Enable Feature", control: switchControl)
        switchControl.addTarget(self, action: #selector(onSwitchChanged), for: .valueChanged)
        stackView.addArrangedSubview(switchContainer)

        // UISlider
        addSectionHeader("3. UISlider (slider_changed)")
        addLabel("Volume: 50%")
        slider.minimumValue = 0
        slider.maximumValue = 100
        slider.value = 50
        slider.addTarget(self, action: #selector(onSliderChanged), for: .valueChanged)
        stackView.addArrangedSubview(slider)

        // UISegmentedControl
        addSectionHeader("4. UISegmentedControl (segment_changed)")
        segmentedControl.selectedSegmentIndex = 0
        segmentedControl.addTarget(self, action: #selector(onSegmentChanged), for: .valueChanged)
        stackView.addArrangedSubview(segmentedControl)

        // UIStepper
        addSectionHeader("5. UIStepper (stepper_changed)")
        // swiftlint:disable:next line_length
        let stepperContainer = createLabeledControl(
            label: "Quantity: ", control: stepper, valueLabel: stepperValueLabel)
        stepper.value = 1
        stepper.minimumValue = 0
        stepper.maximumValue = 10
        stepper.addTarget(self, action: #selector(onStepperChanged), for: .valueChanged)
        stepperValueLabel.text = "1"
        stackView.addArrangedSubview(stepperContainer)

        // UIDatePicker
        addSectionHeader("6. UIDatePicker (date_picker_changed)")
        datePicker.datePickerMode = .date
        datePicker.preferredDatePickerStyle = .compact
        datePicker.addTarget(self, action: #selector(onDatePickerChanged), for: .valueChanged)
        stackView.addArrangedSubview(datePicker)

        // UIPageControl
        addSectionHeader("7. UIPageControl (page_control_changed)")
        pageControl.numberOfPages = 5
        pageControl.currentPage = 0
        pageControl.addTarget(self, action: #selector(onPageControlChanged), for: .valueChanged)
        stackView.addArrangedSubview(pageControl)

        // UITextField
        addSectionHeader("8. UITextField (text_field_end_editing)")
        textField.placeholder = "Enter your name"
        textField.borderStyle = .roundedRect
        textField.heightAnchor.constraint(equalToConstant: 44).isActive = true
        stackView.addArrangedSubview(textField)

        // UITextView
        addSectionHeader("9. UITextView (text_view_end_editing)")
        textView.text = "Edit this text..."
        textView.layer.borderWidth = 1
        textView.layer.borderColor = UIColor.systemGray4.cgColor
        textView.layer.cornerRadius = 8
        textView.heightAnchor.constraint(equalToConstant: 100).isActive = true
        textView.font = .systemFont(ofSize: 16)
        stackView.addArrangedSubview(textView)

        // UIMenu Button
        addSectionHeader("10. UIMenu (menu item tap)")
        setupMenuButton()
        stackView.addArrangedSubview(menuButton)

        // GestureRecognizer Demo (UIApplication.sendAction -> captureGestureAction)
        addSectionHeader("11. Gesture Recognizers (tap / long press)")
        addLabel("Tap or long-press this view to test captureGestureAction.")
        setupGestureTestView()
        stackView.addArrangedSubview(gestureTestView)
    }

    private func setupGestureTestView() {
        gestureTestView.backgroundColor = .systemMint
        gestureTestView.layer.cornerRadius = 10
        gestureTestView.heightAnchor.constraint(equalToConstant: 80).isActive = true

        let label = UILabel()
        label.text = "Gesture Target View\n(Tap / Long Press)"
        label.numberOfLines = 2
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.translatesAutoresizingMaskIntoConstraints = false

        gestureTestView.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: gestureTestView.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: gestureTestView.centerYAnchor)
        ])

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(onGestureTap(_:)))
        let longPressGesture = UILongPressGestureRecognizer(
            target: self,
            action: #selector(onGestureLongPress(_:))
        )
        gestureTestView.addGestureRecognizer(tapGesture)
        gestureTestView.addGestureRecognizer(longPressGesture)
        gestureTestView.isUserInteractionEnabled = true
    }

    /// These buttons dispatch closure actions, which UIKit does not route through selector target–action.
    /// The mixed button has both a UIAction and a selector target, so one tap reaches both capture hooks.
    private func addActionButtonSection() {
        guard #available(iOS 14.0, *) else { return }
        addSectionHeader("UIButton · UIAction")
        addLabel("Tap each button. Expected: one button tap autocapture event with its title and identifier. "
            + "The mixed button's event also has target_action \"onMixedButtonTapped\".")

        let actionButton = UIButton(type: .system)
        actionButton.applyLiquidGlassStyle(.prominent, title: "UIAction · addAction")
        actionButton.accessibilityIdentifier = "autocapture_direct_action_button"
        actionButton.addAction(UIAction { [weak self] _ in
            self?.showAlert("UIAction", "addAction handler executed. Check the autocapture event.")
        }, for: .touchUpInside)

        let primaryAction = UIAction(title: "UIAction · primaryAction") { [weak self] _ in
            self?.showAlert("UIAction", "primaryAction handler executed. Check the autocapture event.")
        }
        let primaryButton = UIButton(type: .system, primaryAction: primaryAction)
        primaryButton.applyLiquidGlassStyle(.prominent, title: "UIAction · primaryAction")
        primaryButton.accessibilityIdentifier = "autocapture_primary_action_button"

        // UIAction added first, so UIKit runs it before the selector target.
        let mixedButton = UIButton(type: .system)
        mixedButton.applyLiquidGlassStyle(.prominent, title: "Mixed · UIAction + selector")
        mixedButton.accessibilityIdentifier = "autocapture_mixed_action_button"
        mixedButton.addAction(UIAction { [weak self] _ in
            self?.mixedUIActionRuns += 1
        }, for: .touchUpInside)
        mixedButton.addTarget(self, action: #selector(onMixedButtonTapped), for: .touchUpInside)

        for button in [actionButton, primaryButton, mixedButton] {
            button.heightAnchor.constraint(equalToConstant: SampleAppearance.buttonHeight).isActive = true
            stackView.addArrangedSubview(button)
        }
    }

    private func setupMenuButton() {
        menuButton.setTitle("Show Menu ▼", for: .normal)
        menuButton.applyLiquidGlassStyle(.prominent, title: "Show Menu ▼", tintColor: .systemPurple)
        menuButton.heightAnchor.constraint(equalToConstant: SampleAppearance.buttonHeight).isActive = true

        let menuItems = UIMenu(
            title: "Options",
            identifier: UIMenu.Identifier("autocapture_options_menu"),
            options: .displayInline,
            children: [
                UIAction(
                    title: "Option A",
                    identifier: UIAction.Identifier("optionA")
                ) { [weak self] _ in
                    self?.showAlert("Menu", "Option A selected – check autocapture event")
                },
                UIAction(
                    title: "Option B",
                    identifier: UIAction.Identifier("optionB")
                ) { [weak self] _ in
                    self?.showAlert("Menu", "Option B selected – check autocapture event")
                },
                UIAction(
                    title: "Option C",
                    identifier: UIAction.Identifier("optionC")
                ) { [weak self] _ in
                    self?.showAlert("Menu", "Option C selected – check autocapture event")
                }
            ]
        )
        menuButton.menu = menuItems
        menuButton.showsMenuAsPrimaryAction = true
    }

    // MARK: - Helper Methods

    private func addSectionHeader(_ text: String) {
        let label = UILabel()
        label.text = text
        label.font = .boldSystemFont(ofSize: 16)
        label.numberOfLines = 0
        stackView.addArrangedSubview(label)
    }

    private func addLabel(_ text: String) {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 14)
        label.textColor = .secondaryLabel
        stackView.addArrangedSubview(label)
    }

    private func createLabeledControl(
        label text: String, control: UIView, valueLabel: UILabel? = nil
    ) -> UIView {
        let container = UIView()
        let label = UILabel()
        label.text = text
        label.translatesAutoresizingMaskIntoConstraints = false
        control.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(label)
        container.addSubview(control)

        var constraints = [
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            control.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            control.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            container.heightAnchor.constraint(equalToConstant: 44)
        ]

        if let valueLabel = valueLabel {
            valueLabel.translatesAutoresizingMaskIntoConstraints = false
            valueLabel.font = .systemFont(ofSize: 14)
            container.addSubview(valueLabel)
            constraints.append(contentsOf: [
                valueLabel.leadingAnchor.constraint(equalTo: label.trailingAnchor, constant: 8),
                valueLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor)
            ])
        }

        NSLayoutConstraint.activate(constraints)
        return container
    }

    // MARK: - Actions

    @IBAction func onNormalButtonTapped(_ sender: UIButton) {
        showAlert("Button Tapped", "Normal button interaction captured")
    }

    @IBAction func onSwitchChanged(_ sender: UISwitch) {
        print("Switch value: \(sender.isOn)")
    }

    @IBAction func onSliderChanged(_ sender: UISlider) {
        print("Slider value: \(sender.value)")
    }

    @IBAction func onSegmentChanged(_ sender: UISegmentedControl) {
        print("Segment index: \(sender.selectedSegmentIndex)")
    }

    @IBAction func onStepperChanged(_ sender: UIStepper) {
        stepperValueLabel.text = "\(Int(sender.value))"
        print("Stepper value: \(sender.value)")
    }

    @IBAction func onDatePickerChanged(_ sender: UIDatePicker) {
        print("Date: \(sender.date)")
    }

    @IBAction func onPageControlChanged(_ sender: UIPageControl) {
        print("Page: \(sender.currentPage)")
    }

    @objc private func onMixedButtonTapped() {
        showAlert("UIAction + selector", "Both handlers executed (UIAction runs: \(mixedUIActionRuns)). "
            + "Expected: exactly one tap event, with target_action \"onMixedButtonTapped\".")
    }

    @objc private func onGestureTap(_ sender: UITapGestureRecognizer) {
        showAlert("Gesture Tap", "Tap gesture action fired")
    }

    @objc private func onGestureLongPress(_ sender: UILongPressGestureRecognizer) {
        guard sender.state == .began else { return }
        showAlert("Gesture Long Press", "Long press gesture action fired")
    }

    private func showAlert(_ title: String, _ message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
// swiftlint:enable all
