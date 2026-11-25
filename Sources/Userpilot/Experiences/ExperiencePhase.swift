//
//  ExperiencePhase.swift
//  Userpilot SDK
//
//  Created by Userpilot on 25/11/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Owned by ExperiencesPublisher: where its one accepted operation is, from acceptance to dismissal, and which
//  moves between those phases are legal.
//

import Foundation

/// The preparation phases of the publisher's one accepted operation, not separate admission gates: the operation
/// holds the UI from acceptance until its final renderer is removed, whatever its phase.
///
/// Pure. The publisher asks `transition(on:)` for every move; an illegal one returns nil, and the publisher logs
/// and ignores it. Each legal move comes from one publisher code path.
internal enum ExperiencePhase: Equatable {

    /// Just accepted, or waiting for a manual fetch's or a QR preview's content.
    case experience
    /// Waiting for the reply to this theme request.
    case theme(ThemeKey)
    /// A display, thank-you or next-segment delay is running.
    case delay
    /// A QR preview's renderer found no free host and waits for one.
    case waitingForHost
    /// A renderer was handed to main and holds the screen.
    case visible
    /// The publisher is closing the visible renderer.
    case dismissing

    /// What happened to the operation.
    enum Event: Equatable {
        /// The experience needs this theme, so the publisher requested it.
        case themeRequested(ThemeKey)
        /// A display, thank-you or next-segment delay started.
        case delayStarted
        /// A renderer was handed to main for presentation.
        case presentationStarted
        /// A QR preview's renderer found no free host.
        case hostUnavailable
        /// The publisher started closing the visible renderer.
        case dismissalStarted
    }

    /// The phase `event` moves this one to, or nil when the move is illegal.
    ///
    /// - A theme is requested for a new experience, or again after an app theme failed.
    /// - A delay starts once content and theme are ready (or a preview's host is back), and after a renderer left
    ///   while the operation continues: a survey's thank-you, or a Flow's next segment.
    /// - Only a running delay presents, only a visible renderer closes or waits for a host.
    func transition(on event: Event) -> ExperiencePhase? {
        switch (self, event) {
        case (.experience, .themeRequested(let key)), (.theme, .themeRequested(let key)):
            return .theme(key)
        case (.experience, .delayStarted), (.theme, .delayStarted),
             (.waitingForHost, .delayStarted), (.visible, .delayStarted):
            return .delay
        case (.delay, .presentationStarted):
            return .visible
        case (.visible, .hostUnavailable):
            return .waitingForHost
        case (.visible, .dismissalStarted):
            return .dismissing
        default:
            return nil
        }
    }

    /// The phase's name for logs, without its theme key.
    var name: String {
        switch self {
        case .experience: return "experience"
        case .theme: return "theme"
        case .delay: return "delay"
        case .waitingForHost: return "waitingForHost"
        case .visible: return "visible"
        case .dismissing: return "dismissing"
        }
    }
}

extension ExperiencePhase.Event {

    /// The event's name for logs, without its theme key.
    var name: String {
        switch self {
        case .themeRequested: return "themeRequested"
        case .delayStarted: return "delayStarted"
        case .presentationStarted: return "presentationStarted"
        case .hostUnavailable: return "hostUnavailable"
        case .dismissalStarted: return "dismissalStarted"
        }
    }
}
