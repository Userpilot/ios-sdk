//
//  CaptureLinkTests.swift
//  Userpilot SDK
//
//  Created by Userpilot on 11/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Covers QR capture link validation: required values, decoding, ignored extra query items and redaction.
//

import XCTest
@testable import Userpilot

final class CaptureLinkTests: XCTestCase {

    func testAllValidValuesBuildTheLink() throws {
        let link = try XCTUnwrap(CaptureLink.from(sessionID: "cap-1", platform: "ios", token: "secret-token"))

        XCTAssertEqual(link.sessionID, "cap-1")
        XCTAssertEqual(link.token.bearerHeader(), "Bearer secret-token")
        XCTAssertNil(CaptureLink.invalidField(sessionID: "cap-1", platform: "ios", token: "secret-token"))
    }

    func testEachMissingOrBlankValueIsNamed() {
        for missing in [nil, "", "  "] {
            XCTAssertNil(CaptureLink.from(sessionID: missing, platform: "ios", token: "secret-token"))
            XCTAssertNil(CaptureLink.from(sessionID: "cap-1", platform: missing, token: "secret-token"))
            XCTAssertNil(CaptureLink.from(sessionID: "cap-1", platform: "ios", token: missing))
            XCTAssertEqual(CaptureLink.invalidField(sessionID: missing, platform: "ios", token: "secret-token"),
                           .sessionID)
            XCTAssertEqual(CaptureLink.invalidField(sessionID: "cap-1", platform: missing, token: "secret-token"),
                           .platform)
            XCTAssertEqual(CaptureLink.invalidField(sessionID: "cap-1", platform: "ios", token: missing), .token)
        }
        XCTAssertEqual(CaptureLink.invalidField(sessionID: "cap-1", platform: "web", token: "secret-token"),
                       .platform)
        XCTAssertEqual(CaptureLink.invalidField(sessionID: nil, platform: nil, token: nil), .sessionID,
                       "Checked in link order")
        XCTAssertEqual(CaptureLink.Field.allCases.map(\.rawValue), ["session_id", "platform", "token"])
    }

    func testQueryValuesAreDecodedAndARawPlusSignIsKept() throws {
        // A capture token can contain `+`; reading it as a space would break the credential.
        let link = try XCTUnwrap(parse("session_id=cap%201&platform=ios&token=tok+en%2B1%3D"))

        XCTAssertEqual(link.sessionID, "cap 1")
        XCTAssertEqual(link.token.bearerHeader(), "Bearer tok+en+1=")
    }

    func testAnExtraUploadURLItemIsIgnored() throws {
        let link = try XCTUnwrap(parse(
            "session_id=cap-1&platform=ios&token=secret-token&upload_url=https%3A%2F%2Fevil.com%2Fupload"))

        XCTAssertEqual(link, CaptureLink.from(sessionID: "cap-1", platform: "ios", token: "secret-token"))
    }

    func testDescriptionsNeverShowTheToken() throws {
        let link = try XCTUnwrap(CaptureLink.from(sessionID: "cap-1", platform: "ios", token: "secret-token"))
        var dumped = ""
        dump(link, to: &dumped)

        for text in ["\(link)", String(reflecting: link), dumped] {
            XCTAssertFalse(text.contains("secret-token"), text)
        }
    }

    // MARK: - Helpers

    /// The link the deep-link handler reads from a capture URL with `query`; nil when it is invalid.
    private func parse(_ query: String) -> CaptureLink? {
        let url = URL(string: "userpilot-nx-12345://sdk/capture?\(query)")
        guard case let .capture(link)? = url.flatMap({ DeepLinkHandler.Action(url: $0, token: "NX-12345") }) else {
            XCTFail("Expected a capture action for \(query)")
            return nil
        }
        return link
    }
}
