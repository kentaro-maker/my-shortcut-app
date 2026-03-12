import Cocoa

struct ShortcutRule: Codable, Equatable {
    var modifiers: [Modifier]
    var triggerKeyCode: Int64
    var outputKeyCode: Int64
    var isEnabled: Bool
    var targetBundleID: String?  // nil = all apps, specific = only that app

    enum Modifier: String, Codable, CaseIterable {
        case leftShift = "Left Shift"
        case rightShift = "Right Shift"
        case leftCommand = "Left Command"
        case rightCommand = "Right Command"
        case leftOption = "Left Option"
        case rightOption = "Right Option"
        case leftControl = "Left Control"
        case rightControl = "Right Control"

        var keyCode: Int64 {
            switch self {
            case .leftShift: return 56
            case .rightShift: return 60
            case .leftCommand: return 55
            case .rightCommand: return 54
            case .leftOption: return 58
            case .rightOption: return 61
            case .leftControl: return 59
            case .rightControl: return 62
            }
        }
    }

    var displayString: String {
        let modNames = modifiers.map { $0.rawValue }.joined(separator: " + ")
        let triggerName = KeyCodeMap.name(for: triggerKeyCode)
        let outputName = KeyCodeMap.name(for: outputKeyCode)
        let appName = targetBundleID.map { AppList.displayName(for: $0) } ?? "All Apps"
        return "[\(appName)] \(modNames) + \(triggerName) → \(outputName)"
    }
}

// MARK: - Persistence

class ShortcutRuleStore {
    static let shared = ShortcutRuleStore()
    private let key = "shortcutRules"

    var rules: [ShortcutRule] {
        get {
            guard let data = UserDefaults.standard.data(forKey: key),
                  let decoded = try? JSONDecoder().decode([ShortcutRule].self, from: data) else {
                return defaultRules
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: key)
            }
            NotificationCenter.default.post(name: .rulesDidChange, object: nil)
        }
    }

    private var defaultRules: [ShortcutRule] {
        [
            // Left Control + J → Return (Terminal only)
            ShortcutRule(modifiers: [.leftControl], triggerKeyCode: 38, outputKeyCode: 36, isEnabled: true, targetBundleID: "com.apple.Terminal"),
            // Left Option + Space → Return (Terminal only)
            ShortcutRule(modifiers: [.leftOption], triggerKeyCode: 49, outputKeyCode: 36, isEnabled: true, targetBundleID: "com.apple.Terminal"),
        ]
    }
}

extension Notification.Name {
    static let rulesDidChange = Notification.Name("rulesDidChange")
}

// MARK: - App List Helper

enum AppList {
    struct AppInfo {
        let name: String
        let bundleID: String
    }

    static func runningApps() -> [AppInfo] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app in
                guard let name = app.localizedName, let bundleID = app.bundleIdentifier else { return nil }
                return AppInfo(name: name, bundleID: bundleID)
            }
            .sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    static func displayName(for bundleID: String) -> String {
        if let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleID }) {
            return app.localizedName ?? bundleID
        }
        // Try to get name from bundle ID
        let parts = bundleID.split(separator: ".")
        return String(parts.last ?? Substring(bundleID))
    }
}

// MARK: - Key Code Names

enum KeyCodeMap {
    static let map: [Int64: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X",
        8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
        16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6",
        23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0",
        30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P",
        36: "Return", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";",
        42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".",
        48: "Tab", 49: "Space", 50: "`", 51: "Delete", 53: "Escape",
        76: "Enter", 96: "F5", 97: "F6", 98: "F7", 99: "F3",
        100: "F8", 101: "F9", 103: "F11", 105: "F13", 107: "F14",
        109: "F10", 111: "F12", 113: "F15", 115: "Home", 116: "Page Up",
        117: "Forward Delete", 119: "End", 120: "F2", 121: "Page Down",
        122: "F1", 123: "Left Arrow", 124: "Right Arrow",
        125: "Down Arrow", 126: "Up Arrow",
    ]

    static func name(for keyCode: Int64) -> String {
        map[keyCode] ?? "Key(\(keyCode))"
    }

    static func keyCode(for name: String) -> Int64? {
        map.first(where: { $0.value == name })?.key
    }

    static var sortedNames: [(name: String, code: Int64)] {
        map.sorted { $0.key < $1.key }.map { (name: $0.value, code: $0.key) }
    }
}
