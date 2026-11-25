//
//  UPExperienceHostingController+Tooltip.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The anchored host: a Flow's tooltip segment inside the shared experience host. The host only mounts the
//  tooltip's controller; the card, dim, cutout, target tracking, motion and paging stay the tooltip's own.
//

import UIKit

extension UPExperienceHostingController {

    /// A `viewWillAppear` before window attachment must never count as an app screen or cancel the tooltip's
    /// own Flow as navigation.
    override var userpilotIgnoreScreen: Bool { tooltipController != nil }

    /// The tooltip controller for a tooltip segment; nil for every other content.
    static func tooltipController(for content: ExperienceRenderState.Content) -> UPExperienceTooltipController? {
        guard case .tooltip(let model) = content else { return nil }
        return UPExperienceTooltipController(viewModel: model)
    }

    /// An anchored host never claims a touch itself, so a parked tooltip lets the app scroll.
    override func loadView() {
        guard tooltipController != nil else { return super.loadView() }
        view = UPExperienceTooltipPassthroughView()
    }

    /// Adds the tooltip's controller as a child filling the host.
    func mountTooltip(_ tooltip: UPExperienceTooltipController) {
        addChild(tooltip)
        tooltip.view.frame = view.bounds
        tooltip.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(tooltip.view)
        tooltip.didMove(toParent: self)
    }
}
