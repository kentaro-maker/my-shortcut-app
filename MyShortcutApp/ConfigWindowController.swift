import Cocoa

class ConfigWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate {
    private var tableView: NSTableView!
    private var rules: [ShortcutRule] = []

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 650, height: 400),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "MyShortcutApp"
        window.center()
        window.minSize = NSSize(width: 550, height: 300)

        self.init(window: window)
        setupUI()
        loadRules()
    }

    private func setupUI() {
        guard let window = window else { return }

        let contentView = NSView(frame: window.contentView!.bounds)
        contentView.autoresizingMask = [.width, .height]

        // Table View
        tableView = NSTableView()
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 28
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.doubleAction = #selector(editRule)
        tableView.target = self

        let enabledCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("enabled"))
        enabledCol.title = "On"
        enabledCol.width = 30
        enabledCol.minWidth = 30
        enabledCol.maxWidth = 40
        tableView.addTableColumn(enabledCol)

        let appCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("app"))
        appCol.title = "App"
        appCol.width = 120
        appCol.minWidth = 80
        tableView.addTableColumn(appCol)

        let ruleCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("rule"))
        ruleCol.title = "Shortcut Rule"
        ruleCol.width = 380
        ruleCol.minWidth = 200
        tableView.addTableColumn(ruleCol)

        let scrollView = NSScrollView(frame: NSRect(x: 20, y: 60, width: 610, height: 300))
        scrollView.autoresizingMask = [.width, .height]
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder
        contentView.addSubview(scrollView)

        // Buttons
        let addButton = NSButton(title: "Add Rule", target: self, action: #selector(addRule))
        addButton.frame = NSRect(x: 20, y: 20, width: 100, height: 30)
        addButton.bezelStyle = .rounded
        contentView.addSubview(addButton)

        let editButton = NSButton(title: "Edit", target: self, action: #selector(editRule))
        editButton.frame = NSRect(x: 130, y: 20, width: 100, height: 30)
        editButton.bezelStyle = .rounded
        contentView.addSubview(editButton)

        let removeButton = NSButton(title: "Remove", target: self, action: #selector(removeRule))
        removeButton.frame = NSRect(x: 240, y: 20, width: 100, height: 30)
        removeButton.bezelStyle = .rounded
        contentView.addSubview(removeButton)

        window.contentView = contentView
    }

    private func loadRules() {
        rules = ShortcutRuleStore.shared.rules
        tableView.reloadData()
    }

    private func saveRules() {
        ShortcutRuleStore.shared.rules = rules
    }

    // MARK: - Actions

    @objc private func addRule() {
        let editor = RuleEditorPanel(existingRule: nil)
        guard let window = self.window else { return }

        window.beginSheet(editor.window!) { response in
            if response == .OK, let rule = editor.result {
                self.rules.append(rule)
                self.saveRules()
                self.tableView.reloadData()
            }
        }
    }

    @objc private func editRule() {
        let row = tableView.selectedRow
        guard row >= 0 else { return }

        let editor = RuleEditorPanel(existingRule: rules[row])
        guard let window = self.window else { return }

        window.beginSheet(editor.window!) { response in
            if response == .OK, let rule = editor.result {
                self.rules[row] = rule
                self.saveRules()
                self.tableView.reloadData()
            }
        }
    }

    @objc private func removeRule() {
        let row = tableView.selectedRow
        guard row >= 0 else { return }
        rules.remove(at: row)
        saveRules()
        tableView.reloadData()
    }

    // MARK: - NSTableViewDataSource

    func numberOfRows(in tableView: NSTableView) -> Int {
        rules.count
    }

    // MARK: - NSTableViewDelegate

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let rule = rules[row]

        if tableColumn?.identifier.rawValue == "enabled" {
            let checkbox = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleRule(_:)))
            checkbox.state = rule.isEnabled ? .on : .off
            checkbox.tag = row
            return checkbox
        }

        if tableColumn?.identifier.rawValue == "app" {
            let appName = rule.targetBundleID.map { AppList.displayName(for: $0) } ?? "All Apps"
            let cell = NSTextField(labelWithString: appName)
            cell.font = .systemFont(ofSize: 12)
            cell.textColor = rule.targetBundleID != nil ? .systemBlue : .secondaryLabelColor
            return cell
        }

        if tableColumn?.identifier.rawValue == "rule" {
            let modNames = rule.modifiers.map { $0.rawValue }.joined(separator: " + ")
            let triggerName = KeyCodeMap.name(for: rule.triggerKeyCode)
            let outputName = KeyCodeMap.name(for: rule.outputKeyCode)
            let cell = NSTextField(labelWithString: "\(modNames) + \(triggerName) → \(outputName)")
            cell.font = .systemFont(ofSize: 13)
            return cell
        }

        return nil
    }

    @objc private func toggleRule(_ sender: NSButton) {
        let row = sender.tag
        guard row < rules.count else { return }
        rules[row].isEnabled = (sender.state == .on)
        saveRules()
    }
}

// MARK: - Rule Editor Sheet

class RuleEditorPanel {
    let window: NSWindow?
    var result: ShortcutRule?

    private var modifierCheckboxes: [(ShortcutRule.Modifier, NSButton)] = []
    private var triggerPopup: NSPopUpButton!
    private var outputPopup: NSPopUpButton!
    private var appPopup: NSPopUpButton!
    private let existingRule: ShortcutRule?

    init(existingRule: ShortcutRule?) {
        self.existingRule = existingRule

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 450, height: 340),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        panel.title = existingRule != nil ? "Edit Shortcut Rule" : "New Shortcut Rule"
        self.window = panel

