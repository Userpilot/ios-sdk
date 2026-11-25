//
//  CaptureUploadProgressViewController.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Blocking upload progress card, asking the operator to keep the app open.
//

import SwiftUI

// MARK: - CaptureUploadProgressViewController

/// Shown while a capture uploads. It has no buttons and cannot be dismissed by the operator; the
/// coordinator removes it when the upload finishes. iOS has no system progress alert, and adding a
/// spinner inside `UIAlertController` changes its private view hierarchy, so this hosts its own
/// alert-sized SwiftUI card (`CaptureUploadProgressView`) over a dimmed screen.
internal final class CaptureUploadProgressViewController: UIViewController {

    private enum Constants {
        static let dimAlpha: CGFloat = 0.2
    }

    private lazy var contentHost = UIHostingController(rootView: CaptureUploadProgressView())

    // MARK: Initialization

    init() {
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
        isModalInPresentation = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()

        // Builder UI is not a host-app screen; keep screen tracking away from it.
        objc_setAssociatedObject(self, &ScreenNameTracker.untrackedScreenKey, true, .OBJC_ASSOCIATION_RETAIN)

        view.backgroundColor = UIColor.black.withAlphaComponent(Constants.dimAlpha)
        view.accessibilityViewIsModal = true

        // The SwiftUI root fills the screen and centres the card.
        contentHost.prepareAsSDKChild()
        addChild(contentHost)
        view.addSubview(contentHost.view)
        contentHost.view.frame = view.bounds
        contentHost.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentHost.didMove(toParent: self)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // VoiceOver moves to the card's title.
        UIAccessibility.post(notification: .screenChanged, argument: contentHost.view)
    }
}
