import UIKit

/// Real Phase 5 diagnostic screen: scan stored/pending/permanent DTCs,
/// show description/group/status, and clear with the mandatory
/// confirm-before-clear + re-read-to-verify flow (spec §7). Never clears
/// automatically, and never claims a fault is "fixed" just because its
/// code disappeared after clearing.
final class DiagnosticViewController: UIViewController {
    private lazy var engine = DiagnosticEngine()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var entries: [DTCEntry] = []

    private let scanStoredButton = UIButton(type: .system)
    private let scanPendingButton = UIButton(type: .system)
    private let scanPermanentButton = UIButton(type: .system)
    private let clearButton = UIButton(type: .system)
    private let statusLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        title = "Diagnostic"
        buildLayout()
    }

    private func makeButton(_ title: String, color: UIColor = Theme.accent) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(Theme.background, for: .normal)
        button.backgroundColor = color
        button.layer.cornerRadius = 8
        button.titleLabel?.font = Theme.labelFont(size: Theme.metric(13, compact: 12), weight: .bold)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.75
        let inset = Theme.metric(12, compact: 8)
        button.contentEdgeInsets = UIEdgeInsets(top: 8, left: inset, bottom: 8, right: inset)
        return button
    }

    private func buildLayout() {
        statusLabel.font = Theme.labelFont(size: Theme.metric(13, compact: 12))
        statusLabel.numberOfLines = 2
        statusLabel.textColor = Theme.textSecondary
        statusLabel.text = "No scan performed yet."

        let stored = makeButton("Scan Stored (03)")
        let pending = makeButton("Scan Pending (07)")
        let permanent = makeButton("Scan Permanent (0A)")
        let clear = makeButton("Clear DTCs (04)", color: Theme.danger)
        stored.addTarget(self, action: #selector(scanStoredTapped), for: .touchUpInside)
        pending.addTarget(self, action: #selector(scanPendingTapped), for: .touchUpInside)
        permanent.addTarget(self, action: #selector(scanPermanentTapped), for: .touchUpInside)
        clear.addTarget(self, action: #selector(clearTapped), for: .touchUpInside)

        let buttonsRow = UIStackView(arrangedSubviews: [stored, pending, permanent, clear])
        buttonsRow.axis = .horizontal
        buttonsRow.spacing = Theme.metric(10, compact: 6)
        buttonsRow.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.separatorColor = Theme.hairline
        tableView.dataSource = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(buttonsRow)
        view.addSubview(statusLabel)
        view.addSubview(tableView)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        let edge = Theme.metric(24, compact: 12)
        NSLayoutConstraint.activate([
            buttonsRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: Theme.metric(20, compact: 10)),
            buttonsRow.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: edge),
            buttonsRow.trailingAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -edge),

            statusLabel.topAnchor.constraint(equalTo: buttonsRow.bottomAnchor, constant: 10),
            statusLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: edge),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -edge),

            tableView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 10),
            tableView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: edge),
            tableView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -edge),
            tableView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
    }

    private func runScan(_ scan: @escaping (@escaping (Result<[DTCEntry], DiagnosticEngine.ScanError>) -> Void) -> Void, label: String) {
        statusLabel.text = "Scanning (\(label))..."
        scan { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let found):
                self.entries = found
                self.statusLabel.text = found.isEmpty ? "\(label): no codes found." : "\(label): \(found.count) code(s) found."
            case .failure(let error):
                self.entries = []
                self.statusLabel.text = "\(label) scan failed. \(error.message)"
            }
            self.tableView.reloadData()
        }
    }

    @objc private func scanStoredTapped() { runScan(engine.scanStored, label: "Stored") }
    @objc private func scanPendingTapped() { runScan(engine.scanPending, label: "Pending") }
    @objc private func scanPermanentTapped() { runScan(engine.scanPermanent, label: "Permanent") }

    @objc private func clearTapped() {
        let alert = UIAlertController(
            title: "Clear Diagnostic Trouble Codes?",
            message: "Only clear codes while the vehicle is parked safely. Clearing a code does NOT mean the underlying fault is fixed — it only resets the stored record. The code may return if the fault is still present.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Clear Codes", style: .destructive) { [weak self] _ in
            self?.performClear()
        })
        present(alert, animated: true)
    }

    private func performClear() {
        statusLabel.text = "Clearing..."
        engine.clearDTCs { [weak self] success in
            guard let self = self else { return }
            guard success else {
                self.statusLabel.text = "The ECU did not confirm the clear. Many vehicles only allow it with the ignition on and the engine off."
                return
            }
            // Re-read to verify, per spec §7 — never just assume success.
            self.statusLabel.text = "Cleared. Re-reading stored codes to verify..."
            self.engine.scanStored { [weak self] result in
                guard let self = self else { return }
                switch result {
                case .success(let remaining):
                    self.entries = remaining
                    self.statusLabel.text = remaining.isEmpty
                        ? "Stored codes cleared and verified empty. This does not guarantee the fault is fixed."
                        : "\(remaining.count) stored code(s) still present after clear."
                case .failure(let error):
                    self.entries = []
                    self.statusLabel.text = "Clear was accepted, but it could not be verified. \(error.message)"
                }
                self.tableView.reloadData()
            }
        }
    }
}

extension DiagnosticViewController: UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        entries.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "dtc") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "dtc")
        let entry = entries[indexPath.row]
        let info = DTCLibrary.info(for: entry.code)
        cell.backgroundColor = .clear
        cell.textLabel?.textColor = Theme.textPrimary
        cell.textLabel?.text = "\(entry.code) — \(info.description)"
        cell.detailTextLabel?.textColor = Theme.textSecondary
        cell.detailTextLabel?.text = "\(info.group)"
        return cell
    }
}
