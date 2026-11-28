import Foundation

public enum AppLanguage: String, CaseIterable, Sendable, Codable, Identifiable {
    case system
    case en
    case ru
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ja
    case de
    case es

    public var id: String { rawValue }

    public static let concreteLanguages: [AppLanguage] = [.en, .ru, .zhHans, .zhHant, .ja, .de, .es]

    public var nativeDisplayName: String {
        switch self {
        case .system: return ""
        case .en: return "English"
        case .ru: return "Русский"
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .ja: return "日本語"
        case .de: return "Deutsch"
        case .es: return "Español"
        }
    }

    public func resolved(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard self == .system else { return self }
        return Self.resolveSystemLanguage(preferredLanguages: preferredLanguages)
    }

    public static func resolveSystemLanguage(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for raw in preferredLanguages {
            let tag = raw.lowercased()
            if tag.hasPrefix("zh") {
                if tag.contains("hant") || tag.contains("-tw") || tag.contains("-hk") || tag.contains("-mo") {
                    return .zhHant
                }
                return .zhHans
            }
            if tag.hasPrefix("ru") { return .ru }
            if tag.hasPrefix("ja") { return .ja }
            if tag.hasPrefix("de") { return .de }
            if tag.hasPrefix("es") { return .es }
            if tag.hasPrefix("en") { return .en }
        }
        return .en
    }
}

public struct AppStrings: Sendable {
    public let language: AppLanguage

    public init(language: AppLanguage) {
        self.language = language.resolved()
    }

    public static func current(_ setting: AppLanguage, preferredLanguages: [String] = Locale.preferredLanguages) -> AppStrings {
        AppStrings(language: setting.resolved(preferredLanguages: preferredLanguages))
    }

    // MARK: - Language Picker

    public func languageOptionName(_ option: AppLanguage) -> String {
        if option == .system {
            return systemLanguageLabel
        }
        return option.nativeDisplayName
    }

    public var systemLanguageLabel: String {
        switch language {
        case .en: return "System (Auto)"
        case .ru: return "Системный (Авто)"
        case .zhHans: return "跟随系统（自动）"
        case .zhHant: return "跟隨系統（自動）"
        case .ja: return "システム設定（自動）"
        case .de: return "System (Automatisch)"
        case .es: return "Sistema (Automático)"
        case .system: return "System (Auto)"
        }
    }

    // MARK: - Discord RPC Protocol Strings (<= 32 chars for button)

    public var discordListenButtonLabel: String {
        switch language {
        case .en, .system: return "Listen on Apple Music"
        case .ru: return "Слушать в Apple Music"
        case .zhHans: return "在 Apple Music 收听"
        case .zhHant: return "在 Apple Music 收聽"
        case .ja: return "Apple Musicで聴く"
        case .de: return "In Apple Music anhören"
        case .es: return "Escuchar en Apple Music"
        }
    }

    public var discordPausedTag: String {
        switch language {
        case .en, .system: return "Paused"
        case .ru: return "Пауза"
        case .zhHans: return "已暂停"
        case .zhHant: return "已暫停"
        case .ja: return "一時停止中"
        case .de: return "Pausiert"
        case .es: return "En pausa"
        }
    }

    public var discordListeningHeaderMarkdown: String {
        switch language {
        case .en, .system: return "Listening to **Apple Music**"
        case .ru: return "Слушает **Apple Music**"
        case .zhHans: return "正在收听 **Apple Music**"
        case .zhHant: return "正在收聽 **Apple Music**"
        case .ja: return "**Apple Music** を再生中"
        case .de: return "Hört **Apple Music**"
        case .es: return "Escuchando **Apple Music**"
        }
    }

    public var discordCompactListeningPrefix: String {
        switch language {
        case .en, .system: return "Listening to"
        case .ru: return "Слушает"
        case .zhHans: return "正在收听"
        case .zhHant: return "正在收聽"
        case .ja: return "再生中:"
        case .de: return "Hört"
        case .es: return "Escuchando"
        }
    }

    // MARK: - Main UI

    public var appTitle: String { "Apple Music RPC" }

    public var enableRichPresenceTitle: String {
        switch language {
        case .en, .system: return "Enable Rich Presence"
        case .ru: return "Включить Rich Presence"
        case .zhHans: return "启用 Rich Presence"
        case .zhHant: return "啟用 Rich Presence"
        case .ja: return "Rich Presence を有効にする"
        case .de: return "Rich Presence aktivieren"
        case .es: return "Activar Rich Presence"
        }
    }

    public var settingsButton: String {
        switch language {
        case .en, .system: return "Settings"
        case .ru: return "Настройки"
        case .zhHans: return "设置"
        case .zhHant: return "設定"
        case .ja: return "設定"
        case .de: return "Einstellungen"
        case .es: return "Ajustes"
        }
    }

    public var quitButton: String {
        switch language {
        case .en, .system: return "Quit"
        case .ru: return "Выйти"
        case .zhHans: return "退出"
        case .zhHant: return "結束"
        case .ja: return "終了"
        case .de: return "Beenden"
        case .es: return "Salir"
        }
    }

    public var grantAutomationAccessButton: String {
        switch language {
        case .en, .system: return "Allow Access in macOS Settings"
        case .ru: return "Разрешить доступ в Настройках macOS"
        case .zhHans: return "在 macOS 设置中允许访问"
        case .zhHant: return "在 macOS 設定中允許取用"
        case .ja: return "macOS 設定でアクセスを許可"
        case .de: return "Zugriff in den macOS-Einstellungen erlauben"
        case .es: return "Permitir acceso en Ajustes de macOS"
        }
    }

