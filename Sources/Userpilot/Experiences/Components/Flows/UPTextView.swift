//
//  UPTextView.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/09/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//
//  A custom UILabel subclass that supports attributed text with various styles
//  and link handling. This label is designed to render dynamic content with
//  configurable styles and responds to user interactions for link clicks.
//

import Foundation
import UIKit

internal protocol FlowLinkClickReporting: AnyObject {
    func reportLinkClick(_ link: FlowLinkCTA)
}

internal final class UPTextView: UILabel {
    private struct TextLink {
        let range: NSRange
        let url: URL
        let cta: FlowLinkCTA?
    }

    private var links: [TextLink] = []
    private lazy var linkTap = UITapGestureRecognizer(target: self, action: #selector(handleLabelTap(_:)))

    // MARK: - Initializers

    /// Initializes the label with a specified frame.
    override init(frame: CGRect) {
        super.init(frame: frame)
        initializeView()
    }

    /// Initializes the label from a storyboard or XIB file.
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        initializeView()
    }

    /// Common initializer for setting up view properties.
    private func initializeView() {
        translatesAutoresizingMaskIntoConstraints = false
        numberOfLines = 0
        isUserInteractionEnabled = true
        backgroundColor = .clear
    }

    // MARK: - Setup Methods

    /**
     Configures the label with the provided line data, styling, and listener for
     handling content-related actions.
     
     - Parameters:
       - line: The `Line` object containing the text content and styling information.
       - theme: The `ExperienceTheme` that provides styling attributes for the text.
     */
    func setupView(
        line: Line,
        theme: ExperienceTheme
    ) {
        let attributedString = NSMutableAttributedString()
        links.removeAll()
        removeGestureRecognizer(linkTap)

        // Process each content item in the line
        line.content?.enumerated().forEach { index, content in
            guard let text = content.text else { return }
            let start = attributedString.length
            attributedString.append(NSAttributedString(string: text))
            let end = attributedString.length

            if line.type == .heading {
                // Apply header styles if the line is a heading
                applyHeaderStyles(to: attributedString, line: line, theme: theme, range: NSRange(start..<end))
            } else {
                applyTextStyle(to: attributedString, marks: content.marks ?? [],
                               theme: theme, range: NSRange(start..<end))
            }

            // Apply additional marks (link, bold, italic)
            if let linkMark = content.marks?.first(where: { $0.type == Constants.Theme.textLink }) {
                applyLinkStyle(to: attributedString, mark: linkMark, range: NSRange(start..<end),
                               cta: line.linkCTAs[index])
            }
        }

        // Set text alignment based on the line attributes
        textAlignment = line.attrs?.textAlign?.textAlignment() ?? .center
        attributedText = attributedString
        if !links.isEmpty { addGestureRecognizer(linkTap) }
    }

    // MARK: - Private Helper Methods

    /// Function to apply text style (e.g., font size, color) from a Mark to an attributed string.
    private func applyTextStyle(
        to attributedString: NSMutableAttributedString,
        marks: [Mark],
        theme: ExperienceTheme,
        range: NSRange
    ) {
        // Retrieve text style mark or use a default one
        let textStyleMark = marks.first(where: { $0.type == Constants.Theme.textStyle })
        let fontSize = textStyleMark?.attrs?.fontSize?.toFontSize ?? CGFloat(Constants.Theme.normalTextSize)
        let textColor = textStyleMark?.attrs?.color?.color ?? theme.textColor

        var traits = [UIFontDescriptor.SymbolicTraits]()
        if marks.first(where: { $0.type == Constants.Theme.textBold }) != nil {
            traits.append(.traitBold)
        }
        if marks.first(where: { $0.type == Constants.Theme.textItalic }) != nil {
            traits.append(.traitItalic)
        }
        let font = UIFont.matching(fontName: theme.fontFamily, fontWeight: traits, fontSize: fontSize)

        attributedString.addAttribute(.font, value: font, range: range)
        attributedString.addAttribute(.foregroundColor, value: textColor, range: range)
    }

    /// Function to apply header styles (e.g., larger font size) for heading lines.
    private func applyHeaderStyles(
        to attributedString: NSMutableAttributedString,
        line: Line,
        theme: ExperienceTheme,
        range: NSRange
    ) {
        let textColor = theme.titleTextColor
        let headerFont = line.attrs?.level?.fontSize() ?? Constants.Theme.headerTextSize
        let font = UIFont.matching(fontName: theme.fontFamily, fontWeight: [.traitBold], fontSize: CGFloat(headerFont))

        attributedString.addAttribute(.foregroundColor, value: textColor, range: range)
        attributedString.addAttribute(.font, value: font, range: range)
    }

    /// Function to apply link style.
    private func applyLinkStyle(
        to attributedString: NSMutableAttributedString,
        mark: Mark,
        range: NSRange,
        cta: FlowLinkCTA?
    ) {
        if let link = mark.attrs?.href, let url = URL(string: link) {
            attributedString.addAttribute(.link, value: url, range: range)
            attributedString.addAttribute(.underlineStyle,
                                          value: NSUnderlineStyle.single.rawValue,
                                          range: range)
            attributedString.addAttribute(.foregroundColor,
                                          value: UIColor.blue,
                                          range: range)
            links.append(TextLink(range: range, url: url, cta: cta))
        }
    }

    /// Handles link tap.
    @objc private func handleLabelTap(_ gesture: UITapGestureRecognizer) {
        guard gesture.state == .ended, let attributedText, attributedText.length > 0 else { return }

        // Create text system objects
        let layoutManager = NSLayoutManager()
        let textContainer = NSTextContainer(size: bounds.size)
        let textStorage = NSTextStorage(attributedString: attributedText)

        textStorage.addLayoutManager(layoutManager)
        layoutManager.addTextContainer(textContainer)

        textContainer.lineFragmentPadding = 0
        textContainer.maximumNumberOfLines = numberOfLines
        textContainer.lineBreakMode = lineBreakMode

        // Align each wrapped line as UILabel does, then convert the tap to text-container coordinates.
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = textAlignment
        textStorage.addAttribute(.paragraphStyle, value: paragraph,
                                 range: NSRange(location: 0, length: textStorage.length))
        let textRect = textRect(forBounds: bounds, limitedToNumberOfLines: numberOfLines)
        var location = gesture.location(in: self)
        location.x -= bounds.minX
        location.y -= textRect.minY

        // TextKit returns the nearest glyph even for a tap in the padding around a link.
        let glyph = layoutManager.glyphIndex(for: location, in: textContainer)
        guard glyph < layoutManager.numberOfGlyphs,
              layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1),
                                         in: textContainer).contains(location) else { return }
        let characterIndex = layoutManager.characterIndexForGlyph(at: glyph)

        guard let link = links.first(where: { NSLocationInRange(characterIndex, $0.range) }) else { return }
        if let cta = link.cta {
            (findViewController() as? FlowLinkClickReporting)?.reportLinkClick(cta)
        }
        UIApplication.shared.open(link.url)
    }
}
