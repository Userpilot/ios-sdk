//
//  UICollectionView+Extensions.swift
//  Userpilot SDK
//
//  Created by Userpilot on 01/10/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  UICollectionView+Extension file contains an extension for the `UIViewController` class, providing helper methods
//  for obtaining class names, capturing screen events, and swizzling the `viewDidAppear` method
//  to include custom tracking logic.
//

import Foundation
import UIKit

internal extension UICollectionView {

    func dequeueReusableCell<T: UICollectionViewCell>(for indexPath: IndexPath) -> T? {
        return dequeueReusableCell(withReuseIdentifier: T.identifier, for: indexPath) as? T
    }

    /// UIKit maps the viewport center to the logical item even when the layout flips for RTL.
    var centeredItemIndex: Int? {
        indexPathForItem(at: CGPoint(x: bounds.midX, y: bounds.midY))?.item
    }
}

internal extension UICollectionViewCell {
    static var identifier: String {
        return String(describing: self)
    }

    func topSafeAreaHeight() -> CGFloat {
        if  isLandscape {
            return CGFloat(70)
        } else {
            if let window = self.window {
                return window.safeAreaInsets.top
            } else if let collectionView = self.superview as? UICollectionView,
                      let window = collectionView.window {
                return window.safeAreaInsets.top
            }
            return 0
        }
    }
}
