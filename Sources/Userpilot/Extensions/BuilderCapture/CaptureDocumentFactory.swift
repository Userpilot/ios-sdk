//
//  CaptureDocumentFactory.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/10/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  Assembles immutable capture metadata from the admitted host.
//

import UIKit

// MARK: - Document Assembly

internal extension CaptureDocument {

    /// Pairs the screenshot and element tree from the same admitted window. Builder maps taps using the
    /// image scale and backing bitmap dimensions. Fractional window sizes, such as in iPad Split View,
    /// round up to whole pixels during rendering.
    ///
    /// The original screen event supplies the suggested display name and excludes analytics-only fields.
    static func make(
        screenshot: UserpilotScreenshot,
        elementTree: ElementNode,
        screen: ScreenPayload
    ) -> CaptureDocument {
        CaptureDocument(
            schemaVersion: CaptureDocument.schemaVersion,
            capturedAt: CaptureDocument.timestamp(for: Date()),
            displayName: "",
            app: CaptureAppInfo(),
            sdk: CaptureSDKInfo(),
            device: CaptureDeviceInfo(),
            screen: CaptureScreenInfo(screen),
            viewport: CaptureViewport(
                size: screenshot.size,
                pixelRatio: screenshot.image.scale,
                safeAreaInsets: screenshot.insets
            ),
            screenshot: CaptureScreenshotInfo(
                pixelWidth: screenshot.image.cgImage?.width,
                pixelHeight: screenshot.image.cgImage?.height,
                logicalSize: screenshot.size,
                scale: screenshot.image.scale
            ),
            elementTree: elementTree
        ).named(screen.title)
    }
}