    public var setClientIDButton: String {
        switch language {
        case .en, .system: return "Set Discord Application ID"
        case .ru: return "Указать Discord Application ID"
        case .zhHans: return "填写 Discord Application ID"
        case .zhHant: return "填寫 Discord Application ID"
        case .ja: return "Discord Application ID を設定"
        case .de: return "Discord Application ID festlegen"
        case .es: return "Configurar Discord Application ID"
        }
    }

    public var autoReconnectHint: String {
        switch language {
        case .en, .system: return "Auto-connecting when Discord starts…"
        case .ru: return "Автоподключение при запуске Discord…"
        case .zhHans: return "检测到 Discord 启动后将自动连接…"
        case .zhHant: return "偵測到 Discord 啟動後將自動連線…"
        case .ja: return "Discord の起動を待機して自動接続します…"
        case .de: return "Automatische Verbindung beim Start von Discord…"
        case .es: return "Conexión automática al iniciar Discord…"
        }
    }

    public var retryButton: String {
        switch language {
        case .en, .system: return "Retry"
        case .ru: return "Повторить"
        case .zhHans: return "重试"
        case .zhHant: return "重試"
        case .ja: return "再試行"
        case .de: return "Wiederholen"
        case .es: return "Reintentar"
        }
    }

    public var openSettingsShort: String {
        switch language {
        case .en, .system: return "Open Settings"
        case .ru: return "Открыть настройки"
        case .zhHans: return "打开设置"
        case .zhHant: return "打開設定"
        case .ja: return "設定を開く"
        case .de: return "Einstellungen öffnen"
        case .es: return "Abrir ajustes"
        }
    }

    // MARK: - Apple Music Card

    public var appleMusicSectionHeader: String { "APPLE MUSIC" }

    public var playbackPlaying: String {
        switch language {
        case .en, .system: return "Playing"
        case .ru: return "Воспроизведение"
        case .zhHans: return "正在播放"
        case .zhHant: return "正在播放"
        case .ja: return "再生中"
        case .de: return "Wiedergabe"
        case .es: return "Reproduciendo"
        }
    }

    public var playbackPaused: String {
        switch language {
        case .en, .system: return "Paused"
        case .ru: return "Пауза"
        case .zhHans: return "已暂停"
        case .zhHant: return "已暫停"
        case .ja: return "一時停止"
        case .de: return "Pausiert"
        case .es: return "En pausa"
        }
    }

    public var unknownArtist: String {
        switch language {
        case .en, .system: return "Unknown Artist"
        case .ru: return "Неизвестный исполнитель"
        case .zhHans: return "未知艺人"
        case .zhHant: return "未知藝人"
        case .ja: return "不明なアーティスト"
        case .de: return "Unbekannter Interpret"
        case .es: return "Artista desconocido"
        }
    }

    public var nothingPlayingTitle: String {
        switch language {
        case .en, .system: return "Nothing Playing"
        case .ru: return "Ничего не воспроизводится"
        case .zhHans: return "当前没有播放曲目"
        case .zhHant: return "目前沒有播放曲目"
        case .ja: return "再生中の曲はありません"
        case .de: return "Nichts wird abgespielt"
        case .es: return "Nada en reproducción"
        }
    }

    public var musicNotRunningTitle: String {
        switch language {
        case .en, .system: return "Apple Music is not running"
        case .ru: return "Apple Music не запущен"
        case .zhHans: return "Apple Music 未运行"
        case .zhHant: return "Apple Music 未執行"
        case .ja: return "Apple Music が起動していません"
        case .de: return "Apple Music läuft nicht"
        case .es: return "Apple Music no está abierto"
        }
    }

    public var openMusicSubtitle: String {
        switch language {
        case .en, .system: return "Open Apple Music and play a track"
        case .ru: return "Откройте Apple Music и запустите трек"
        case .zhHans: return "打开 Apple Music 并播放任意歌曲"
        case .zhHant: return "打開 Apple Music 並播放任意歌曲"
        case .ja: return "Apple Music を開いて曲を再生してください"
        case .de: return "Öffne Apple Music und spiele einen Titel ab"
        case .es: return "Abre Apple Music y reproduce una canción"
        }
    }

    public var openButton: String {
        switch language {
        case .en, .system: return "Open"
        case .ru: return "Открыть"
        case .zhHans: return "打开"
        case .zhHant: return "打開"
        case .ja: return "開く"
        case .de: return "Öffnen"
        case .es: return "Abrir"
        }
    }

    // MARK: - Discord Preview Card

    public var discordPreviewHeader: String {
        switch language {
        case .en, .system: return "DISCORD PREVIEW"
        case .ru: return "ПРЕВЬЮ В DISCORD"
        case .zhHans: return "DISCORD 预览"
        case .zhHant: return "DISCORD 預覽"
        case .ja: return "DISCORD プレビュー"
        case .de: return "DISCORD-VORSCHAU"
        case .es: return "VISTA PREVIA EN DISCORD"
        }
    }

    public var demoBadge: String {
        switch language {
        case .en, .system: return "Demo"
        case .ru: return "Демо"
        case .zhHans: return "演示"
        case .zhHant: return "示範"
        case .ja: return "デモ"
        case .de: return "Demo"
        case .es: return "Demo"
        }
    }

    public var hideDemoButton: String {
        switch language {
        case .en, .system: return "Hide demo"
        case .ru: return "Скрыть демо"
        case .zhHans: return "隐藏演示"
        case .zhHant: return "隱藏示範"
        case .ja: return "デモを隠す"
        case .de: return "Demo ausblenden"
        case .es: return "Ocultar demo"
        }
    }

