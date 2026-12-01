import UIKit

/// The 7-screen navigation shell from the spec: Dashboard, Live Data, Fuel
/// Economy, Diagnostic, Trip Computer, Vehicle Information, Settings.
/// Text-only tab titles are used deliberately — SF Symbols require iOS 13+
/// and this project's minimum deployment target is iOS 12.
///
/// On iPhone the tab bar shows at most five items, so the last three screens
/// sit under UIKit's "More" tab there.
final class RootTabBarController: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()

        // One shared telemetry source for the app's lifetime — Trip
        // Computer must keep accumulating regardless of which tab is
        // visible, and every screen needs to agree on the same stream.
        TelemetryHub.shared.start()

        styleTabBar()
        styleMoreNavigationController()

        viewControllers = [
            wrap(DashboardViewController(), title: "Dashboard"),
            wrap(LiveDataViewController(), title: "Live Data"),
            wrap(FuelEconomyViewController(), title: "Fuel Economy"),
            wrap(DiagnosticViewController(), title: "Diagnostic"),
            wrap(TripComputerViewController(), title: "Trip Computer"),
            wrap(ConnectionViewController(bluetoothManager: .shared), title: "Vehicle Info"),
            wrap(SettingsViewController(), title: "Settings")
        ]
        // The order is fixed; `AppDelegate.rebuildInterface` relies on it.
        customizableViewControllers = []
    }

    private func styleTabBar() {
        tabBar.barStyle = .black
        tabBar.barTintColor = Theme.surface
        tabBar.tintColor = Theme.accent
        tabBar.unselectedItemTintColor = Theme.textTertiary
        tabBar.isTranslucent = false

        // From iOS 15 the tab bar uses `scrollEdgeAppearance` whenever a
        // scroll view below it is scrolled to the end, and that appearance
        // is transparent by default, ignoring `barTintColor`.
        if #available(iOS 13.0, *) {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = Theme.surface
            appearance.shadowColor = Theme.hairline
            for itemAppearance in [appearance.stackedLayoutAppearance,
                                   appearance.inlineLayoutAppearance,
                                   appearance.compactInlineLayoutAppearance] {
                itemAppearance.normal.titleTextAttributes = [.foregroundColor: Theme.textTertiary]
                itemAppearance.normal.iconColor = Theme.textTertiary
                itemAppearance.selected.titleTextAttributes = [.foregroundColor: Theme.accent]
                itemAppearance.selected.iconColor = Theme.accent
            }
            tabBar.standardAppearance = appearance
            if #available(iOS 15.0, *) {
                tabBar.scrollEdgeAppearance = appearance
            }
        }
    }

    private func styleMoreNavigationController() {
        let navigationBar = moreNavigationController.navigationBar
        navigationBar.barStyle = .black
        navigationBar.barTintColor = Theme.surface
        navigationBar.tintColor = Theme.accent
        navigationBar.isTranslucent = false
        navigationBar.titleTextAttributes = [.foregroundColor: Theme.textPrimary]

        if #available(iOS 13.0, *) {
            let appearance = UINavigationBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = Theme.surface
            appearance.shadowColor = Theme.hairline
            appearance.titleTextAttributes = [.foregroundColor: Theme.textPrimary]
            navigationBar.standardAppearance = appearance
            navigationBar.compactAppearance = appearance
            navigationBar.scrollEdgeAppearance = appearance
        }

        // The More list itself is a table view owned by UIKit.
        if let moreList = moreNavigationController.topViewController?.view as? UITableView {
            moreList.backgroundColor = Theme.background
            moreList.separatorColor = Theme.hairline
            moreList.tintColor = Theme.accent
        }
    }

    private func wrap(_ viewController: UIViewController, title: String) -> UIViewController {
        viewController.tabBarItem = UITabBarItem(title: title, image: nil, selectedImage: nil)
        return viewController
    }

    /// The index in `viewControllers` of the screen on show, including one
    /// opened from the More list, where `selectedIndex` is `NSNotFound`.
    var visibleScreenIndex: Int {
        if selectedViewController === moreNavigationController,
           let top = moreNavigationController.topViewController,
           let index = viewControllers?.firstIndex(of: top) {
            return index
        }
        return selectedIndex == NSNotFound ? 0 : selectedIndex
    }

    /// Selects a screen by its index in `viewControllers`, opening it from
    /// the More list when it lives there.
    func showScreen(at index: Int) {
        guard let controllers = viewControllers, controllers.indices.contains(index) else { return }
        selectedViewController = controllers[index]
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var shouldAutorotate: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
}
