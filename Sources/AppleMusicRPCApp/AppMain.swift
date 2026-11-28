import AppKit
import Darwin
import SwiftUI
import AppleMusicRPCCore

@main
struct AppleMusicRPCEntry {
    static func main() {
        signal(SIGPIPE, SIG_IGN)
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let coordinator = RichPresenceCoordinator()
    private var mainWindow: NSWindow?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.onLanguageChanged = { [weak self] in
            self?.setupMainMenu()
        }
        setupMainMenu()
        setupStatusBarItem()
        setupMainWindow()
        coordinator.start()
        showMainWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showMainWindow()
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.prepareForTermination()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    // MARK: - Window & Menu Bar Setup

    private func setupMainWindow() {
        let rootView = MainPopoverView(coordinator: coordinator) { [weak self] in
            self?.quitApplication()
        }

        let hostingController = NSHostingController(rootView: rootView)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 394, height: 590),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Apple Music RPC"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentViewController = hostingController
        window.delegate = self
        window.center()

        self.mainWindow = window
    }

    private func setupStatusBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "music.note", accessibilityDescription: "Apple Music RPC")
            image?.isTemplate = true
            button.image = image
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        self.statusItem = item
    }

    private func setupMainMenu() {
        let s = coordinator.strings
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu()
        appMenu.addItem(withTitle: s.menuShowWindow, action: #selector(showWindowFromMenu), keyEquivalent: "0")
        appMenu.addItem(withTitle: "\(s.settingsButton)…", action: #selector(openSettingsFromMenu), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: s.menuCloseWindow, action: #selector(closeWindowFromMenu), keyEquivalent: "w")
        appMenu.addItem(withTitle: s.menuQuitApp, action: #selector(quitFromMenu), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        // Standard Edit menu so Cmd+C / Cmd+V / Cmd+A work inside TextFields
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: s.menuEditTitle)
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            showStatusContextMenu()
            return
        }
        toggleMainWindow()
    }

    private func showStatusContextMenu() {
        guard let statusItem else { return }
        let s = coordinator.strings
        let menu = NSMenu()

        let showTitle = (mainWindow?.isVisible == true) ? s.menuHideWindow : s.menuOpenWindow
        menu.addItem(withTitle: showTitle, action: #selector(toggleWindowFromMenu), keyEquivalent: "")

        let rpcTitle = coordinator.settings.isEnabled ? s.menuDisableRPC : s.enableRichPresenceTitle
        menu.addItem(withTitle: rpcTitle, action: #selector(toggleRPCFromMenu), keyEquivalent: "")

        menu.addItem(withTitle: "\(s.settingsButton)…", action: #selector(openSettingsFromMenu), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: s.quitButton, action: #selector(quitFromMenu), keyEquivalent: "")

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func toggleWindowFromMenu() {
        toggleMainWindow()
    }

    @objc private func showWindowFromMenu() {
        showMainWindow()
    }

    @objc private func closeWindowFromMenu() {
        mainWindow?.orderOut(nil)
    }

    @objc private func openSettingsFromMenu() {
        showMainWindow()
        coordinator.isPresentingSettings = true
    }

    @objc private func toggleRPCFromMenu() {
        coordinator.setRichPresenceEnabled(!coordinator.settings.isEnabled)
    }

    @objc private func quitFromMenu() {
        quitApplication()
    }

    private func toggleMainWindow() {
        guard let window = mainWindow else { return }
        if window.isVisible {
            window.orderOut(nil)
        } else {
            showMainWindow()
        }
    }

    private func showMainWindow() {
        guard let window = mainWindow else { return }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func quitApplication() {
        coordinator.prepareForTermination()
        NSApp.terminate(nil)
    }
}