    public var showDemoButton: String {
        switch language {
        case .en, .system: return "Show demo preview"
        case .ru: return "Показать демо-превью"
        case .zhHans: return "查看演示预览"
        case .zhHant: return "檢視示範預覽"
        case .ja: return "デモプレビューを表示"
        case .de: return "Demo-Vorschau anzeigen"
        case .es: return "Ver vista previa de demo"
        }
    }

    public var togglePreviewThemeHelpDark: String {
        switch language {
        case .en, .system: return "Switch preview to Discord Light theme"
        case .ru: return "Переключить превью на светлую тему Discord"
        case .zhHans: return "切换为 Discord 浅色主题预览"
        case .zhHant: return "切換為 Discord 淺色主題預覽"
        case .ja: return "Discord ライトテーマ表示に切り替え"
        case .de: return "Vorschau auf helles Discord-Design umschalten"
        case .es: return "Cambiar vista previa al tema claro de Discord"
        }
    }

    public var togglePreviewThemeHelpLight: String {
        switch language {
        case .en, .system: return "Switch preview to Discord Dark theme"
        case .ru: return "Переключить превью на тёмную тему Discord"
        case .zhHans: return "切换为 Discord 深色主题预览"
        case .zhHant: return "切換為 Discord 深色主題預覽"
        case .ja: return "Discord ダークテーマ表示に切り替え"
        case .de: return "Vorschau auf dunkles Discord-Design umschalten"
        case .es: return "Cambiar vista previa al tema oscuro de Discord"
        }
    }

    public var hiddenOnPauseBadge: String {
        switch language {
        case .en, .system: return "Hidden on pause"
        case .ru: return "Скрыто на паузе"
        case .zhHans: return "暂停时隐藏"
        case .zhHant: return "暫停時隱藏"
        case .ja: return "一時停止中は非表示"
        case .de: return "Bei Pause ausgeblendet"
        case .es: return "Oculto en pausa"
        }
    }

    public var offBadge: String {
        switch language {
        case .en, .system: return "Off"
        case .ru: return "Выключено"
        case .zhHans: return "已关闭"
        case .zhHant: return "已關閉"
        case .ja: return "オフ"
        case .de: return "Aus"
        case .es: return "Apagado"
        }
    }

    public var memberListPrefix: String {
        switch language {
        case .en, .system: return "In member list:"
        case .ru: return "В списке участников:"
        case .zhHans: return "成员列表中显示:"
        case .zhHant: return "成員列表中顯示:"
        case .ja: return "メンバーリスト表示:"
        case .de: return "In der Mitgliederliste:"
        case .es: return "En la lista de miembros:"
        }
    }

    public var waitingForTrackTitle: String {
        switch language {
        case .en, .system: return "Waiting for Apple Music track"
        case .ru: return "Ожидание трека из Apple Music"
        case .zhHans: return "等待 Apple Music 播放曲目"
        case .zhHant: return "等待 Apple Music 播放曲目"
        case .ja: return "Apple Music の曲を待機中"
        case .de: return "Warte auf Titel aus Apple Music"
        case .es: return "Esperando canción de Apple Music"
        }
    }

    public var waitingForTrackSubtitle: String {
        switch language {
        case .en, .system: return "Play any song to preview how your Discord card will look."
        case .ru: return "Включите любую песню, чтобы увидеть превью карточки в Discord."
        case .zhHans: return "播放任意歌曲即可实时预览 Discord 状态卡片。"
        case .zhHant: return "播放任意歌曲即可即時預覽 Discord 狀態卡片。"
        case .ja: return "曲を再生すると Discord カードのプレビューが表示されます。"
        case .de: return "Spiele einen Song ab, um die Discord-Vorschau zu sehen."
        case .es: return "Reproduce una canción para ver la tarjeta de Discord."
        }
    }

    public var artworkITunesBadge: String {
        switch language {
        case .en, .system: return "iTunes Cover"
        case .ru: return "Обложка iTunes"
        case .zhHans: return "iTunes 封面"
        case .zhHant: return "iTunes 封面"
        case .ja: return "iTunes アートワーク"
        case .de: return "iTunes-Cover"
        case .es: return "Portada de iTunes"
        }
    }

    public var artworkFoundBadge: String {
        switch language {
        case .en, .system: return "Cover Found"
        case .ru: return "Обложка найдена"
        case .zhHans: return "已匹配封面"
        case .zhHant: return "已匹配封面"
        case .ja: return "アートワーク取得済み"
        case .de: return "Cover gefunden"
        case .es: return "Portada encontrada"
        }
    }

    public var artworkNoURLBadge: String {
        switch language {
        case .en, .system: return "No Web Cover"
        case .ru: return "Без URL обложки"
        case .zhHans: return "无网络封面"
        case .zhHant: return "無網路封面"
        case .ja: return "Web画像なし"
        case .de: return "Kein Web-Cover"
        case .es: return "Sin portada web"
        }
    }

    public var openAppleMusicButtonHelp: String {
        switch language {
        case .en, .system: return "Other Discord users can click this button to open the song in Apple Music"
        case .ru: return "Другие пользователи Discord смогут нажать эту кнопку, чтобы открыть трек в Apple Music"
        case .zhHans: return "其他 Discord 用户可点击此按钮在 Apple Music 中收听同款歌曲"
        case .zhHant: return "其他 Discord 使用者可點擊此按鈕在 Apple Music 中收聽同款歌曲"
        case .ja: return "他の Discord ユーザーはこのボタンから Apple Music で曲を開けます"
        case .de: return "Andere Discord-Nutzer können hier klicken, um den Song in Apple Music zu öffnen"
        case .es: return "Otros usuarios de Discord podrán pulsar este botón para abrir la canción en Apple Music"
        }
    }

