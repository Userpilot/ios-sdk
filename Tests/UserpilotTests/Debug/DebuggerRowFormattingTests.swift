//
//  DebuggerRowFormattingTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Checks the text the debugger rows show.
//

import XCTest
@testable import Userpilot

final class DebuggerRowFormattingTests: XCTestCase {

    func testHeaderTitle_isShownInCapitals() {
        XCTAssertEqual(DebuggerHeaderRow.displayTitle("Flow 40 · Run 1 · Preview"), "FLOW 40 · RUN 1 · PREVIEW")
    }

    func testEventTime_isLocalTimeToTheMillisecond() throws {
        let components = DateComponents(year: 2026, month: 11, day: 25, hour: 9, minute: 4, second: 5)
        let date = try XCTUnwrap(Calendar.current.date(from: components))
        let timestampMs = Int64(date.timeIntervalSince1970) * 1000 + 500

        XCTAssertEqual(DebuggerEventRow.time(timestampMs), "09:04:05.500")
    }

    func testEventProperties_keepEveryPropertyInFullAndInOrder() {
        let long = String(repeating: "x", count: 2_000)
        let lines = DebuggerEventRow.propertyLines([
            DebugProperty(key: "Screen", value: "Checkout"),
            DebugProperty(key: "Nested", value: "{\"a\":[1,2,{\"b\":\"\(long)\"}]}")
        ])

        XCTAssertEqual(lines.map(\.name), ["Screen: ", "Nested: "])
        XCTAssertEqual(lines.map(\.value), ["Checkout", "{\"a\":[1,2,{\"b\":\"\(long)\"}]}"])
    }

    func testEventProperties_noneGiveNoLines() {
        XCTAssertTrue(DebuggerEventRow.propertyLines([]).isEmpty)
    }
}
