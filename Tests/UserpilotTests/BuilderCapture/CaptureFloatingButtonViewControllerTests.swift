//
//  CaptureFloatingButtonViewControllerTests.swift
//  Userpilot SDK
//
//  Where the capture pill rests: its first dock, and a window too small for the pill.
//

import XCTest
@testable import Userpilot

final class CaptureFloatingButtonViewControllerTests: XCTestCase {

    func testPill_forFirstLayout_restsOnTheRightThreeQuartersDown() {
        let controller = layOut(CGSize(width: 390, height: 844))

        let resting = restingRect(controller)
        XCTAssertEqual(controller.pillView.center.x, resting.maxX)
        XCTAssertEqual(controller.pillView.center.y, resting.minY + resting.height * 0.75, accuracy: 0.01)
    }

    func testPill_forWindowTooSmallForThePill_centresInIt() {
        let controller = layOut(CGSize(width: 100, height: 50))

        XCTAssertEqual(controller.pillView.center, CGPoint(x: 50, y: 25))
    }

    func testShowMessage_announcesItToVoiceOver() {
        let controller = layOut(CGSize(width: 390, height: 844))
        var announced: [String] = []
        controller.announce = { announced.append($0) }

        controller.showMessage(BuilderCaptureStrings.captureFailedTitle)

        XCTAssertEqual(announced, ["Capture failed"])
    }

    private func layOut(_ size: CGSize) -> CaptureFloatingButtonViewController {
        let controller = CaptureFloatingButtonViewController(onCapture: {}, onExit: {})
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.view.setNeedsLayout()
        controller.view.layoutIfNeeded()
        return controller
    }

    private func restingRect(_ controller: CaptureFloatingButtonViewController) -> CGRect {
        UPFloatingPillDocking.restingRect(
            container: controller.view.bounds.size,
            insets: controller.view.safeAreaInsets,
            pill: controller.pillView.bounds.size
        )
    }
}
