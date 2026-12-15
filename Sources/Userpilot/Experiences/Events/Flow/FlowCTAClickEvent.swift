//
//  FlowCTAClickEvent.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/12/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Builds the analytics payload for an accepted button, inline link or dismiss tap.
//

/// A tap is independent of the step's lifecycle: it never advances or closes a Flow by itself.
internal struct FlowCTAClickEvent: ExperienceEvent {
    enum Control {
        case button
        case link(FlowLinkCTA)
        case dismiss
    }

    let name = SDKEventsName.flowCTAClicked
    let experience: (type: ExperienceType, id: Int)?
    let eventPayload: [String: Any]

    init?(_ control: Control, content: FlowContent, step: Step) {
        let section: String
        let element: String
        switch control {
        case .button:
            // Tooltips bind the first button. Carousels and slideouts bind the last line.
            let count = step.sections.flatMap(\.lines).filter { $0.type == .button }.count
            guard count > 0 else { return nil }
            section = "button"
            element = step.stepType == .tooltip ? "nth-1" : "nth-\(count)"
        case .link(let link):
            guard link.stepID == step.id, let id = link.elementID(locale: content.localeCode) else { return nil }
            section = "link"
            element = id
        case .dismiss:
            section = "dismiss"
            element = "nth-1"
        }
        experience = (.flow, content.id)
        eventPayload = [
            "mobile_content_id": content.id,
            "step_id": step.id,
            "section_type": section,
            "element_id": element
        ]
    }
}