    // MARK: - Status Summaries

    public var statusDisabledTitle: String {
        switch language {
        case .en, .system: return "Disabled"
        case .ru: return "Отключено"
        case .zhHans: return "已关闭"
        case .zhHant: return "已關閉"
        case .ja: return "無効"
        case .de: return "Deaktiviert"
        case .es: return "Desactivado"
        }
    }

    public var statusDisabledSubtitle: String {
        switch language {
        case .en, .system: return "Turn on the switch to share your music in Discord"
        case .ru: return "Нажмите переключатель, чтобы транслировать статус в Discord"
        case .zhHans: return "打开开关即可在 Discord 中展示正在收听的音乐"
        case .zhHant: return "開啟開關即可在 Discord 中展示正在收聽的音樂"
        case .ja: return "スイッチをオンにすると Discord に再生状態を表示します"
        case .de: return "Schalter aktivieren, um deinen Status in Discord zu teilen"
        case .es: return "Activa el interruptor para mostrar tu música en Discord"
        }
    }

    public var statusNeedsClientIDTitle: String {
        switch language {
        case .en, .system: return "Client ID Required"
        case .ru: return "Нужен Client ID"
        case .zhHans: return "需要 Client ID"
        case .zhHant: return "需要 Client ID"
        case .ja: return "Client ID が必要です"
        case .de: return "Client ID erforderlich"
        case .es: return "Falta Client ID"
        }
    }

    public var statusNeedsClientIDSubtitle: String {
        switch language {
        case .en, .system: return "Enter your Discord Application ID in Settings"
        case .ru: return "Укажите Discord Application ID в настройках"
        case .zhHans: return "请在设置中填写你的 Discord Application ID"
        case .zhHant: return "請在設定中填寫你的 Discord Application ID"
        case .ja: return "設定で Discord Application ID を入力してください"
        case .de: return "Trage deine Discord Application ID in den Einstellungen ein"
        case .es: return "Introduce tu Discord Application ID en Ajustes"
        }
    }

    public var statusAutomationDeniedTitle: String {
        switch language {
        case .en, .system: return "No Access to Apple Music"
        case .ru: return "Нет доступа к Apple Music"
        case .zhHans: return "没有 Apple Music 控制权限"
        case .zhHant: return "沒有 Apple Music 控制權限"
        case .ja: return "Apple Music へのアクセス権がありません"
        case .de: return "Kein Zugriff auf Apple Music"
        case .es: return "Sin acceso a Apple Music"
        }
    }

    public var statusAutomationDeniedSubtitle: String {
        switch language {
        case .en, .system: return "Allow controlling Apple Music in macOS Privacy Settings"
        case .ru: return "Разрешите управление Apple Music в Настройках macOS"
        case .zhHans: return "请在 macOS“隐私与安全性 → 自动化”中允许控制音乐"
        case .zhHant: return "請在 macOS「隱私權與安全性 → 自動化」中允許控制音樂"
        case .ja: return "macOS の「プライバシーとセキュリティ」でミュージックを許可してください"
        case .de: return "Erlaube die Steuerung von Apple Music in den macOS-Einstellungen"
        case .es: return "Permite controlar Apple Music en Ajustes de Privacidad de macOS"
        }
    }

    public var statusMusicReadErrorTitle: String {
        switch language {
        case .en, .system: return "Apple Music Read Error"
        case .ru: return "Ошибка чтения Apple Music"
        case .zhHans: return "读取 Apple Music 失败"
        case .zhHant: return "讀取 Apple Music 失敗"
        case .ja: return "Apple Music の読み取りエラー"
        case .de: return "Apple Music Lesefehler"
        case .es: return "Error al leer Apple Music"
        }
    }

    public var statusConnectingTitle: String {
        switch language {
        case .en, .system: return "Connecting…"
        case .ru: return "Подключение…"
        case .zhHans: return "正在连接…"
        case .zhHant: return "正在連線…"
        case .ja: return "接続中…"
        case .de: return "Verbinden…"
        case .es: return "Conectando…"
        }
    }

    public var statusConnectingSubtitle: String {
        switch language {
        case .en, .system: return "Looking for a running Discord app on this Mac"
        case .ru: return "Ищем запущенный Discord на Mac"
        case .zhHans: return "正在查找 Mac 上运行的 Discord 客户端"
        case .zhHant: return "正在尋找 Mac 上執行的 Discord 用戶端"
        case .ja: return "Mac 上で起動中の Discord を探しています"
        case .de: return "Suche nach laufender Discord-App auf diesem Mac"
        case .es: return "Buscando Discord en ejecución en este Mac"
        }
    }

    public var statusWaitingDiscordTitle: String {
        switch language {
        case .en, .system: return "Waiting for Discord"
        case .ru: return "Ожидание Discord"
        case .zhHans: return "等待 Discord"
        case .zhHant: return "等待 Discord"
        case .ja: return "Discord を待機中"
        case .de: return "Warte auf Discord"
        case .es: return "Esperando a Discord"
        }
    }

    public var statusWaitingDiscordSubtitle: String {
        switch language {
        case .en, .system: return "Launch the Discord desktop app on your Mac"
        case .ru: return "Запустите приложение Discord на компьютере"
        case .zhHans: return "请在电脑上启动 Discord 桌面端"
        case .zhHant: return "請在電腦上啟動 Discord 桌面版"
        case .ja: return "Mac で Discord デスクトップアプリを起動してください"
        case .de: return "Starte die Discord-Desktop-App auf deinem Mac"
        case .es: return "Abre la aplicación de escritorio de Discord en tu Mac"
        }
    }

