//
//  UIHostingController+Extensions.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Prepares hosts for SDK-owned SwiftUI drawn over the app.
//

import SwiftUI

internal extension UIHostingController {

    /// Prepares a child host for SDK-owned UI: transparent, ignored by screen tracking, and laid out across its
    /// whole frame, because its UIKit parent owns the safe areas and the keyboard. Pair it with
    /// `View.ignoringHostSafeArea()` on the root view for iOS 13–16.3.
    func prepareAsSDKChild() {
        objc_setAssociatedObject(self, &ScreenNameTracker.untrackedScreenKey, true, .OBJC_ASSOCIATION_RETAIN)
        view.backgroundColor = .clear
        if #available(iOS 16.4, *) { safeAreaRegions = [] }
    }
}

internal extension View {

    /// Lays the view out across its host's whole frame, keyboard included, when the UIKit host owns the safe areas
    /// and the keyboard.
    @ViewBuilder func ignoringHostSafeArea() -> some View {
        if #available(iOS 14.0, *) {
            ignoresSafeArea()
        } else {
            edgesIgnoringSafeArea(.all)
        }
    }
}