        setupEditorUI(in: panel)
    }

    private func setupEditorUI(in panel: NSPanel) {
        let content = NSView(frame: panel.contentView!.bounds)

        // Target App
        let appLabel = NSTextField(labelWithString: "Target App:")
        appLabel.frame = NSRect(x: 20, y: 295, width: 120, height: 20)
        appLabel.font = .boldSystemFont(ofSize: 13)
        content.addSubview(appLabel)

        appPopup = NSPopUpButton(frame: NSRect(x: 140, y: 292, width: 280, height: 26))
        appPopup.addItem(withTitle: "All Apps (Global)")
        appPopup.lastItem?.tag = -1

        appPopup.menu?.addItem(NSMenuItem.separator())

        let runningApps = AppList.runningApps()
        for app in runningApps {
            appPopup.addItem(withTitle: "\(app.name) (\(app.bundleID))")
            appPopup.lastItem?.representedObject = app.bundleID as NSString
        }

        // Pre-select existing app
        if let existingBundleID = existingRule?.targetBundleID {
            for (i, item) in appPopup.itemArray.enumerated() {
                if (item.representedObject as? String) == existingBundleID {
                    appPopup.selectItem(at: i)
                    break
                }
            }
        }
        content.addSubview(appPopup)

        // Modifier label
        let modLabel = NSTextField(labelWithString: "Modifier Keys:")
        modLabel.frame = NSRect(x: 20, y: 260, width: 380, height: 20)
        modLabel.font = .boldSystemFont(ofSize: 13)
        content.addSubview(modLabel)

        // Modifier checkboxes in 2 columns
        let modifiers = ShortcutRule.Modifier.allCases
        for (i, mod) in modifiers.enumerated() {
            let col = i % 2
            let row = i / 2
            let x = 20 + col * 200
            let y = 230 - row * 25
            let cb = NSButton(checkboxWithTitle: mod.rawValue, target: nil, action: nil)
            cb.frame = NSRect(x: x, y: y, width: 190, height: 20)
            if let existing = existingRule {
                cb.state = existing.modifiers.contains(mod) ? .on : .off
            } else {
                cb.state = .off
            }
            content.addSubview(cb)
            modifierCheckboxes.append((mod, cb))
        }

        // Trigger key
        let triggerLabel = NSTextField(labelWithString: "Trigger Key:")
        triggerLabel.frame = NSRect(x: 20, y: 115, width: 120, height: 20)
        triggerLabel.font = .boldSystemFont(ofSize: 13)
        content.addSubview(triggerLabel)

        triggerPopup = NSPopUpButton(frame: NSRect(x: 140, y: 112, width: 280, height: 26))
        for item in KeyCodeMap.sortedNames {
            triggerPopup.addItem(withTitle: "\(item.name) (\(item.code))")
            triggerPopup.lastItem?.tag = Int(item.code)
        }
        selectPopup(triggerPopup, keyCode: existingRule?.triggerKeyCode ?? 19)
        content.addSubview(triggerPopup)

        // Output key
        let outputLabel = NSTextField(labelWithString: "Output Key:")
        outputLabel.frame = NSRect(x: 20, y: 80, width: 120, height: 20)
        outputLabel.font = .boldSystemFont(ofSize: 13)
        content.addSubview(outputLabel)

        outputPopup = NSPopUpButton(frame: NSRect(x: 140, y: 77, width: 280, height: 26))
        for item in KeyCodeMap.sortedNames {
            outputPopup.addItem(withTitle: "\(item.name) (\(item.code))")
            outputPopup.lastItem?.tag = Int(item.code)
        }
        selectPopup(outputPopup, keyCode: existingRule?.outputKeyCode ?? 36)
        content.addSubview(outputPopup)

        // OK / Cancel buttons
        let okTitle = existingRule != nil ? "Save" : "Add"
        let okButton = NSButton(title: okTitle, target: self, action: #selector(ok(_:)))
        okButton.frame = NSRect(x: 330, y: 15, width: 90, height: 30)
        okButton.bezelStyle = .rounded
        okButton.keyEquivalent = "\r"
        content.addSubview(okButton)

        let cancelButton = NSButton(title: "Cancel", target: self, action: #selector(cancel(_:)))
        cancelButton.frame = NSRect(x: 230, y: 15, width: 90, height: 30)
        cancelButton.bezelStyle = .rounded
        cancelButton.keyEquivalent = "\u{1b}"
        content.addSubview(cancelButton)

        panel.contentView = content
    }

    private func selectPopup(_ popup: NSPopUpButton, keyCode: Int64) {
        for (i, item) in popup.itemArray.enumerated() {
            if item.tag == Int(keyCode) {
                popup.selectItem(at: i)
                break
            }
        }
    }

    @objc private func ok(_ sender: Any) {
        let selectedModifiers = modifierCheckboxes
            .filter { $0.1.state == .on }
            .map { $0.0 }

        guard !selectedModifiers.isEmpty else {
            let alert = NSAlert()
            alert.messageText = "Please select at least one modifier key."
            alert.runModal()
            return
        }

        let triggerCode = Int64(triggerPopup.selectedItem?.tag ?? 19)
        let outputCode = Int64(outputPopup.selectedItem?.tag ?? 36)
        let targetBundleID = appPopup.selectedItem?.representedObject as? String

        result = ShortcutRule(
            modifiers: selectedModifiers,
            triggerKeyCode: triggerCode,
            outputKeyCode: outputCode,
            isEnabled: existingRule?.isEnabled ?? true,
            targetBundleID: targetBundleID
        )

        if let panel = window as? NSPanel {
            panel.sheetParent?.endSheet(panel, returnCode: .OK)
        }
    }

    @objc private func cancel(_ sender: Any) {
        if let panel = window as? NSPanel {
            panel.sheetParent?.endSheet(panel, returnCode: .cancel)
        }
    }
}