    public var statusDiscordErrorTitle: String {
        switch language {
        case .en, .system: return "Discord Error"
        case .ru: return "Ошибка Discord"
        case .zhHans: return "Discord 错误"
        case .zhHant: return "Discord 錯誤"
        case .ja: return "Discord エラー"
        case .de: return "Discord-Fehler"
        case .es: return "Error de Discord"
        }
    }

    public func statusConnectedIdleTitle(username: String?) -> String {
        let suffix = username.map { " (\($0))" } ?? ""
        switch language {
        case .en, .system: return "Connected\(suffix)"
        case .ru: return "Подключено\(suffix)"
        case .zhHans: return "已连接\(suffix)"
        case .zhHant: return "已連線\(suffix)"
        case .ja: return "接続済み\(suffix)"
        case .de: return "Verbunden\(suffix)"
        case .es: return "Conectado\(suffix)"
        }
    }

    public func statusConnectedIdleSubtitle(isMusicRunning: Bool) -> String {
        switch language {
        case .en, .system: return isMusicRunning ? "Play a song in Apple Music" : "Waiting for Apple Music to open"
        case .ru: return isMusicRunning ? "Включите трек в Apple Music" : "Ожидание запуска Apple Music"
        case .zhHans: return isMusicRunning ? "在 Apple Music 中播放任意歌曲" : "等待 Apple Music 启动"
        case .zhHant: return isMusicRunning ? "在 Apple Music 中播放任意歌曲" : "等待 Apple Music 啟動"
        case .ja: return isMusicRunning ? "Apple Music で曲を再生してください" : "Apple Music の起動を待機中"
        case .de: return isMusicRunning ? "Spiele einen Titel in Apple Music" : "Warte auf den Start von Apple Music"
        case .es: return isMusicRunning ? "Reproduce una canción en Apple Music" : "Esperando a que se abra Apple Music"
        }
    }

    public var statusPausedHiddenTitle: String { playbackPaused }

    public var statusPausedHiddenSubtitle: String {
        switch language {
        case .en, .system: return "Status hidden in Discord until playback resumes"
        case .ru: return "Статус в Discord скрыт до продолжения воспроизведения"
        case .zhHans: return "暂停期间在 Discord 中隐藏状态，恢复播放后自动显示"
        case .zhHant: return "暫停期間在 Discord 中隱藏狀態，恢復播放後自動顯示"
        case .ja: return "再生を再開するまで Discord のステータスを非表示にします"
        case .de: return "Status in Discord ausgeblendet, bis die Wiedergabe fortgesetzt wird"
        case .es: return "Estado oculto en Discord hasta reanudar la reproducción"
        }
    }

    public func statusActiveTitle(username: String?) -> String {
        let suffix = username.map { " (\($0))" } ?? ""
        switch language {
        case .en, .system: return "Live in Discord\(suffix)"
        case .ru: return "Активно в Discord\(suffix)"
        case .zhHans: return "已在 Discord 同步\(suffix)"
        case .zhHant: return "已在 Discord 同步\(suffix)"
        case .ja: return "Discord で表示中\(suffix)"
        case .de: return "Aktiv in Discord\(suffix)"
        case .es: return "Activo en Discord\(suffix)"
        }
    }

    public func statusActiveSubtitle(isPaused: Bool) -> String {
        if isPaused {
            switch language {
            case .en, .system: return "Showing paused state in Discord"
            case .ru: return "Отображается статус паузы"
            case .zhHans: return "正在显示已暂停状态"
            case .zhHant: return "正在顯示已暫停狀態"
            case .ja: return "一時停止ステータスを表示中"
            case .de: return "Pausiert-Status wird angezeigt"
            case .es: return "Mostrando estado en pausa"
            }
        }
        switch language {
        case .en, .system: return "Track, cover art, and progress synced"
        case .ru: return "Статус и обложка синхронизированы"
        case .zhHans: return "歌曲信息、封面与进度已实时同步"
        case .zhHant: return "歌曲資訊、封面與進度已即時同步"
        case .ja: return "曲情報・ジャケット・再生位置を同期中"
        case .de: return "Titel, Cover und Fortschritt synchronisiert"
        case .es: return "Canción, portada y progreso sincronizados"
        }
    }

    // MARK: - Settings View

    public var settingsWindowTitle: String {
        switch language {
        case .en, .system: return "Discord RPC Settings"
        case .ru: return "Настройки Discord RPC"
        case .zhHans: return "Discord RPC 设置"
        case .zhHant: return "Discord RPC 設定"
        case .ja: return "Discord RPC 設定"
        case .de: return "Discord RPC-Einstellungen"
        case .es: return "Ajustes de Discord RPC"
        }
    }

    public var doneButton: String {
        switch language {
        case .en, .system: return "Done"
        case .ru: return "Готово"
        case .zhHans: return "完成"
        case .zhHant: return "完成"
        case .ja: return "完了"
        case .de: return "Fertig"
        case .es: return "Listo"
        }
    }

    public var clientIDSectionHeader: String { "DISCORD APPLICATION ID" }

    public var clientIDPlaceholder: String {
        switch language {
        case .en, .system: return "e.g. 1234567890123456789"
        case .ru: return "Например: 1234567890123456789"
        case .zhHans: return "例如：1234567890123456789"
        case .zhHant: return "例如：1234567890123456789"
        case .ja: return "例: 1234567890123456789"
        case .de: return "z. B. 1234567890123456789"
        case .es: return "Ej.: 1234567890123456789"
        }
    }

