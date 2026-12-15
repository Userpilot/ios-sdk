//
//  SlideOutDialogViewController.swift
//  Userpilot SDK
//
//  Created by Userpilot on 20/10/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  A view controller that presents a dialog with a slide-out container view.
//  It is designed to display content related to the user experience and allows for
//  dynamic updates via a provided view model.
//

import Foundation
import UIKit

internal final class SlideOutDialogViewController: DialogViewController {

    // MARK: - UI Elements
    /// Container view that holds the slide-out content
    internal lazy var slideOutContainerView: SlideOutContainerView = {
        let slideOutContainerView = SlideOutContainerView()
        slideOutContainerView.translatesAutoresizingMaskIntoConstraints = false
        return slideOutContainerView
    }()

    // MARK: - Properties

    /// View model managing the carousel experience state and actions
    internal let experienceViewModel: ExperienceViewModel

    /// Set by the first close of any kind; only that close may report the step, and taps during the dismiss
    /// animation do nothing.
    private var isClosing = false

    // MARK: - Initializers

    /// Initializes the view controller with the given view model.
    /// - Parameter experienceViewModel: The view model to bind with the dialog.
    init(experienceViewModel: ExperienceViewModel) {
        self.experienceViewModel = experienceViewModel
        super.init(nibName: nil, bundle: nil)
    }

    /// Required initializer with a coder, not implemented for programmatic instantiation.
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        bindViewModel()
        setContent(content: slideOutContainerView)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        experienceViewModel.onExperienceSeen()
    }

    /// Handle screen rotation
    override func viewWillTransition(
        to size: CGSize,
        with coordinator: UIViewControllerTransitionCoordinator
    ) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: { [weak self] _ in
            guard let self else { return }
            self.slideOutContainerView.resetContentHeight(size)
            self.resetWidth(size)
        }, completion: nil)
    }
}

// MARK: - View Model Binding
extension SlideOutDialogViewController {

    /// Binds the view model data to the view.
    func bindViewModel() {
        // Bind data from the view model and update the view accordingly.
        experienceViewModel.bindData = { [weak self] canBindData in
            guard
                let self = self,
                canBindData,
                let slideOutContent = self.experienceViewModel.slideOutContent
            else {
                self?.dismissDialog {
                    self?.experienceViewModel.onExperienceDismissalCompleted()
                }
                return
            }
            self.setupGeneralStyle()
            self.slideOutContainerView.bindStep(
                slideOutContent,
                withTheme: self.experienceViewModel.slideOutTheme,
                andSlideOutContainerViewDelegate: self,
                andImageLoader: self.experienceViewModel.imageLoader,
                withLocal: experienceViewModel.isRTL)
            if self.experienceViewModel.isFlowSegment {
                self.slideOutContainerView.bindStepsProgress(
                    stepsCount: self.experienceViewModel.progressStepsCount,
                    stepIndex: self.experienceViewModel.progressStepIndex(self.experienceViewModel.currentStep),
                    theme: self.experienceViewModel.slideOutTheme,
                    isRTL: self.experienceViewModel.isRTL
                )
            }
        }

        // Trigger any initial actions or setup needed when the view model starts.
        experienceViewModel.onStart()
    }

    /// Sets up the general style for the dialog, including background color.
    func setupGeneralStyle() {
        // Set the background color for the view based on the theme.
        setBackgroundColor(experienceViewModel.slideOutTheme)
    }
}

// MARK: - SlideOutContainerViewDelegate
extension SlideOutDialogViewController: SlideOutContainerViewDelegate, FlowLinkClickReporting {

    func reportLinkClick(_ link: FlowLinkCTA) {
        guard !isClosing else { return }
        experienceViewModel.reportCTAClick(.link(link))
    }

    /// Reports the dismissal at the tap, before the dismiss animation; later taps do nothing.
    func onClose() {
        guard !isClosing else { return }
        isClosing = true
        experienceViewModel.reportCTAClick(.dismiss)
        experienceViewModel.onDismissStep()
        dismissDialog { [weak self] in
            self?.experienceViewModel.onExperienceDismissalCompleted()
        }
    }

    /// Reports the button's outcome at the tap, before the dismiss animation; later taps do nothing.
    /// - Parameter action: The action triggered by the button.
    func onAction(_ action: ButtonAction?) {
        guard let action, !isClosing else { return }
        isClosing = true
        experienceViewModel.reportCTAClick(.button)
        experienceViewModel.onExperienceCompleted(action)
        dismissDialog { [weak self] in
            self?.experienceViewModel.onExperienceDismissalCompleted()
        }
    }
}

// MARK: - UPExperienceDelegate

extension SlideOutDialogViewController: UPExperienceDelegate {
    /// The host app's close (`manualClose`) reports like the close button, or nothing when a tap already closed
    /// the dialog. An SDK-driven close sends no event and fires no host callback, and taps during its dismissal
    /// report nothing.
    func triggerCloseExperience(
        manualClose: Bool,
        completion: (() -> Void)?
    ) {
        if manualClose, !isClosing {
            experienceViewModel.onDismissStep()
        }
        isClosing = true
        dismissDialog { [weak self] in
            if let completion {
                completion()
            } else {
                self?.experienceViewModel.onExperienceDismissalCompleted()
            }
        }
    }
}
