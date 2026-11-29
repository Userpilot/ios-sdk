//
//  DebugViewController.swift
//  UserpilotSample
//
//  Hub for QA / debug harness screens.
//

import UIKit

final class DebugViewController: BaseViewController {

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let items: [DebugContent] = [
        .onlineQueue,
        .offlineEvents,
        .theme
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Debug"
        setupTable()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        UserpilotManager.shared.screen("debug")
    }

    private func setupTable() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.backgroundColor = SampleAppearance.screenBackground
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    static func newInstance() -> DebugViewController {
        DebugViewController()
    }
}

extension DebugViewController: UITableViewDataSource, UITableViewDelegate {

    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        cell.layoutIfNeeded()
        let screen = "sample.\(String(describing: type(of: self)))"
        cell.assignSampleTargetIdentifiers(prefix: "\(screen).row.\(indexPath.section).\(indexPath.row)")
    }


    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let item = items[indexPath.row]
        var config = cell.defaultContentConfiguration()
        config.text = item.title
        config.image = UIImage(systemName: item.symbolName)
        config.imageProperties.tintColor = SampleAppearance.accentColor
        cell.contentConfiguration = config
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch items[indexPath.row] {
        case .onlineQueue:
            FlowRoutingManager.shared.openViewController(OnlineQueueViewController())
        case .offlineEvents:
            FlowRoutingManager.shared.openViewController(OfflineEventsViewController())
        case .theme:
            FlowRoutingManager.shared.openViewController(ThemeViewController())
        }
    }
}

enum DebugContent {
    case onlineQueue
    case offlineEvents
    case theme

    var title: String {
        switch self {
        case .onlineQueue:
            return "Online queue"
        case .offlineEvents:
            return "Offline events"
        case .theme:
            return "Theme"
        }
    }

    var symbolName: String {
        switch self {
        case .onlineQueue:
            return "arrow.up.circle"
        case .theme:
            return "paintpalette"
        case .offlineEvents:
            return "icloud.slash"
        }
    }
}
