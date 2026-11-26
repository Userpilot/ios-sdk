//
//  UPFloatingPillDockingTests.swift
//  Userpilot SDK
//
//  The shared pill rest rule: a slow release docks to the nearer side at the same height, a throw travels to where
//  it meets the resting rectangle, and the pill always rests on the left or right edge, inside the safe area.
//

import XCTest
@testable import Userpilot

final class UPFloatingPillDockingTests: XCTestCase {

    // The 112 × 56 pt pill in a 500 × 1000 pt portrait window with a 50 pt top and 25 pt bottom safe area.
    private let pill = CGSize(width: 112, height: 56)
    private let portrait = CGSize(width: 500, height: 1000)
    private let bars = UIEdgeInsets(top: 50, left: 0, bottom: 25, right: 0)
    private lazy var rect = UPFloatingPillDocking.restingRect(container: portrait, insets: bars, pill: pill)

    func testRestingRect_leavesSafeAreaHalfThePillAndTheMargin() {
        XCTAssertEqual(rect, CGRect(x: 72, y: 94, width: 356, height: 837))
    }

    func testProject_travelsAsFarAsAScrollViewDeceleratingAtTheNormalRate() {
        XCTAssertEqual(UPFloatingPillDocking.project(1_000), 499, accuracy: 0.5)
        XCTAssertEqual(UPFloatingPillDocking.project(-1_000), -499, accuracy: 0.5)
        XCTAssertEqual(UPFloatingPillDocking.project(0), 0)
    }

    func testRestingPoint_forSlowRelease_docksToNearerSideAtSameHeight() {
        XCTAssertEqual(rest(CGPoint(x: 200, y: 500), CGPoint(x: 50, y: -25)), CGPoint(x: 72, y: 500))
        XCTAssertEqual(rest(CGPoint(x: 300, y: 450), .zero), CGPoint(x: 428, y: 450))
    }

    func testRestingPoint_forFlickThreshold_is500Points() {
        // 1000 pt/s projects 499 pt, under the threshold: the left-half release docks left.
        XCTAssertEqual(rest(CGPoint(x: 200, y: 500), CGPoint(x: 1_000, y: 0)), CGPoint(x: 72, y: 500))
        // 1005 pt/s projects 501.5 pt: a throw, which reaches the right side.
        XCTAssertEqual(rest(CGPoint(x: 200, y: 500), CGPoint(x: 1_005, y: 0)), CGPoint(x: 428, y: 500))
    }

    func testRestingPoint_forThrowTowardsSide_restsOnThatSideWhereItMeetsIt() {
        XCTAssertEqual(rest(CGPoint(x: 150, y: 500), CGPoint(x: 2_000, y: 0)), CGPoint(x: 428, y: 500))
        XCTAssertEqual(rest(CGPoint(x: 350, y: 500), CGPoint(x: -2_000, y: 0)), CGPoint(x: 72, y: 500))
        // Up and left, meeting the left side first, about 356 pt higher.
        let diagonal = rest(CGPoint(x: 250, y: 500), CGPoint(x: -1_500, y: -3_000))
        XCTAssertEqual(diagonal.x, 72)
        XCTAssertEqual(diagonal.y, 144, accuracy: 0.5)
    }

    func testRestingPoint_forThrowUpOrDown_restsInCornerOnNearerSide() {
        XCTAssertEqual(rest(CGPoint(x: 300, y: 500), CGPoint(x: 0, y: -3_000)), CGPoint(x: 428, y: 94))
        XCTAssertEqual(rest(CGPoint(x: 200, y: 500), CGPoint(x: 0, y: -3_000)), CGPoint(x: 72, y: 94))
        XCTAssertEqual(rest(CGPoint(x: 200, y: 500), CGPoint(x: 0, y: 3_000)), CGPoint(x: 72, y: 931))
        XCTAssertEqual(rest(CGPoint(x: 300, y: 500), CGPoint(x: 0, y: 3_000)), CGPoint(x: 428, y: 931))
    }

    func testRestingPoint_forTopHit_slidesToSideNearerTheHitNotTheRelease() {
        // Released right of the middle, thrown up and slightly left: it meets the top just left of the middle.
        XCTAssertEqual(rest(CGPoint(x: 260, y: 500), CGPoint(x: -100, y: -4_000)), CGPoint(x: 72, y: 94))
        // A steep throw towards the top-left corner meets the top first.
        XCTAssertEqual(rest(CGPoint(x: 250, y: 500), CGPoint(x: -1_000, y: -4_000)), CGPoint(x: 72, y: 94))
    }

