//
//  CaptureConfirmationViewController+TextField.swift
//  Userpilot SDK
//
//  Created by Userpilot on 02/12/2026.
//  Copyright © 2026 Userpilot. All rights reserved.
//
//  The screen name field: Done closes the keyboard and typing is capped at the display name limit.
//

import UIKit

// MARK: - UITextFieldDelegate

extension CaptureConfirmationViewController: UITextFieldDelegate {

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    /// Caps the name at `maxNameLength` code points, the `display_name` limit; a longer paste is cut.
    func textField(
        _ textField: UITextField,
        shouldChangeCharactersIn range: NSRange,
        replacementString string: String
    ) -> Bool {
        guard let text = textField.text, let range = Range(range, in: text) else { return true }
        let updated = text.replacingCharacters(in: range, with: string)
        guard updated.unicodeScalars.count > CaptureDocument.maxNameLength else { return true }
        textField.text = CaptureDocument.cappedName(updated)
        return false
    }
}
