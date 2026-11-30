//
//  ScreenScrollStateTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//

import XCTest
@testable import Userpilot

final class ScreenScrollStateTests: XCTestCase {

    func testOnlyTheOpenAlertDecidesTheEnd_notTheScreenUnderIt() {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.isHidden = false
        let screen = UIScrollView(frame: window.bounds)
        screen.contentSize = CGSize(width: 390, height: 3_000)
        window.addSubview(screen)
        let alert = UIView(frame: CGRect(x: 40, y: 300, width: 310, height: 200))
        window.addSubview(alert)

        XCTAssertEqual(isAtEnd(in: [window], of: window), false, "The screen itself can still scroll down")
        XCTAssertEqual(isAtEnd(in: [alert], of: window), true, "An alert that does not scroll is at its end")

        let list = UIScrollView(frame: alert.bounds)
        list.contentSize = CGSize(width: 310, height: 900)
        alert.addSubview(list)
        XCTAssertEqual(isAtEnd(in: [alert], of: window), false, "A scrolling alert decides by its own scroll")
    }

    private func isAtEnd(in roots: [UIView], of window: UIWindow) -> Bool? {
        var answer: Bool?
        ScreenScrollState.isAtEnd(in: roots, of: window) { answer = $0 }
        return answer
    }
}
