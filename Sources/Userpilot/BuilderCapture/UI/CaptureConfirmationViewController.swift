//
//  CaptureConfirmationViewController.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Presents the captured screen and reports one dismissed confirmation outcome.
//

import SwiftUI

// MARK: - CaptureConfirmationViewController

/// Confirmation sheet for one pending capture, drawn and moved like the experience sheets. Present it
/// `.overFullScreen` without animation: the card slides up by itself, moves above the keyboard and slides away
/// before the dismissal. There is no swipe to dismiss; Retry discards and the VoiceOver escape gesture cancels.
internal final class CaptureConfirmationViewController: UIViewController {

    // MARK: Nested Types

    /// What the operator chose.
    enum Outcome {

        /// Save this capture under the given name.
        case save(screenName: String)

        /// Discard and take another screenshot.
        case retry

        /// Leave the capture, keep capture mode active.
        case cancel
    }

    private enum Constants {
        static let backdropAlpha: CGFloat = 0.2
        /// The experience sheets' card radius, on the top corners only.
        static let cornerRadius: CGFloat = 24
        static let entranceDuration: TimeInterval = 0.3
        static let exitDuration: TimeInterval = 0.2
    }

    // MARK: Properties

    private let annotatedScreenshot: UIImage
    private let targetableElementCount: Int
    private let suggestedScreenName: String
    private let completion: (Outcome) -> Void

    /// Guards against reporting twice — a button and an outside dismissal can both end the sheet, and a double
    /// report would save a capture and then immediately retry it.
    private var hasReported = false
    private var hasAnimatedEntrance = false
    private var transitionAnimator: UIViewPropertyAnimator?
    /// How far the keyboard covers the bottom of the screen; the card sits above it.
    private var keyboardOverlap: CGFloat = 0
    /// The width the content was last measured at.
    private var measuredWidth: CGFloat = 0

    private let backdropView = UIView()
    private let cardView = UIView()
    private let scrollView = UIScrollView()
    private lazy var contentHost = UIHostingController(rootView: CaptureConfirmationView(
        annotatedScreenshot: annotatedScreenshot,
        targetableElementCount: targetableElementCount,
        suggestedScreenName: suggestedScreenName,
        onRetry: { [weak self] in self?.dismissReporting(.retry) },
        onSave: { [weak self] typed in
            guard let self else { return }
            self.dismissReporting(.save(screenName: Self.screenName(typed: typed, suggested: self.suggestedScreenName)))
        }
    ))
    private var cardBottom: NSLayoutConstraint?
    private var scrollBottom: NSLayoutConstraint?
    private var contentHeight: NSLayoutConstraint?

    // MARK: Initialization