    func testRestingPoint_forReleaseUnderABar_comesBackInsideOnNearerSide() {
        let underStatusBar = rest(CGPoint(x: 150, y: 25), .zero)
        XCTAssertEqual(underStatusBar, CGPoint(x: 72, y: 94))
        XCTAssertGreaterThanOrEqual(underStatusBar.y - pill.height / 2, bars.top + 16)

        let underHomeIndicator = rest(CGPoint(x: 450, y: 995), CGPoint(x: 0, y: 2_500))
        XCTAssertEqual(underHomeIndicator, CGPoint(x: 428, y: 931))
        XCTAssertLessThanOrEqual(underHomeIndicator.y + pill.height / 2, portrait.height - bars.bottom - 16)
    }

    func testRestingPoint_forLandscapeSafeArea_keepsThePillClearOfIt() {
        let landscape = CGSize(width: 1_000, height: 500)
        let notchLeft = UIEdgeInsets(top: 25, left: 40, bottom: 0, right: 0)
        let resting = UPFloatingPillDocking.restingRect(container: landscape, insets: notchLeft, pill: pill)

        let thrownLeft = UPFloatingPillDocking.restingPoint(
            release: CGPoint(x: 500, y: 250), velocity: CGPoint(x: -2_500, y: 0), rect: resting
        )

        XCTAssertEqual(thrownLeft, CGPoint(x: 112, y: 250))
        XCTAssertGreaterThanOrEqual(thrownLeft.x - pill.width / 2, notchLeft.left + 16)
    }

    func testRestingPoint_forEveryReleaseAndDirection_isOnLeftOrRightEdgeInsideTheRect() {
        let releases = (0...10).flatMap { column in (0...10).map { row in CGPoint(x: column * 50, y: row * 100) } }
        let velocities = (0..<16).map { step -> CGPoint in
            let angle = CGFloat(step) * .pi / 8
            return CGPoint(x: 3_500 * cos(angle), y: 3_500 * sin(angle))
        } + [.zero]
        for release in releases {
            for velocity in velocities {
                let point = rest(release, velocity)
                XCTAssertTrue(point.x == rect.minX || point.x == rect.maxX, "\(release) \(velocity) → \(point)")
                XCTAssertTrue((rect.minY...rect.maxY).contains(point.y), "\(release) \(velocity) → \(point)")
            }
        }
    }

    func testFraction_keepsTheRestsPlaceAcrossASizeChange() throws {
        let docked = rest(CGPoint(x: 150, y: 500), CGPoint(x: -2_000, y: 0))
        let fraction = try XCTUnwrap(UPFloatingPillDocking.fraction(point: docked, rect: rect))
        XCTAssertEqual(fraction.x, 0)
        XCTAssertEqual(fraction.y, (500 - 94) / (931 - 94), accuracy: 1e-4)

        let landscape = UPFloatingPillDocking.restingRect(
            container: CGSize(width: 1_000, height: 500),
            insets: UIEdgeInsets(top: 25, left: 0, bottom: 0, right: 50),
            pill: pill
        )
        let rotated = UPFloatingPillDocking.position(fraction: fraction, rect: landscape)
        XCTAssertEqual(rotated.x, landscape.minX)
        XCTAssertEqual(rotated.y, landscape.minY + fraction.y * landscape.height, accuracy: 0.01)
        let again = try XCTUnwrap(UPFloatingPillDocking.fraction(point: rotated, rect: landscape))
        XCTAssertEqual(again.y, fraction.y, accuracy: 1e-4)
    }

