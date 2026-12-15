//
//  FlowLinkCTA.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/12/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Identifies inline links across the sections of an authored step.
//

import Foundation

/// A link's identity belongs to the authored step, not to its URL or the order of the rendered views.
internal struct FlowLinkCTA: Equatable {
    let stepID: Int
    let position: Int
    let stampedID: String?

    func elementID(locale: String) -> String? {
        guard let stampedID else { return locale == "default" ? "nth-\(position)" : nil }
        guard stampedID.utf8.count <= 64,
              stampedID.range(of: #"^(?:[A-Za-z0-9]+|nth-[1-9][0-9]*)\z"#, options: .regularExpression) != nil
        else { return nil }
        return stampedID
    }

    /// Formatting may split a link into consecutive text nodes. Only a new run advances the count.
    static func index(_ sections: [Section], stepID: Int) -> [Section] {
        var position = 0
        return sections.map { section in
            Section(lines: section.lines.map { line in
                var indexed = line
                var previous: MarkAttributes?
                for (index, node) in (line.content ?? []).enumerated() {
                    guard let link = node.marks?.first(where: { $0.type == Constants.Theme.textLink }) else {
                        previous = nil
                        continue
                    }
                    let attrs = link.attrs ?? MarkAttributes()
                    if attrs != previous { position += 1 }
                    previous = attrs
                    // A malformed stamp still occupies a position but must never get a legacy ID.
                    guard !attrs.hasCTAID || attrs.ctaID != nil else { continue }
                    indexed.linkCTAs[index] = FlowLinkCTA(stepID: stepID, position: position, stampedID: attrs.ctaID)
                }
                return indexed
            })
        }
    }
}
