import UIKit

/// Scan/connect screen for the real ELM327 BLE adapter. This is what the
/// user uses to verify the adapter actually connects — if the configured
/// service/characteristic UUIDs (Settings) don't match the real hardware,
/// `BLETransport` surfaces that as a clear `.error` here instead of
/// silently failing.
final class ConnectionViewController: UIViewController {
    private let bluetoothManager: BluetoothManager
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let statusPill = StatusPillView()
    private let scanButton = UIButton(type: .system)
    private let copyLogButton = UIButton(type: .system)
    /// On-device BLE log. The build runs sideloaded on an iPad with no
    /// debugger attached, so this panel is the only practical way to read
    /// `CBManagerState` transitions and `didDiscover` traffic while
    /// standing at the car.
    private let logTextView = UITextView()
    private let vehicleInfoLabel = UILabel()
    private var devices: [DiscoveredPeripheral] = []

    init(bluetoothManager: BluetoothManager) {
        self.bluetoothManager = bluetoothManager
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Connect Adapter"
        view.backgroundColor = Theme.background
        buildLayout()
        bind()
    }

    private func buildLayout() {
        statusPill.translatesAutoresizingMaskIntoConstraints = false

        scanButton.setTitle("Scan for Adapters", for: .normal)
        scanButton.setTitleColor(Theme.background, for: .normal)
        scanButton.backgroundColor = Theme.accent
        scanButton.layer.cornerRadius = 8
        scanButton.titleLabel?.font = Theme.labelFont(size: Theme.metric(15, compact: 14), weight: .bold)
        scanButton.contentEdgeInsets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
        scanButton.translatesAutoresizingMaskIntoConstraints = false
        scanButton.addTarget(self, action: #selector(scanTapped), for: .touchUpInside)

        copyLogButton.setTitle("Copy Log", for: .normal)
        copyLogButton.setTitleColor(Theme.textSecondary, for: .normal)
        copyLogButton.titleLabel?.font = Theme.labelFont(size: 13, weight: .regular)
        copyLogButton.translatesAutoresizingMaskIntoConstraints = false
        copyLogButton.addTarget(self, action: #selector(copyLogTapped), for: .touchUpInside)

        vehicleInfoLabel.font = Theme.labelFont(size: 13)
        vehicleInfoLabel.textColor = Theme.textSecondary
        vehicleInfoLabel.numberOfLines = 0
        vehicleInfoLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(vehicleInfoLabel)

        tableView.backgroundColor = .clear
        tableView.separatorColor = Theme.hairline
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        logTextView.isEditable = false
        logTextView.backgroundColor = Theme.surface
        logTextView.textColor = Theme.textSecondary
        logTextView.font = UIFont(name: "Menlo", size: 10) ?? UIFont.systemFont(ofSize: 10)
        logTextView.layer.cornerRadius = 8
        logTextView.translatesAutoresizingMaskIntoConstraints = false

        let topRow = UIStackView(arrangedSubviews: [scanButton, statusPill, copyLogButton])
        topRow.axis = .horizontal
        topRow.spacing = 16
        topRow.alignment = .center
        topRow.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topRow)
        view.addSubview(tableView)
        view.addSubview(logTextView)

        let edge = Theme.metric(24, compact: 12)
        let gap = Theme.metric(12, compact: 8)
        NSLayoutConstraint.activate([
            topRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: Theme.metric(20, compact: 10)),
            topRow.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: edge),
            topRow.trailingAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -edge),

            // Device list on the left, live BLE log on the right — the
            // screen is landscape-locked, so a side-by-side split keeps
            // both readable without scrolling between them.
            vehicleInfoLabel.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: gap),
            vehicleInfoLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: edge),
            vehicleInfoLabel.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -edge),

            tableView.topAnchor.constraint(equalTo: vehicleInfoLabel.bottomAnchor, constant: gap),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: edge),
            tableView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.38),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            logTextView.topAnchor.constraint(equalTo: tableView.topAnchor),
            logTextView.leadingAnchor.constraint(equalTo: tableView.trailingAnchor, constant: 16),
            logTextView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -edge),
            logTextView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -gap)
        ])
    }

    private func bind() {
        bluetoothManager.connectionState.observe { [weak self] state in
            self?.statusPill.update(for: state)
            let isConnected = state == .connected
            self?.scanButton.setTitle(isConnected ? "Disconnect" : "Scan for Adapters", for: .normal)
        }
        TelemetryHub.shared.vehicleInfo.observe { [weak self] info in
            self?.vehicleInfoLabel.text = [
                "Adapter: \(info.adapterVersion ?? "--")",
                "Protocol: \(info.protocolName ?? "--")",
                "VIN: \(info.vin ?? "--")"
            ].joined(separator: "     ")
        }
        bluetoothManager.discoveredDevices.observe { [weak self] devices in
            self?.devices = devices
            self?.tableView.reloadData()
        }
        BLELog.shared.entries.observe { [weak self] entries in
            self?.renderLog(entries)
        }
    }

    private func renderLog(_ entries: [String]) {
        logTextView.text = entries.joined(separator: "\n")
        // Keep the newest line visible — during a scan the interesting
        // entry is always the one that just arrived.
        let end = NSRange(location: (logTextView.text as NSString).length, length: 0)
        logTextView.scrollRangeToVisible(end)
    }

    @objc private func scanTapped() {
        if bluetoothManager.connectionState.value == .connected {
            bluetoothManager.disconnect()
        } else {
            bluetoothManager.scan()
        }
    }

    @objc private func copyLogTapped() {
        UIPasteboard.general.string = BLELog.shared.plainText
        copyLogButton.setTitle("Copied", for: .normal)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.copyLogButton.setTitle("Copy Log", for: .normal)
        }
    }
}

extension ConnectionViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        devices.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "device") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "device")
        let device = devices[indexPath.row]
        cell.backgroundColor = .clear
        cell.textLabel?.textColor = Theme.textPrimary
        cell.textLabel?.text = device.name
        cell.detailTextLabel?.textColor = Theme.textSecondary
        if let rssi = device.signalStrength {
            cell.detailTextLabel?.text = "RSSI: \(rssi) dBm"
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        bluetoothManager.connect(to: devices[indexPath.row].id)
    }
}
