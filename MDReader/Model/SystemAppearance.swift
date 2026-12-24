import AppKit
import Observation

/// Whether macOS itself is in Dark Mode, whatever appearance the app's own
/// windows were given. The Auto theme follows this.
@MainActor
@Observable
final class SystemAppearance {
    static let shared = SystemAppearance()

    private(set) var isDark = SystemAppearance.readIsDark()

    private init() {
        // Posted when Dark Mode is switched, by hand or by the Auto schedule.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.isDark = Self.readIsDark() }
        }
    }

    private static func readIsDark() -> Bool {
        UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
    }
}