    func testRestingPoint_forContainerTooSmall_centresThePillAndKeepsTheFraction() {
        let tiny = UPFloatingPillDocking.restingRect(
            container: CGSize(width: 100, height: 50),
            insets: UIEdgeInsets(top: 10, left: 0, bottom: 0, right: 0),
            pill: pill
        )

        XCTAssertEqual(tiny, CGRect(x: 50, y: 30, width: 0, height: 0))
        for velocity in [CGPoint.zero, CGPoint(x: 4_500, y: -4_500), CGPoint(x: -1_500, y: 0)] {
            let point = UPFloatingPillDocking.restingPoint(
                release: CGPoint(x: 5, y: 45), velocity: velocity, rect: tiny
            )
            XCTAssertEqual(point, CGPoint(x: 50, y: 30))
        }
        XCTAssertNil(UPFloatingPillDocking.fraction(point: CGPoint(x: 50, y: 30), rect: tiny))
        XCTAssertEqual(
            UPFloatingPillDocking.position(fraction: CGPoint(x: 1, y: 0.75), rect: tiny), CGPoint(x: 50, y: 30)
        )
        // Only the axis without room collapses.
        let narrow = UPFloatingPillDocking.restingRect(
            container: CGSize(width: 100, height: 1_000), insets: .zero, pill: pill
        )
        XCTAssertEqual(narrow, CGRect(x: 50, y: 44, width: 0, height: 912))
        let thrownDown = UPFloatingPillDocking.restingPoint(
            release: CGPoint(x: 50, y: 500), velocity: CGPoint(x: 0, y: 4_500), rect: narrow
        )
        XCTAssertEqual(thrownDown, CGPoint(x: 50, y: 956))
    }

    func testSpringVelocity_startsAtTheReleaseVelocityAlongThePath() {
        let start = CGPoint.zero
        let end = CGPoint(x: 100, y: 0)

        let toward = UPFloatingPillDocking.springVelocity(from: start, to: end, velocity: CGPoint(x: 300, y: 400))
        XCTAssertEqual(toward.x, 300)
        XCTAssertEqual(toward.y, 0, accuracy: 1e-9)
        // Moving away from the rest: the spring starts backwards and turns round.
        let away = UPFloatingPillDocking.springVelocity(from: start, to: end, velocity: CGPoint(x: -300, y: 400))
        XCTAssertEqual(away.x, -300)
        XCTAssertEqual(away.y, 0, accuracy: 1e-9)
        let still = UPFloatingPillDocking.springVelocity(from: start, to: start, velocity: CGPoint(x: 300, y: 400))
        XCTAssertEqual(still, .zero)
    }

    func testInitialSpringVelocity_isInPathLengthsPerSecond() {
        let start = CGPoint.zero
        let end = CGPoint(x: 100, y: 0)
        let toward = CGPoint(x: 300, y: 400)
        let away = CGPoint(x: -300, y: 400)

        XCTAssertEqual(UPFloatingPillDocking.initialSpringVelocity(from: start, to: end, velocity: toward), 3)
        XCTAssertEqual(UPFloatingPillDocking.initialSpringVelocity(from: start, to: end, velocity: away), -3)
        XCTAssertEqual(UPFloatingPillDocking.initialSpringVelocity(from: start, to: start, velocity: toward), 0)
    }

    func testSpring_isDampedAt075OverAbout045Seconds() {
        XCTAssertEqual(UPFloatingPillDocking.springDamping, 0.75)
        XCTAssertEqual(UPFloatingPillDocking.springDuration, 0.45)
    }

    func testSettle_withReduceMotion_movesStraightToTheRest() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
        let pill = UIView(frame: CGRect(x: 0, y: 0, width: 112, height: 56))
        window.addSubview(pill)
        let rest = CGPoint(x: 280, y: 300)

        UPFloatingPillDocking.settle(
            pill, from: CGPoint(x: 160, y: 300), to: rest, velocity: CGPoint(x: 900, y: 0), reduceMotion: true)

        XCTAssertEqual(pill.center, rest)
        XCTAssertNil(pill.layer.animationKeys())
    }

    func testSettle_withoutReduceMotion_springsToTheRest() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 640))
        let pill = UIView(frame: CGRect(x: 0, y: 0, width: 112, height: 56))
        window.addSubview(pill)
        let rest = CGPoint(x: 280, y: 300)

        UPFloatingPillDocking.settle(
            pill, from: CGPoint(x: 160, y: 300), to: rest, velocity: CGPoint(x: 900, y: 0), reduceMotion: false)

        XCTAssertEqual(pill.center, rest)
        XCTAssertNotNil(pill.layer.animationKeys())
    }

    private func rest(_ release: CGPoint, _ velocity: CGPoint) -> CGPoint {
        UPFloatingPillDocking.restingPoint(release: release, velocity: velocity, rect: rect)
    }
}
