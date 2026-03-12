import Cocoa

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var keyInterceptor: KeyInterceptor!
    private var enabledMenuItem: NSMenuItem!
    private var configWindowController: ConfigWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupMenuBar()

        keyInterceptor = KeyInterceptor()
        keyInterceptor.start()

        if !keyInterceptor.isRunning {
            showAccessibilityAlert()
        }

        // Update menu when rules change
        NotificationCenter.default.addObserver(
            forName: .rulesDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.rebuildMenu()
        }
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "MyShortcutApp")
        }

        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()

        enabledMenuItem = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "")
        enabledMenuItem.state = keyInterceptor?.isRunning == true ? .on : .off
        enabledMenuItem.target = self
        menu.addItem(enabledMenuItem)

        menu.addItem(NSMenuItem.separator())

        // Show current rules
        let rules = ShortcutRuleStore.shared.rules
        if rules.isEmpty {
            let noRules = NSMenuItem(title: "No shortcuts configured", action: nil, keyEquivalent: "")
            noRules.isEnabled = false
            menu.addItem(noRules)
        } else {
            for rule in rules {
                let prefix = rule.isEnabled ? "✓ " : "✗ "
                let item = NSMenuItem(title: prefix + rule.displayString, action: nil, keyEquivalent: "")
                item.isEnabled = false
                menu.addItem(item)
            }
        }

        menu.addItem(NSMenuItem.separator())

        let configItem = NSMenuItem(title: "Configure Shortcuts...", action: #selector(openConfig), keyEquivalent: ",")
        configItem.target = self
        menu.addItem(configItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func toggleEnabled() {
        if keyInterceptor.isRunning {
            keyInterceptor.stop()
            enabledMenuItem.state = .off
            if let button = statusItem.button {
                button.image = NSImage(systemSymbolName: "keyboard.badge.ellipsis", accessibilityDescription: "MyShortcutApp (Disabled)")
            }
        } else {
            keyInterceptor.start()
            enabledMenuItem.state = keyInterceptor.isRunning ? .on : .off
            if let button = statusItem.button {
                button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "MyShortcutApp")
            }
        }
    }

    @objc private func openConfig() {
        if configWindowController == nil {
            configWindowController = ConfigWindowController()
        }
        configWindowController?.showWindow(nil)
        configWindowController?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quit() {
        keyInterceptor.stop()
        NSApp.terminate(nil)
    }

    private func showAccessibilityAlert() {
        let alert = NSAlert()
        alert.messageText = "Accessibility Permission Required"
        alert.informativeText = "MyShortcutApp needs Accessibility access to intercept keyboard events.\n\nGo to: System Settings → Privacy & Security → Accessibility, and add this app."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "OK")

        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }
    }
}
