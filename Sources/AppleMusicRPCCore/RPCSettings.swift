import Foundation

public enum StatusDisplayType: Int, CaseIterable, Sendable, Codable, Identifiable {
    case appName = 0
    case artist = 1
    case track = 2

    public var id: Int { rawValue }
}

public enum DiscordThemeStyle: String, CaseIterable, Sendable, Codable, Identifiable {
    case dark
    case light

    public var id: String { rawValue }
}

public struct RPCPreferences: Sendable, Equatable {
    public var isEnabled: Bool
    public var clientID: String
    public var hideOnPause: Bool
    public var showListenButton: Bool
    public var statusDisplayType: StatusDisplayType
    public var smallImageKey: String
    public var discordPreviewTheme: DiscordThemeStyle
    public var launchAtLogin: Bool
    public var language: AppLanguage

    public init(
        isEnabled: Bool = false,
        clientID: String = "",
        hideOnPause: Bool = true,
        showListenButton: Bool = true,
        statusDisplayType: StatusDisplayType = .appName,
        smallImageKey: String = "",
        discordPreviewTheme: DiscordThemeStyle = .dark,
        launchAtLogin: Bool = false,
        language: AppLanguage = .system
    ) {
        self.isEnabled = isEnabled
        self.clientID = clientID
        self.hideOnPause = hideOnPause
        self.showListenButton = showListenButton
        self.statusDisplayType = statusDisplayType
        self.smallImageKey = smallImageKey
        self.discordPreviewTheme = discordPreviewTheme
        self.launchAtLogin = launchAtLogin
        self.language = language
    }

    public var normalizedClientID: String {
        clientID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var hasValidClientIDFormat: Bool {
        let trimmed = normalizedClientID
        guard trimmed.count >= 17 && trimmed.count <= 22 else { return false }
        return trimmed.allSatisfy(\.isASCII) && trimmed.allSatisfy(\.isNumber)
    }

    public var strings: AppStrings {
        AppStrings.current(language)
    }
}

public enum RPCPreferencesStorage {
    private enum Keys {
        static let isEnabled = "rpc.isEnabled"
        static let clientID = "rpc.clientID"
        static let hideOnPause = "rpc.hideOnPause"
        static let showListenButton = "rpc.showListenButton"
        static let statusDisplayType = "rpc.statusDisplayType"
        static let smallImageKey = "rpc.smallImageKey"
        static let discordPreviewTheme = "rpc.discordPreviewTheme"
        static let launchAtLogin = "rpc.launchAtLogin"
        static let language = "rpc.language"
    }

    public static func load(from defaults: UserDefaults = .standard) -> RPCPreferences {
        let isEnabled = defaults.object(forKey: Keys.isEnabled) as? Bool ?? false
        let clientID = defaults.string(forKey: Keys.clientID) ?? ""
        let hideOnPause = defaults.object(forKey: Keys.hideOnPause) as? Bool ?? true
        let showListenButton = defaults.object(forKey: Keys.showListenButton) as? Bool ?? true
        let displayRaw = defaults.object(forKey: Keys.statusDisplayType) as? Int ?? StatusDisplayType.appName.rawValue
        let statusDisplayType = StatusDisplayType(rawValue: displayRaw) ?? .appName
        let smallImageKey = defaults.string(forKey: Keys.smallImageKey) ?? ""
        let themeRaw = defaults.string(forKey: Keys.discordPreviewTheme) ?? DiscordThemeStyle.dark.rawValue
        let theme = DiscordThemeStyle(rawValue: themeRaw) ?? .dark
        let launchAtLogin = defaults.object(forKey: Keys.launchAtLogin) as? Bool ?? false
        let langRaw = defaults.string(forKey: Keys.language) ?? AppLanguage.system.rawValue
        let language = AppLanguage(rawValue: langRaw) ?? .system

        return RPCPreferences(
            isEnabled: isEnabled,
            clientID: clientID,
            hideOnPause: hideOnPause,
            showListenButton: showListenButton,
            statusDisplayType: statusDisplayType,
            smallImageKey: smallImageKey,
            discordPreviewTheme: theme,
            launchAtLogin: launchAtLogin,
            language: language
        )
    }

    public static func save(_ prefs: RPCPreferences, to defaults: UserDefaults = .standard) {
        defaults.set(prefs.isEnabled, forKey: Keys.isEnabled)
        defaults.set(prefs.normalizedClientID, forKey: Keys.clientID)
        defaults.set(prefs.hideOnPause, forKey: Keys.hideOnPause)
        defaults.set(prefs.showListenButton, forKey: Keys.showListenButton)
        defaults.set(prefs.statusDisplayType.rawValue, forKey: Keys.statusDisplayType)
        defaults.set(prefs.smallImageKey.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Keys.smallImageKey)
        defaults.set(prefs.discordPreviewTheme.rawValue, forKey: Keys.discordPreviewTheme)
        defaults.set(prefs.launchAtLogin, forKey: Keys.launchAtLogin)
        defaults.set(prefs.language.rawValue, forKey: Keys.language)
    }
}