    /// Presents the annotated preview and reports the operator's choice once after dismissal.
    init(
        annotatedScreenshot: UIImage,
        targetableElementCount: Int,
        suggestedScreenName: String,
        completion: @escaping (Outcome) -> Void
    ) {
        self.annotatedScreenshot = annotatedScreenshot
        self.targetableElementCount = targetableElementCount
        self.suggestedScreenName = suggestedScreenName
        self.completion = completion
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// The name Save reports: the typed name trimmed, or the suggestion when that leaves nothing. The suggestion
    /// is the tracker's name, already the string runtime targeting matches on, so a capture is never unnamed.
    static func screenName(typed: String, suggested: String) -> String {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? suggested : trimmed
    }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()

        // Keeps the SDK's screen tracking from treating this sheet as a host-app
        // screen, which would overwrite the very screen name being captured.
        objc_setAssociatedObject(self, &ScreenNameTracker.untrackedScreenKey, true, .OBJC_ASSOCIATION_RETAIN)
        isModalInPresentation = true
        view.accessibilityViewIsModal = true
        buildHierarchy()
        // Hidden until the entrance animation.
        cardView.alpha = 0
        backdropView.alpha = 0

        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardChanged),
            name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(keyboardChanged),
            name: UIResponder.keyboardWillHideNotification, object: nil)
        // A host app's IQKeyboardManager would fight the keyboard handling below.
        ExternalKeyboardManagerCompat.disableIQKeyboardManager(for: [CaptureConfirmationViewController.self])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        animateEntrance()
        // VoiceOver announces the sheet and moves into it.
        UIAccessibility.post(notification: .screenChanged, argument: view)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateLayout()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // Covers a dismissal that never routes through a button, such as capture mode ending.
        // Capture mode stays active so the operator can try again.
        report(.cancel)
    }

    /// VoiceOver's two-finger Z cancels, like closing the sheet.
    override func accessibilityPerformEscape() -> Bool {
        dismissReporting(.cancel)
        return true
    }

    // MARK: Layout

    /// A card on the bottom edge, as tall as its content up to the safe area, scrolling what doesn't fit.
    private func buildHierarchy() {
        backdropView.backgroundColor = UIColor.black.withAlphaComponent(Constants.backdropAlpha)
        cardView.backgroundColor = .systemBackground
        cardView.layer.cornerRadius = Constants.cornerRadius
        cardView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        cardView.clipsToBounds = true
        scrollView.keyboardDismissMode = .interactive
        // Keyboard and safe-area space are handled here, not by automatic insets.
        scrollView.contentInsetAdjustmentBehavior = .never
        contentHost.prepareAsSDKChild()

        addChild(contentHost)
        view.addSubview(backdropView)
        view.addSubview(cardView)
        cardView.addSubview(scrollView)
        scrollView.addSubview(contentHost.view)
        let content: UIView = contentHost.view
        [backdropView, cardView, scrollView, content].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        let cardBottom = cardView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        let scrollBottom = scrollView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor)
        let contentHeight = content.heightAnchor.constraint(equalToConstant: 1)
        // The card fits its content unless the space above the keyboard or below the safe area is shorter.
        let fitsContent = scrollView.heightAnchor.constraint(equalTo: content.heightAnchor)
        fitsContent.priority = .defaultHigh
        self.cardBottom = cardBottom
        self.scrollBottom = scrollBottom
        self.contentHeight = contentHeight

        NSLayoutConstraint.activate([
            backdropView.topAnchor.constraint(equalTo: view.topAnchor),
            backdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            backdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            cardView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cardView.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor),
            cardView.heightAnchor.constraint(
                lessThanOrEqualTo: view.heightAnchor, multiplier: UPExperienceLayout.cardMaxHeightFraction),
            cardBottom,

            // The card runs edge to edge; its content stays in the safe area.
            scrollView.topAnchor.constraint(equalTo: cardView.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            scrollBottom,
            fitsContent,

            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            // Content wraps at the card width, so it only ever scrolls vertically.
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            contentHeight
        ])
        contentHost.didMove(toParent: self)
    }

    /// Measures the content at the current width and keeps it above the keyboard, or above the home indicator
    /// while the keyboard is down.
    private func updateLayout() {
        cardBottom?.constant = -keyboardOverlap
        scrollBottom?.constant = keyboardOverlap > 0 ? 0 : -view.safeAreaInsets.bottom

        // The scroll view's width, read from this view: subviews are laid out after this pass.
        let width = view.bounds.width - view.safeAreaInsets.left - view.safeAreaInsets.right
        guard width > 0 else { return }
        var compactViewport: CGSize?
        if traitCollection.verticalSizeClass == .compact {
            let height = min(view.bounds.height * UPExperienceLayout.cardMaxHeightFraction,
                             view.bounds.height - view.safeAreaInsets.top - keyboardOverlap)
            let bottomInset = keyboardOverlap > 0 ? 0 : view.safeAreaInsets.bottom
            compactViewport = CGSize(width: width, height: max(0, height - bottomInset))
        }
        guard width != measuredWidth || compactViewport != contentHost.rootView.compactViewport else { return }
        measuredWidth = width
        if compactViewport != contentHost.rootView.compactViewport {
            contentHost.rootView.compactViewport = compactViewport
        }
        let fitting = contentHost.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        contentHeight?.constant = max(1, ceil(fitting.height))
    }

    // MARK: Keyboard

    /// Moves the card above the keyboard with the keyboard's own animation, then scrolls the field into view.
    @objc private func keyboardChanged(_ notification: Notification) {
        var overlap: CGFloat = 0
        if notification.name != UIResponder.keyboardWillHideNotification,
           let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
            // The notification frame is in screen coordinates.
            overlap = max(0, view.bounds.maxY - view.convert(frame, from: nil).minY)
        }
        keyboardOverlap = overlap
        updateLayout()

        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0
        let curve = notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? Int ?? 0
        UIView.animate(
            withDuration: duration, delay: 0, options: UIView.AnimationOptions(rawValue: UInt(curve << 16))
        ) { [weak self] in
            self?.view.layoutIfNeeded()
        }
        guard overlap > 0, let field = view.firstResponder as? UIView else { return }
        scrollView.scrollRectToVisible(field.convert(field.bounds, to: scrollView), animated: true)
    }

    // MARK: Motion

    /// Slides the card up from below the screen: 0.3 s ease-out; Reduce Motion shows it in place.
    private func animateEntrance() {
        guard !hasAnimatedEntrance, !hasReported else { return }
        hasAnimatedEntrance = true
        view.layoutIfNeeded()
        guard !UIAccessibility.isReduceMotionEnabled else {
            cardView.alpha = 1
            backdropView.alpha = 1
            return
        }
        cardView.transform = hiddenTransform
        cardView.alpha = 1
        let animator = UIViewPropertyAnimator(duration: Constants.entranceDuration, curve: .easeOut) { [weak self] in
            self?.backdropView.alpha = 1
            self?.cardView.transform = .identity
        }
        transitionAnimator = animator
        animator.startAnimation()
    }

    /// Just below the screen's bottom edge, measured from where layout places the card.
    private var hiddenTransform: CGAffineTransform {
        let cardTop = cardView.center.y - cardView.bounds.height / 2
        return CGAffineTransform(translationX: 0, y: view.bounds.height - cardTop)
    }

    /// Slides the card away (0.2 s ease-in), dismisses, then reports `outcome` once.
    private func dismissReporting(_ outcome: Outcome) {
        guard !hasReported else { return }
        hasReported = true
        let completion = completion
        view.endEditing(true)
        // Stop the entrance where it is; the exit continues from there.
        if transitionAnimator?.state == .active {
            transitionAnimator?.stopAnimation(false)
            transitionAnimator?.finishAnimation(at: .current)
        }
        let remove: () -> Void = { [weak self] in
            guard let presenter = self?.presentingViewController else {
                completion(outcome)
                return
            }
            presenter.dismiss(animated: false) { completion(outcome) }
        }
        guard !UIAccessibility.isReduceMotionEnabled else {
            remove()
            return
        }
        let animator = UIViewPropertyAnimator(duration: Constants.exitDuration, curve: .easeIn) { [weak self] in
            guard let self else { return }
            self.backdropView.alpha = 0
            self.cardView.transform = self.hiddenTransform
        }
        animator.addCompletion { _ in remove() }
        transitionAnimator = animator
        animator.startAnimation()
    }

    /// Reports the outcome, at most once.
    private func report(_ outcome: Outcome) {
        guard !hasReported else { return }
        hasReported = true
        completion(outcome)
    }
}
