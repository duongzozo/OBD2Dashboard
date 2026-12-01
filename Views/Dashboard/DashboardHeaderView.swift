import UIKit

/// Dashboard header: logo, Bluetooth status, ECU status, vehicle name, clock.
final class DashboardHeaderView: UIView {
    private let logoLabel = UILabel()
    private let vehicleNameLabel = UILabel()
    let bluetoothStatusPill = StatusPillView()
    let ecuStatusPill = StatusPillView()
    private let clockLabel = UILabel()

    init() {
        super.init(frame: .zero)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        backgroundColor = Theme.surface

        logoLabel.text = "OBD-II  DASHBOARD PRO"
        logoLabel.font = Theme.labelFont(size: Theme.metric(15, compact: 13), weight: .bold)
        logoLabel.textColor = Theme.accent

        vehicleNameLabel.font = Theme.labelFont(size: Theme.metric(13, compact: 11), weight: .regular)
        vehicleNameLabel.textColor = Theme.textSecondary

        clockLabel.font = Theme.digitFont(size: Theme.metric(18, compact: 15), weight: .semibold)
        clockLabel.textColor = Theme.textPrimary

        let leftStack = UIStackView(arrangedSubviews: [logoLabel, vehicleNameLabel])
        leftStack.axis = .vertical
        leftStack.alignment = .leading
        leftStack.spacing = 2

        let statusStack = UIStackView(arrangedSubviews: [bluetoothStatusPill, ecuStatusPill, clockLabel])
        statusStack.axis = .horizontal
        statusStack.alignment = .center
        statusStack.spacing = Theme.metric(10, compact: 6)
        // On a narrow screen the vehicle name gives way before the status.
        leftStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        vehicleNameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [leftStack, UIView(), statusStack])
        row.axis = .horizontal
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        let hairline = UIView()
        hairline.backgroundColor = Theme.hairline
        hairline.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hairline)

        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            row.topAnchor.constraint(equalTo: topAnchor, constant: Theme.metric(10, compact: 5)),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Theme.metric(10, compact: 5)),

            hairline.leadingAnchor.constraint(equalTo: leadingAnchor),
            hairline.trailingAnchor.constraint(equalTo: trailingAnchor),
            hairline.bottomAnchor.constraint(equalTo: bottomAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 1)
        ])
    }

    func update(vehicleName: String, clockText: String) {
        vehicleNameLabel.text = vehicleName
        clockLabel.text = clockText
    }
}