    public var pasteFromClipboardHelp: String {
        switch language {
        case .en, .system: return "Paste from Clipboard"
        case .ru: return "Вставить из буфера обмена"
        case .zhHans: return "从剪贴板粘贴"
        case .zhHant: return "從剪貼簿貼上"
        case .ja: return "クリップボードから貼り付け"
        case .de: return "Aus Zwischenablage einfügen"
        case .es: return "Pegar desde el portapapeles"
        }
    }

    public var clientIDEmptyHint: String {
        switch language {
        case .en, .system: return "Only the numeric Application ID is needed (no bot token)."
        case .ru: return "Нужен только числовой Application ID (токен бота не нужен)."
        case .zhHans: return "只需填写纯数字 Application ID（不需要 Bot Token）。"
        case .zhHant: return "只需填寫純數字 Application ID（不需要 Bot Token）。"
        case .ja: return "数字の Application ID のみ必要です（Bot トークン不要）。"
        case .de: return "Nur die numerische Application ID wird benötigt (kein Bot-Token)."
        case .es: return "Solo hace falta el Application ID numérico (sin token de bot)."
        }
    }

    public var clientIDValidHint: String {
        switch language {
        case .en, .system: return "Valid ID format — ready to connect."
        case .ru: return "Формат ID корректный — готово к подключению."
        case .zhHans: return "ID 格式正确 — 已准备好连接。"
        case .zhHant: return "ID 格式正確 — 已準備好連線。"
        case .ja: return "ID 形式は有効です — 接続できます。"
        case .de: return "Gültiges ID-Format — bereit zur Verbindung."
        case .es: return "Formato de ID válido — listo para conectar."
        }
    }

    public var clientIDInvalidHint: String {
        switch language {
        case .en, .system: return "Expected 17–22 digits with no spaces or letters."
        case .ru: return "Ожидается 17–22 цифры без пробелов и букв."
        case .zhHans: return "应为 17–22 位纯数字，不含空格或字母。"
        case .zhHant: return "應為 17–22 位純數字，不含空格或字母。"
        case .ja: return "スペースや文字を含まない 17〜22 桁の数字を入力してください。"
        case .de: return "17–22 Ziffern ohne Leerzeichen oder Buchstaben erwartet."
        case .es: return "Se esperan de 17 a 22 dígitos sin espacios ni letras."
        }
    }

    public var guideTitle: String {
        switch language {
        case .en, .system: return "How to get it in 30 seconds:"
        case .ru: return "Как получить за 30 секунд:"
        case .zhHans: return "30 秒快速获取步骤："
        case .zhHant: return "30 秒快速取得步驟："
        case .ja: return "30秒で取得する手順："
        case .de: return "So bekommst du die ID in 30 Sekunden:"
        case .es: return "Cómo obtenerlo en 30 segundos:"
        }
    }

    public var guideStep1: String {
        switch language {
        case .en, .system: return "1. Open Discord Developer Portal and click **New Application**."
        case .ru: return "1. Откройте Discord Developer Portal и нажмите **New Application**."
        case .zhHans: return "1. 打开 Discord Developer Portal，点击 **New Application**。"
        case .zhHant: return "1. 開啟 Discord Developer Portal，點擊 **New Application**。"
        case .ja: return "1. Discord Developer Portal を開き **New Application** をクリック。"
        case .de: return "1. Öffne das Discord Developer Portal und klicke auf **New Application**."
        case .es: return "1. Abre el Discord Developer Portal y pulsa **New Application**."
        }
    }

    public var guideStep2: String {
        switch language {
        case .en, .system: return "2. Name it **Apple Music** — your profile will say “Listening to Apple Music”."
        case .ru: return "2. Назовите его **Apple Music** — тогда в профиле будет написано «Слушает Apple Music»."
        case .zhHans: return "2. 将名称设为 **Apple Music**，资料卡片就会显示“正在收听 Apple Music”。"
        case .zhHant: return "2. 將名稱設為 **Apple Music**，個人檔案就會顯示「正在收聽 Apple Music」。"
        case .ja: return "2. 名前を **Apple Music** にすると「Apple Music を再生中」と表示されます。"
        case .de: return "2. Nenne sie **Apple Music** — im Profil erscheint dann „Hört Apple Music“."
        case .es: return "2. Llámala **Apple Music** — en tu perfil aparecerá «Escuchando Apple Music»."
        }
    }

    public var guideStep3: String {
        switch language {
        case .en, .system: return "3. Copy the **Application ID** under **General Information**."
        case .ru: return "3. На вкладке **General Information** скопируйте **Application ID**."
        case .zhHans: return "3. 在 **General Information** 页面复制 **Application ID**。"
        case .zhHant: return "3. 在 **General Information** 頁面複製 **Application ID**。"
        case .ja: return "3. **General Information** タブから **Application ID** をコピーします。"
        case .de: return "3. Kopiere die **Application ID** unter **General Information**."
        case .es: return "3. Copia el **Application ID** en **General Information**."
        }
    }

    public var openDeveloperPortalButton: String {
        switch language {
        case .en, .system: return "Open Discord Developer Portal"
        case .ru: return "Открыть Discord Developer Portal"
        case .zhHans: return "打开 Discord Developer Portal"
        case .zhHant: return "開啟 Discord Developer Portal"
        case .ja: return "Discord Developer Portal を開く"
        case .de: return "Discord Developer Portal öffnen"
        case .es: return "Abrir Discord Developer Portal"
        }
    }

