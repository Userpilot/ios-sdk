//
//  UPExperienceBackdropTests.swift
//  Userpilot SDK
//
//  Copyright © 2026 Userpilot. All rights reserved.
//

import UIKit
import XCTest
@testable import Userpilot

final class UPExperienceBackdropTests: XCTestCase {
    func testSurveyDimCoversTheWindowEdgesBehindTheCard_forDialogAndSheet() throws {
        let userpilot = MockUserpilot.make(config: Userpilot.Config(token: UUID().uuidString).defaultInstance(false))
        let survey = MockContentFactory.makeSurveyContent()
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .survey(content: survey) }
        userpilot.themeHandler.onMergeSurveyThemes = { _, theme in theme ?? MockContentFactory.makeSurveyTheme() }

        for style in [UPExperienceHostingController.Style.dialog, .bottomSheet] {
            let state = ExperienceRenderState(.survey(SurveyViewModel(container: userpilot.container)))
            let host = UPExperienceHostingController(state: state, style: style)
            let canvas = mount(host.view)
            // Simulate a host with system bars on all four edges.
            host.additionalSafeAreaInsets = UIEdgeInsets(top: 28, left: 12, bottom: 18, right: 16)
            host.view.layoutIfNeeded()

            let dim = try XCTUnwrap(host.view.subviews.first)
            XCTAssertEqual(dim.frame, host.view.bounds)
            // Before presentation the backdrop is transparent. Reveal it to check coverage and touch handling.
            dim.alpha = 1
            dim.layer.removeAllAnimations()
            XCTAssertTrue(host.view.hitTest(CGPoint(x: 1, y: 1), with: nil) === dim)
            XCTAssertEqual(state.backdropColor.cgColor.alpha, 0.5, accuracy: 0.01)
            let snapshot = try BackdropSnapshot(dim)
            let edges = [CGPoint(x: 1, y: 1), CGPoint(x: canvas.bounds.maxX - 2, y: canvas.bounds.maxY - 2)]
            for edge in edges {
                XCTAssertEqual(try snapshot.alpha(at: edge), 0.5, accuracy: 0.02)
            }
        }
    }

    func testFullscreenListSurveyKeepsTheBackdropClear() throws {
        let userpilot = MockUserpilot.make(config: Userpilot.Config(token: UUID().uuidString).defaultInstance(false))
        let survey = try MockContentFactory.makeQuestionSurvey(type: .list)
        userpilot.experiencesPublisher.onGetActiveMobileContent = { .survey(content: survey) }
        let host = UPExperienceHostingController(
            state: ExperienceRenderState(.survey(SurveyViewModel(container: userpilot.container))), style: .fullScreen)
        host.loadViewIfNeeded()

        let dim = try XCTUnwrap(host.view.subviews.first)
        XCTAssertEqual(try XCTUnwrap(dim.backgroundColor).cgColor.alpha, 0)
    }

    func testTooltipCutoutAndHotspotFollowTheTarget_forRTLAndResizedBounds() throws {
        let harness = TooltipTestHarness(flow: TooltipFixture.flowContent(stepCount: 1))
        let tooltip = UPExperienceTooltipController(viewModel: harness.makeViewModel())
        let canvas = mount(tooltip.view)
        let wrapper = tooltip.wrapperView
        wrapper.isReduceMotionEnabled = { true }
        wrapper.semanticContentAttribute = .forceRightToLeft
        wrapper.isHidden = false
        var theme = ExperienceTheme()
        theme.backdrop = Backdrop(color: "#000000", enabled: true, opacity: 75)
        wrapper.configure(presentation: nil, theme: theme)
        let backdrop = wrapper.backdropView
        backdrop.keyholeCornerRadius = 16
        var taps = 0
        backdrop.onTargetTapped = { taps += 1 }
        wrapper.targetRect = CGRect(x: 40, y: 56, width: 60, height: 48)
        let first = try XCTUnwrap(backdrop.hotspotRect)
        let center = CGPoint(x: first.midX, y: first.midY)
        let corner = CGPoint(x: first.minX + 1, y: first.minY + 1)
        let initial = try BackdropSnapshot(backdrop)
        XCTAssertEqual(try initial.alpha(at: center), 0, accuracy: 0.02)
        XCTAssertEqual(try initial.alpha(at: corner), 0.75, accuracy: 0.02)
        XCTAssertTrue(backdrop.passesTouch(at: center))
        XCTAssertFalse(backdrop.passesTouch(at: corner))
        let hotspot = try XCTUnwrap(backdrop.accessibilityElements?.first as? UIAccessibilityElement)
        XCTAssertEqual(hotspot.accessibilityFrameInContainerSpace, first)

        canvas.bounds.size = CGSize(width: canvas.bounds.height, height: canvas.bounds.width)
        wrapper.frame = canvas.bounds
        wrapper.layoutIfNeeded()
        wrapper.targetRect = CGRect(x: 220, y: 42, width: 44, height: 48)
        let next = try XCTUnwrap(backdrop.hotspotRect)
        let retargeted = try BackdropSnapshot(backdrop)
        XCTAssertEqual(try retargeted.alpha(at: center), 0.75, accuracy: 0.02)
        XCTAssertEqual(try retargeted.alpha(at: CGPoint(x: next.midX, y: next.midY)), 0, accuracy: 0.02)
        XCTAssertEqual(try retargeted.alpha(at: CGPoint(x: canvas.bounds.maxX - 2, y: 2)), 0.75, accuracy: 0.02)
        XCTAssertTrue(hotspot === backdrop.accessibilityElements?.first as? UIAccessibilityElement)
        XCTAssertEqual(hotspot.accessibilityFrameInContainerSpace, next)
        XCTAssertTrue(hotspot.accessibilityActivate())
        XCTAssertEqual(taps, 1)
    }

    func testTransparentTooltipStillBlocksTouchesOutsideTheActiveHotspot() throws {
        let harness = TooltipTestHarness(flow: TooltipFixture.flowContent(stepCount: 1))
        let tooltip = UPExperienceTooltipController(viewModel: harness.makeViewModel())
        _ = mount(tooltip.view)
        let wrapper = tooltip.wrapperView
        wrapper.isHidden = false
        var theme = ExperienceTheme()
        theme.backdrop = Backdrop(color: "#000000", enabled: false, opacity: 100)
        wrapper.configure(presentation: nil, theme: theme)
        wrapper.targetRect = CGRect(x: 40, y: 56, width: 60, height: 48)
        let backdrop = wrapper.backdropView
        backdrop.onTargetTapped = {}
        let outside = CGPoint(x: 2, y: 2)
        let inside = CGPoint(x: 70, y: 80)

        XCTAssertEqual(try BackdropSnapshot(backdrop).alpha(at: outside), 0, accuracy: 0.02)
        XCTAssertTrue(wrapper.hitTest(outside, with: nil) === backdrop)
        XCTAssertFalse(backdrop.passesTouch(at: outside))
        XCTAssertTrue(backdrop.passesTouch(at: inside))
        backdrop.onTargetTapped = nil
        XCTAssertFalse(backdrop.passesTouch(at: inside))
        XCTAssertNil(backdrop.accessibilityElements)
    }

    /// Attach the view to a window without presenting its experience or running target discovery.
    private func mount(_ view: UIView) -> UIView {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map(UIWindow.init(windowScene:)) ?? UIWindow()
        window.frame = CGRect(x: 0, y: 0, width: 320, height: 560)
        let root = UIViewController()
        window.rootViewController = root
        window.isHidden = false
        view.frame = root.view.bounds
        root.view.addSubview(view)
        root.view.layoutIfNeeded()
        view.layoutIfNeeded()
        addTeardownBlock {
            window.isHidden = true
            window.rootViewController = nil
        }
        return root.view
    }
}

/// A snapshot of the hosted drawing at one pixel per point. Sampling alpha avoids device color-space differences.
private struct BackdropSnapshot {
    private let image: CGImage

    init(_ view: UIView) throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard
        view.layoutIfNeeded()
        CATransaction.flush()
        let snapshot = UIGraphicsImageRenderer(bounds: view.bounds, format: format).image { context in
            view.layer.render(in: context.cgContext)
        }
        image = try XCTUnwrap(snapshot.cgImage)
    }

    func alpha(at point: CGPoint) throws -> CGFloat {
        let bounds = CGRect(x: floor(point.x), y: floor(point.y), width: 1, height: 1)
        let sample = try XCTUnwrap(image.cropping(to: bounds))
        var pixel = [UInt8](repeating: 0, count: 4)
        let alpha = try pixel.withUnsafeMutableBytes { bytes -> UInt8 in
            let context = try XCTUnwrap(CGContext(
                data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return bytes[3]
        }
        return CGFloat(alpha) / 255
    }
}
