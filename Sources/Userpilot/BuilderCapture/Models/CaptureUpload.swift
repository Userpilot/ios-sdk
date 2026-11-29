//
//  CaptureUpload.swift
//  Userpilot SDK
//
//  Created by Userpilot on 29/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Describes one prepared capture upload: the session id and the encoded PNG and capture.json bytes.
//

import Foundation

/// One confirmed capture ready to send, held in memory only. It carries no token, URL or per-key fields,
/// so it is safe to keep for Retry; every attempt sends these same bytes under the same session id, and the
/// backend maps the same PNG in a session to the same capture.
internal struct CaptureUpload {

    /// The QR link's `session_id`, sent as the `session_id` text part.
    let sessionID: String

    /// Encoded PNG, sent as the `screenshot` file part.
    let screenshot: Data

    /// Encoded `capture.json`, sent as the `document` file part.
    let document: Data
}