    public var displaySectionHeader: String {
        switch language {
        case .en, .system: return "DISCORD DISPLAY"
        case .ru: return "ОТОБРАЖЕНИЕ В DISCORD"
        case .zhHans: return "DISCORD 显示设置"
        case .zhHant: return "DISCORD 顯示設定"
        case .ja: return "DISCORD 表示設定"
        case .de: return "DISCORD-ANZEIGE"
        case .es: return "VISUALIZACIÓN EN DISCORD"
        }
    }

    public var hideOnPauseTitle: String {
        switch language {
        case .en, .system: return "Hide status when paused"
        case .ru: return "Скрывать статус на паузе"
        case .zhHans: return "暂停时隐藏状态"
        case .zhHant: return "暫停時隱藏狀態"
        case .ja: return "一時停止中はステータスを隠す"
        case .de: return "Status bei Pause ausblenden"
        case .es: return "Ocultar estado al pausar"
        }
    }

    public var hideOnPauseSubtitle: String {
        switch language {
        case .en, .system: return "When disabled, shows a “Paused” label instead"
        case .ru: return "Если выключено, покажет отметку «Пауза»"
        case .zhHans: return "关闭后将在暂停时显示“已暂停”标记"
        case .zhHant: return "關閉後將在暫停時顯示「已暫停」標記"
        case .ja: return "オフの場合は「一時停止中」と表示します"
        case .de: return "Wenn deaktiviert, wird stattdessen „Pausiert“ angezeigt"
        case .es: return "Si se desactiva, muestra la etiqueta «En pausa»"
        }
    }

    public var showListenButtonTitle: String {
        switch language {
        case .en, .system: return "Show “Listen on Apple Music” button"
        case .ru: return "Кнопка «Слушать в Apple Music»"
        case .zhHans: return "显示“在 Apple Music 收听”按钮"
        case .zhHant: return "顯示「在 Apple Music 收聽」按鈕"
        case .ja: return "「Apple Musicで聴く」ボタンを表示"
        case .de: return "Button „In Apple Music anhören“ anzeigen"
        case .es: return "Mostrar botón «Escuchar en Apple Music»"
        }
    }

    public var showListenButtonSubtitle: String {
        switch language {
        case .en, .system: return "Lets friends open the same song (Discord hides clicks on your own button)"
        case .ru: return "Позволяет друзьям открыть этот же трек (свою кнопку в Discord нажать нельзя)"
        case .zhHans: return "让好友一键跳转收听同款歌曲（Discord 限制本人无法点击自己的按钮）"
        case .zhHant: return "讓好友一鍵跳轉收聽同款歌曲（Discord 限制本人無法點擊自己的按鈕）"
        case .ja: return "友達が同じ曲を開けます（Discordの仕様上、自分のボタンはクリックできません）"
        case .de: return "Freunde können denselben Song öffnen (eigene Buttons sind in Discord deaktiviert)"
        case .es: return "Permite abrir la misma canción (Discord desactiva tu propio botón para ti)"
        }
    }

    public var memberListDisplayLabel: String {
        switch language {
        case .en, .system: return "Show in server member list:"
        case .ru: return "В списке участников сервера показывать:"
        case .zhHans: return "在服务器成员列表中显示："
        case .zhHant: return "在伺服器成員列表中顯示："
        case .ja: return "サーバーメンバー一覧に表示："
        case .de: return "In der Server-Mitgliederliste anzeigen:"
        case .es: return "Mostrar en la lista de miembros:"
        }
    }

    public func statusDisplayTypeTitle(_ type: StatusDisplayType) -> String {
        switch type {
        case .appName: return "Apple Music"
        case .artist:
            switch language {
            case .en, .system: return "Artist"
            case .ru: return "Исполнитель"
            case .zhHans: return "艺人"
            case .zhHant: return "藝人"
            case .ja: return "アーティスト"
            case .de: return "Interpret"
            case .es: return "Artista"
            }
        case .track:
            switch language {
            case .en, .system: return "Track"
            case .ru: return "Трек"
            case .zhHans: return "歌曲"
            case .zhHant: return "歌曲"
            case .ja: return "曲名"
            case .de: return "Titel"
            case .es: return "Canción"
            }
        }
    }

    public var smallImageTitle: String {
        switch language {
        case .en, .system: return "Small Icon (Optional)"
        case .ru: return "Маленькая иконка (опционально)"
        case .zhHans: return "小图标（可选）"
        case .zhHant: return "小圖示（可選）"
        case .ja: return "スモールアイコン（任意）"
        case .de: return "Kleines Symbol (Optional)"
        case .es: return "Icono pequeño (Opcional)"
        }
    }

    public var smallImagePlaceholder: String {
        switch language {
        case .en, .system: return "Asset key (e.g. apple_music) or https://..."
        case .ru: return "Ключ ассета (напр. apple_music) или https://..."
        case .zhHans: return "素材名称（如 apple_music）或 https://..."
        case .zhHant: return "素材名稱（如 apple_music）或 https://..."
        case .ja: return "アセット名（例: apple_music）または https://..."
        case .de: return "Asset-Key (z. B. apple_music) oder https://..."
        case .es: return "Clave de asset (ej. apple_music) o https://..."
        }
    }

    public var smallImageHint: String {
        switch language {
        case .en, .system: return "Upload an icon under Rich Presence → Art Assets in the Discord Portal and enter its name."
        case .ru: return "Можно загрузить логотип в Rich Presence → Art Assets в портале Discord и указать его имя."
        case .zhHans: return "可在 Discord Portal 的 Rich Presence → Art Assets 上传图标并填写其名称。"
        case .zhHant: return "可在 Discord Portal 的 Rich Presence → Art Assets 上傳圖示並填寫其名稱。"
        case .ja: return "Discord Portal の Rich Presence → Art Assets にアイコンを登録して名前を指定できます。"
        case .de: return "Lade ein Symbol unter Rich Presence → Art Assets im Discord Portal hoch."
        case .es: return "Sube un icono en Rich Presence → Art Assets en el portal de Discord."
        }
    }

