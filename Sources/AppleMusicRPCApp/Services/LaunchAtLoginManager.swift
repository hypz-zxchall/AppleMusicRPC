import Foundation
import ServiceManagement

public enum LaunchAtLoginManager {
    public static var isSupportedBundle: Bool {
        Bundle.main.bundleURL.pathExtension.lowercased() == "app"
    }

    public static func setEnabled(_ enabled: Bool) -> Bool {
        guard isSupportedBundle else { return false }
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return true
        } catch {
            return false
        }
    }

    public static func currentStatusEnabled() -> Bool {
        guard isSupportedBundle else { return false }
        return SMAppService.mainApp.status == .enabled
    }
}
