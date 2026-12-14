//
//  UPExperienceHeaderTests.swift
//  Userpilot SDK
//
//  Copyright © 2026 Userpilot. All rights reserved.
//

import SwiftUI
import XCTest
@testable import Userpilot

final class UPExperienceHeaderTests: XCTestCase {
    func testRegularRichHeaderLeavesTheWholeDismissTargetOutsideTheLink() throws {
        let mark = Mark(type: Constants.Theme.textLink, attrs: MarkAttributes(
            fontSize: nil, href: "https://example.com/help", color: nil))
        let line = Line(type: .heading, attrs: nil, content: [Content(text: "Read more", marks: [mark])])
        let target = UPExperienceLayout.touchTargetSize
        let width: CGFloat = 240
        let margin = UPExperienceLayout.contentMargin
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            let header = UPExperienceHeader(title: .flow(line), width: width, close: {})
                .frame(width: width)
                .padding(.horizontal, margin)
                .environment(\.layoutDirection, direction)
            let controller = UIHostingController(rootView: header)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width + 2 * margin, height: 80))
            window.rootViewController = controller
            window.isHidden = false
            defer { window.isHidden = true }
            window.layoutIfNeeded()
            let link = try XCTUnwrap(linkView(in: controller.view))
            let rect = link.convert(link.bounds, to: window)
            let inset = UPExperienceLayout.closeTargetInset
            let leading = direction == .rightToLeft ? margin + target - inset : margin
            XCTAssertEqual(rect.minX, leading, accuracy: 1)
            XCTAssertEqual(rect.width, width - target + inset, accuracy: 1)
            let linkPoint = CGPoint(x: rect.midX, y: rect.midY)
            XCTAssertIdentical(window.hitTest(linkPoint, with: nil), link)
            let closeX = direction == .rightToLeft ? rect.minX - target / 2 : rect.maxX + target / 2
            let font = try XCTUnwrap(line.firstTextFont(style: UPExperienceStyle(), category: .large))
            let closeY = rect.minY + font.ascender - font.capHeight / 2
            let closeHit = try XCTUnwrap(window.hitTest(CGPoint(x: closeX, y: closeY), with: nil))
            XCTAssertFalse(closeHit.isDescendant(of: link))
        }
    }

    func testOnlyTopAlignedTextFirstPagesPinTheHeading() {
        let title = Line(type: .heading, attrs: nil, content: [Content(text: "Reports", marks: nil)])
        let image = Line(type: .image, attrs: nil, content: nil)
        func header(_ lines: [Line], _ alignment: ContentAlignmentType,
                    close: Bool = true) -> UPExperienceHeaderTitle? {
            var theme = ExperienceTheme()
            theme.general = GeneralStyle(contentAlignment: alignment, fontFamily: nil)
            theme.dismissContent = DismissContentStyle(color: nil, colorType: nil, enabled: close)
            let step = Step(id: 1, order: 0, sections: [Section(lines: lines)], buttonAction: nil, mobileTheme: theme)
            return .flow(step: step, theme: theme, carousel: true)
        }
        XCTAssertNotNil(header([title, image], .top))
        XCTAssertNil(header([title], .center))
        XCTAssertNil(header([title], .bottom))
        XCTAssertNil(header([image, title], .top))
        XCTAssertNil(header([title], .top, close: false))
    }

    private func linkView(in view: UIView) -> UPExperienceLinkText.LinkTextView? {
        if let link = view as? UPExperienceLinkText.LinkTextView { return link }
        return view.subviews.lazy.compactMap { self.linkView(in: $0) }.first
    }
}
