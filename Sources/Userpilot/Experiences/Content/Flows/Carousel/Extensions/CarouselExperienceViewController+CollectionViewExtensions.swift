//
//  CarouselExperienceViewController+CollectionViewExtensions.swift
//  Userpilot SDK
//
//  Created by Userpilot on 18/08/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  This class manages the carousel experience within the application.
//  It conforms to `UICollectionViewDataSource`, `UICollectionViewDelegate`,
//  `UICollectionViewDelegateFlowLayout`, and `UIScrollViewDelegate` protocols
//  to handle the display and interaction of carousel item.
//

import Foundation
import UIKit

// MARK: - UICollectionViewDelegate, UICollectionViewDelegateFlowLayout

extension CarouselExperienceViewController: UICollectionViewDataSource,
                                            UICollectionViewDelegate,
                                            UICollectionViewDelegateFlowLayout,
                                            UIScrollViewDelegate {

    /// Returns the number of items in the specified section of the collection view.
    func collectionView(
        _ collectionView: UICollectionView,
        numberOfItemsInSection section: Int
    ) -> Int {
        return experienceViewModel.carouselStepsCount
    }

    /// Returns a cell configured for the item at the specified index path.
    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        // Attempt to dequeue a reusable cell
        guard
            let stepCollectionViewCell: StepCollectionViewCell = collectionView.dequeueReusableCell(for: indexPath),
            let step = experienceViewModel.flowContent?.steps[safe: indexPath.item],
            let theme = experienceViewModel.carouselTheme[safe: indexPath.item]
        else {
            // Return an empty cell if configuration fails
            return UICollectionViewCell()
        }

        // Bind the step data to the cell
        stepCollectionViewCell.bindStep(step,
                                        withTheme: theme,
                                        andImageLoader: experienceViewModel.imageLoader,
                                        withLocale: experienceViewModel.isRTL)
        stepCollectionViewCell.actionButtonClicked = { [weak self] action in
            guard let self, indexPath.item == self.experienceViewModel.currentStep else { return }
            self.onActionButtonClicked(action)
        }
        return stepCollectionViewCell
    }

    /// Returns the size for each item in the collection view.
    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath) -> CGSize {
        // Return the full width of the screen with the height of the collection view
        return collectionView.bounds.size
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        syncVisibleStep()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { syncVisibleStep() }
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        syncVisibleStep()
    }

    func syncVisibleStep() {
        guard !isClosing, let page = collectionView.centeredItemIndex,
              page != experienceViewModel.currentStep else { return }
        onNewStepViewed(page)
    }
}
