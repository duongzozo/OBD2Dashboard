import UIKit

/// Vehicle profile, units, warning limits, display and connection preferences,
/// all persisted via `SettingsStore`. The BLE UUIDs stay out of this screen:
/// `CBUUID` traps on an invalid string, so a typo would crash every launch.
final class SettingsViewController: UIViewController {
    private let store = SettingsStore.shared
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let vehicleNameField = SettingsViewController.makeTextField()
    private let displacementField = SettingsViewController.makeTextField(keyboard: .decimalPad)
    private let fuelTypeSegment = UISegmentedControl(items: VehicleProfile.FuelType.allCases.map { $0.displayName })
    private let speedUnitSegment = UISegmentedControl(items: SpeedUnit.allCases.map { $0.symbol })
    private let temperatureUnitSegment = UISegmentedControl(items: TemperatureUnit.allCases.map { $0.symbol })
    private let nightModeSwitch = UISwitch()
    private let powerSaveSwitch = UISwitch()
    private let autoReconnectSwitch = UISwitch()
    private let coolantWarningField = SettingsViewController.makeTextField(keyboard: .decimalPad)
    private let voltageLowField = SettingsViewController.makeTextField(keyboard: .decimalPad)
    private let voltageHighField = SettingsViewController.makeTextField(keyboard: .decimalPad)
    private let speedWarningField = SettingsViewController.makeTextField(keyboard: .decimalPad)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.background
        title = "Settings"

        // The decimal pad has no return key: tapping away is how editing ends.
        let dismissKeyboard = UITapGestureRecognizer(target: self, action: #selector(endEditing))
        dismissKeyboard.cancelsTouchesInView = false
        view.addGestureRecognizer(dismissKeyboard)

        buildLayout()
        loadFromStore()
        observeKeyboard()
    }

    private static func makeTextField(keyboard: UIKeyboardType = .default) -> UITextField {
        let field = UITextField()
        field.borderStyle = .roundedRect
        field.keyboardType = keyboard
        field.textColor = Theme.textPrimary
        field.backgroundColor = Theme.surfaceElevated
        return field
    }

    private func section(title: String, rows: [UIView]) -> UIView {
        let header = UILabel()
        header.text = title.uppercased()
        header.font = Theme.labelFont(size: 13, weight: .bold)
        header.textColor = Theme.accent

        let card = UIStackView(arrangedSubviews: rows)
        card.axis = .vertical
        card.spacing = 12
        card.isLayoutMarginsRelativeArrangement = true
        card.layoutMargins = UIEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        card.backgroundColor = Theme.surface
        card.layer.cornerRadius = 12

        let wrapper = UIStackView(arrangedSubviews: [header, card])
        wrapper.axis = .vertical
        wrapper.spacing = 8
        return wrapper
    }