    public var systemSectionHeader: String {
        switch language {
        case .en, .system: return "SYSTEM & LANGUAGE"
        case .ru: return "СИСТЕМА И ЯЗЫК"
        case .zhHans: return "系统与语言"
        case .zhHant: return "系統與語言"
        case .ja: return "システムと言語"
        case .de: return "SYSTEM & SPRACHE"
        case .es: return "SISTEMA E IDIOMA"
        }
    }

    public var languagePickerLabel: String {
        switch language {
        case .en, .system: return "Language"
        case .ru: return "Язык интерфейса"
        case .zhHans: return "界面语言"
        case .zhHant: return "介面語言"
        case .ja: return "表示言語"
        case .de: return "Sprache"
        case .es: return "Idioma"
        }
    }

    public var launchAtLoginTitle: String {
        switch language {
        case .en, .system: return "Launch at macOS login"
        case .ru: return "Запускать при входе в macOS"
        case .zhHans: return "登录 macOS 时自动启动"
        case .zhHant: return "登入 macOS 時自動啟動"
        case .ja: return "macOS ログイン時に自動起動"
        case .de: return "Bei macOS-Anmeldung starten"
        case .es: return "Abrir al iniciar sesión en macOS"
        }
    }

    public func launchAtLoginSubtitle(isAppBundle: Bool) -> String {
        if isAppBundle {
            switch language {
            case .en, .system: return "Starts automatically and stays accessible from the menu bar"
            case .ru: return "Автоматически запускается и остаётся в строке меню"
            case .zhHans: return "开机自动运行并常驻顶部菜单栏"
            case .zhHant: return "開機自動執行並常駐頂部選單列"
            case .ja: return "起動時に自動実行され、メニューバーに常駐します"
            case .de: return "Startet automatisch und bleibt in der Menüleiste"
            case .es: return "Se inicia automáticamente y permanece en la barra de menú"
            }
        }
        switch language {
        case .en, .system: return "Available when running the packaged .app bundle"
        case .ru: return "Доступно при запуске собранного приложения .app"
        case .zhHans: return "仅在运行打包后的 .app 应用时可用"
        case .zhHant: return "僅在執行打包後的 .app 應用時可用"
        case .ja: return "ビルド済みの .app バンドル実行時のみ有効です"
        case .de: return "Verfügbar beim Ausführen des gepackten .app-Bundles"
        case .es: return "Disponible al ejecutar el paquete .app compilado"
        }
    }

    // MARK: - App Menu / Status Bar Menu

    public var menuShowWindow: String {
        switch language {
        case .en, .system: return "Show Window"
        case .ru: return "Показать окно"
        case .zhHans: return "显示窗口"
        case .zhHant: return "顯示視窗"
        case .ja: return "ウィンドウを表示"
        case .de: return "Fenster anzeigen"
        case .es: return "Mostrar ventana"
        }
    }

    public var menuHideWindow: String {
        switch language {
        case .en, .system: return "Hide Window"
        case .ru: return "Скрыть окно"
        case .zhHans: return "隐藏窗口"
        case .zhHant: return "隱藏視窗"
        case .ja: return "ウィンドウを隠す"
        case .de: return "Fenster ausblenden"
        case .es: return "Ocultar ventana"
        }
    }

    public var menuOpenWindow: String {
        switch language {
        case .en, .system: return "Open Apple Music RPC"
        case .ru: return "Открыть Apple Music RPC"
        case .zhHans: return "打开 Apple Music RPC"
        case .zhHant: return "打開 Apple Music RPC"
        case .ja: return "Apple Music RPC を開く"
        case .de: return "Apple Music RPC öffnen"
        case .es: return "Abrir Apple Music RPC"
        }
    }

    public var menuDisableRPC: String {
        switch language {
        case .en, .system: return "Disable Rich Presence"
        case .ru: return "Выключить Rich Presence"
        case .zhHans: return "关闭 Rich Presence"
        case .zhHant: return "關閉 Rich Presence"
        case .ja: return "Rich Presence を無効にする"
        case .de: return "Rich Presence deaktivieren"
        case .es: return "Desactivar Rich Presence"
        }
    }

    public var menuCloseWindow: String {
        switch language {
        case .en, .system: return "Close Window"
        case .ru: return "Закрыть окно"
        case .zhHans: return "关闭窗口"
        case .zhHant: return "關閉視窗"
        case .ja: return "ウィンドウを閉じる"
        case .de: return "Fenster schließen"
        case .es: return "Cerrar ventana"
        }
    }

    public var menuEditTitle: String {
        switch language {
        case .en, .system: return "Edit"
        case .ru: return "Правка"
        case .zhHans: return "编辑"
        case .zhHant: return "編輯"
        case .ja: return "編集"
        case .de: return "Bearbeiten"
        case .es: return "Edición"
        }
    }

    public var menuQuitApp: String {
        switch language {
        case .en, .system: return "Quit Apple Music RPC"
        case .ru: return "Выйти из Apple Music RPC"
        case .zhHans: return "退出 Apple Music RPC"
        case .zhHant: return "結束 Apple Music RPC"
        case .ja: return "Apple Music RPC を終了"
        case .de: return "Apple Music RPC beenden"
        case .es: return "Salir de Apple Music RPC"
        }
    }
}
