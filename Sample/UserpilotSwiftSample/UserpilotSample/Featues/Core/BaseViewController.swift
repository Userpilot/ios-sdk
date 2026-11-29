//
//  BaseViewController.swift
//  UserpilotSample
//
//  Created by Motasem Hamed on 11/08/2024.
//

import Foundation
import UIKit

class BaseViewController: UIViewController {

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        view.assignSampleTargetIdentifiers(prefix: "sample.\(String(describing: type(of: self)))")
    }


    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = SampleAppearance.screenBackground
    }

    // MARK: - Helper methods
    func close() {
        self.navigationController?.popViewController(animated: true)
    }
}
