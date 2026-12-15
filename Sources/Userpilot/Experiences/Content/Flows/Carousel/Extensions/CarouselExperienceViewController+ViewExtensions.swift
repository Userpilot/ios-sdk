//
//  CarouselExperienceViewController+ViewExtensions.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/08/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  This extension provides methods to handle the setup and interactions for
//  the carousel experience, including configuring the view themes, managing
//  action button bindings, and handling step transitions. It defines helper
//  functions for updating the step progress view and closing the experience.
//

import Foundation
import UIKit

extension CarouselExperienceViewController: FlowLinkClickReporting {

    func reportLinkClick(_ link: FlowLinkCTA) {
        guard !isClosing else { return }
        experienceViewModel.reportCTAClick(.link(link))
    }

    /// Configures general views constraints.
    func setupViews() {
        isModalInPresentation = true

        // Keep the counter at its original center, even when a Flow switches from dots to a counter.
        let counterInset = stepsProgressBottom.constant + stepsProgressHeight.constant / 2
        view.addSubview(viewStepsCounter)
        NSLayoutConstraint.activate([
            viewStepsCounter.leadingAnchor.constraint(equalTo: viewStepsProgress.leadingAnchor),
            viewStepsCounter.trailingAnchor.constraint(equalTo: viewStepsProgress.trailingAnchor),
            viewStepsCounter.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                                                      constant: -counterInset),
            viewStepsCounter.heightAnchor.constraint(equalToConstant: Constants.Theme.stepsProgressDotsHeight)
        ])

        // Match the slideout's 12pt gap above its 20pt dots row on both iPhone and iPad.
        stepsProgressHeight.constant = Constants.Theme.stepsProgressDotsHeight
        stepsProgressBottom.constant = Constants.Theme.buttonBottomMarginWithStepProgress
            - Constants.Theme.stepsProgressDotsHeight - Constants.Theme.distanceBetweenSections
    }

    /// Setup UI locale depending on Experience content
    func setupLocale() {
        let collectionViewLayout = UPCollectionViewLayout()
        collectionViewLayout.sectionInset = UIEdgeInsets.zero
        collectionViewLayout.minimumLineSpacing = 0
        collectionViewLayout.minimumInteritemSpacing = 0
        collectionViewLayout.scrollDirection = .horizontal
        collectionView.collectionViewLayout = collectionViewLayout
        if experienceViewModel.isRTL {
            buttonDismissContainerView.semanticContentAttribute = .forceRightToLeft
            collectionView.semanticContentAttribute = .forceRightToLeft
        } else {
            buttonDismissContainerView.semanticContentAttribute = .forceLeftToRight
            collectionView.semanticContentAttribute = .forceLeftToRight
        }
    }

    /// Configures the general style for the carousel experience view.
    /// Sets up background color, dismiss button visibility, and step progress indicator.
    func setupGeneralStyle() {
        // Get the theme for the current step index.
        guard
            let theme = experienceViewModel.carouselTheme[safe: experienceViewModel.currentStep]
        else { return }

        // update status bar color
        setNeedsStatusBarAppearanceUpdate()

        // Configure the dismiss button based on the theme settings.
        if theme.isDismissButtonEnabled {
            buttonDismiss.setupView(theme: theme)
        } else {
            buttonDismissContainerView.isHidden = true
        }

        // Set up the step progress view with the total number of steps and the current theme.
        if theme.isStepsProgressEnabled {
            let page = experienceViewModel.currentStep
            // A one-step or bad-count Flow hides progress; standalone content (nil) keeps showing it.
            guard experienceViewModel.flowStepsProgress(page)?.isShown != false else {
                viewStepsProgress.isHidden = true
                viewStepsCounter.isHidden = true
                return
            }
            let stepIndex = experienceViewModel.progressStepIndex(page)
            let stepsCount = experienceViewModel.progressStepsCount
            // A Flow step whose theme draws a counter shows it instead of the dots; each step's theme decides again.
            let showsCounter = experienceViewModel.isFlowSegment && theme.isStepsProgressCounter
            viewStepsProgress.isHidden = showsCounter
            viewStepsCounter.isHidden = !showsCounter
            if showsCounter {
                viewStepsCounter.setupView(
                    stepsCount: stepsCount,
                    theme: theme,
                    isRTL: experienceViewModel.isRTL
                )
                viewStepsCounter.setCurrentStep(stepIndex)
            } else {
                viewStepsProgress.setupView(
                    stepsCount: stepsCount,
                    theme: theme,
                    isRTL: experienceViewModel.isRTL
                )
                viewStepsProgress.setCurrentStep(stepIndex)
            }
        } else {
            viewStepsProgress.isHidden = true
            viewStepsCounter.isHidden = true
        }
    }

    /// Process action button -> action: earlier steps page forward; the last step's first action reports and
    /// dismisses. A closing carousel ignores the tap: it neither reports nor pages.
    func onActionButtonClicked(_ action: ButtonAction?) {
        guard let action, !isClosing else { return }
        let index = experienceViewModel.currentStep
        guard experienceViewModel.carouselStepsCount == 1 || index == collectionView.centeredItemIndex else { return }
        if index < experienceViewModel.carouselStepsCount - 1 {
            experienceViewModel.reportCTAClick(.button)
            collectionView.scrollToItem(at: IndexPath(item: index + 1, section: 0),
                                        at: .centeredHorizontally, animated: true)
            onNewStepViewed(index + 1)
            return
        }
        guard claimCloseReport() else { return }
        experienceViewModel.reportCTAClick(.button)
        experienceViewModel.onExperienceCompleted(action)
        dismiss(animated: true, completion: { [weak self] in
            self?.experienceViewModel.onExperienceDismissalCompleted()
        })
    }

    /// Handles the event when a new step is viewed.
    /// Updates the step progress indicator and binds the action button for the new step.
    /// - Parameter step: The index of the new step viewed.
    func onNewStepViewed(_ step: Int) {
        experienceViewModel.onStepChanged(step)
        setupGeneralStyle()
        viewStepsProgress.setCurrentStep(experienceViewModel.progressStepIndex(step))
    }

    /// Reports the dismissal unless a tap or manual close already did, then closes the carousel.
    func closeExperience(completion: (() -> Void)? = nil) {
        if claimCloseReport() {
            experienceViewModel.onDismissStep()
        }
        dismiss(animated: true) { [weak self] in
            if let completion {
                completion()
            } else {
                self?.experienceViewModel.onExperienceDismissalCompleted()
            }
        }
    }
}