    private func labeledRow(_ label: String, _ control: UIView) -> UIView {
        let labelView = UILabel()
        labelView.text = label
        labelView.font = Theme.labelFont(size: 14)
        labelView.textColor = Theme.textSecondary
        labelView.numberOfLines = 0
        labelView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // A long label wraps; the control keeps its full size.
        labelView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [labelView, control])
        row.axis = .horizontal
        row.spacing = 12
        row.alignment = .center
        return row
    }

    private func buildLayout() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        scrollView.keyboardDismissMode = .onDrag

        let margin = Theme.metric(40, compact: 20)
        let verticalMargin = Theme.metric(24, compact: 12)
        contentStack.axis = .vertical
        contentStack.spacing = Theme.metric(20, compact: 14)
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)
        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: verticalMargin),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -verticalMargin),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: margin),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -margin),
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -2 * margin)
        ])

        for segment in [fuelTypeSegment, speedUnitSegment, temperatureUnitSegment] {
            segment.addTarget(self, action: #selector(valuesChanged), for: .valueChanged)
        }
        for toggle in [nightModeSwitch, powerSaveSwitch, autoReconnectSwitch] {
            toggle.addTarget(self, action: #selector(valuesChanged), for: .valueChanged)
        }
        for field in [vehicleNameField, displacementField, coolantWarningField,
                      voltageLowField, voltageHighField, speedWarningField] {
            field.addTarget(self, action: #selector(valuesChanged), for: .editingDidEnd)
        }
        for field in [coolantWarningField, voltageLowField, voltageHighField, speedWarningField] {
            field.widthAnchor.constraint(equalToConstant: 120).isActive = true
        }
        for field in [vehicleNameField, displacementField] {
            field.widthAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true
        }

        contentStack.addArrangedSubview(section(title: "Vehicle Profile", rows: [
            labeledRow("Vehicle Name", vehicleNameField),
            labeledRow("Engine Displacement (L)", displacementField),
            labeledRow("Fuel Type", fuelTypeSegment)
        ]))

        contentStack.addArrangedSubview(section(title: "Units", rows: [
            labeledRow("Speed Unit", speedUnitSegment),
            labeledRow("Temperature Unit", temperatureUnitSegment)
        ]))

        contentStack.addArrangedSubview(section(title: "Warning Limits", rows: [
            labeledRow("Coolant High (°C)", coolantWarningField),
            labeledRow("Battery Voltage Low (V)", voltageLowField),
            labeledRow("Battery Voltage High (V)", voltageHighField),
            labeledRow("Speed High (km/h)", speedWarningField)
        ]))

        contentStack.addArrangedSubview(section(title: "Display", rows: [
            labeledRow("Night Mode", nightModeSwitch),
            labeledRow("Power Save (slower updates, screen may sleep)", powerSaveSwitch)
        ]))

        contentStack.addArrangedSubview(section(title: "Connection", rows: [
            labeledRow("Reconnect to Last Adapter Automatically", autoReconnectSwitch)
        ]))
    }

    private func loadFromStore() {
        let settings = store.settings.value
        vehicleNameField.text = settings.vehicleProfile.name
        displacementField.text = String(settings.vehicleProfile.engineDisplacementLiters)
        if let index = VehicleProfile.FuelType.allCases.firstIndex(of: settings.vehicleProfile.fuelType) {
            fuelTypeSegment.selectedSegmentIndex = index
        }
        if let index = SpeedUnit.allCases.firstIndex(of: settings.speedUnit) {
            speedUnitSegment.selectedSegmentIndex = index
        }
        if let index = TemperatureUnit.allCases.firstIndex(of: settings.temperatureUnit) {
            temperatureUnitSegment.selectedSegmentIndex = index
        }
        nightModeSwitch.isOn = settings.nightModeEnabled
        powerSaveSwitch.isOn = settings.powerSaveModeEnabled
        autoReconnectSwitch.isOn = settings.autoReconnectEnabled
        coolantWarningField.text = String(settings.coolantWarningCelsius)
        voltageLowField.text = String(settings.voltageWarningLow)
        voltageHighField.text = String(settings.voltageWarningHigh)
        speedWarningField.text = String(settings.speedWarningKmh)
    }

    // MARK: - Keyboard

    /// Keeps the field being edited above the keyboard. In landscape on an
    /// iPhone the keyboard covers most of the screen.
    private func observeKeyboard() {
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardFrameChanged(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)),
                                               name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    @objc private func keyboardFrameChanged(_ notification: Notification) {
        guard let frame = (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue,
              let window = view.window else { return }
        let keyboardInView = view.convert(frame, from: window.screen.coordinateSpace)
        let overlap = max(0, scrollView.frame.maxY - keyboardInView.minY)
        scrollView.contentInset.bottom = overlap
        scrollView.scrollIndicatorInsets.bottom = overlap

        if let field = [vehicleNameField, displacementField, coolantWarningField,
                        voltageLowField, voltageHighField, speedWarningField].first(where: { $0.isFirstResponder }) {
            let target = field.convert(field.bounds, to: scrollView).insetBy(dx: 0, dy: -12)
            scrollView.scrollRectToVisible(target, animated: true)
        }
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        scrollView.contentInset.bottom = 0
        scrollView.scrollIndicatorInsets.bottom = 0
    }

    @objc private func endEditing() {
        view.endEditing(true)
    }

    @objc private func valuesChanged() {
        let nightModeChanged = nightModeSwitch.isOn != store.settings.value.nightModeEnabled

        store.update { settings in
            settings.vehicleProfile.name = vehicleNameField.text?.isEmpty == false
                ? vehicleNameField.text! : settings.vehicleProfile.name
            if let displacement = Double(displacementField.text ?? "") {
                settings.vehicleProfile.engineDisplacementLiters = displacement
            }
            let fuelType = VehicleProfile.FuelType.allCases[fuelTypeSegment.selectedSegmentIndex]
            if fuelType != settings.vehicleProfile.fuelType {
                settings.vehicleProfile.fuelType = fuelType
                settings.vehicleProfile.airFuelRatio = fuelType.defaultAirFuelRatio
                settings.vehicleProfile.fuelDensityGramsPerLiter = fuelType.defaultFuelDensityGramsPerLiter
            }
            settings.speedUnit = SpeedUnit.allCases[speedUnitSegment.selectedSegmentIndex]
            settings.temperatureUnit = TemperatureUnit.allCases[temperatureUnitSegment.selectedSegmentIndex]
            settings.nightModeEnabled = nightModeSwitch.isOn
            settings.powerSaveModeEnabled = powerSaveSwitch.isOn
            settings.autoReconnectEnabled = autoReconnectSwitch.isOn
            if let value = Double(coolantWarningField.text ?? "") { settings.coolantWarningCelsius = value }
            if let value = Double(voltageLowField.text ?? "") { settings.voltageWarningLow = value }
            if let value = Double(voltageHighField.text ?? "") { settings.voltageWarningHigh = value }
            if let value = Double(speedWarningField.text ?? "") { settings.speedWarningKmh = value }
        }

        if nightModeChanged {
            Theme.isNightMode = nightModeSwitch.isOn
            // Colors are read when views are built, so a new palette needs new views.
            // Deferred because this control is about to be torn down.
            DispatchQueue.main.async {
                (UIApplication.shared.delegate as? AppDelegate)?.rebuildInterface()
            }
        }
    }
}
