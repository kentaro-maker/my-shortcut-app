import Cocoa

class KeyInterceptor {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private(set) var isRunning = false

    // Track modifier key states by keyCode
    private var activeModifierKeyCodes: Set<Int64> = []

    // Active rules loaded from store
    private var rules: [ShortcutRule] = []

    init() {
        reloadRules()
        NotificationCenter.default.addObserver(
            forName: .rulesDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reloadRules()
        }
    }

    func reloadRules() {
        rules = ShortcutRuleStore.shared.rules.filter { $0.isEnabled }
    }

    func start() {
        guard eventTap == nil else { return }

        let eventMask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: eventCallback,
            userInfo: selfPtr
        ) else {
            print("Failed to create event tap. Check Accessibility permissions.")
            isRunning = false
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        isRunning = true
        print("Key interceptor started.")
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            }
            eventTap = nil
            runLoopSource = nil
        }
        isRunning = false
        activeModifierKeyCodes.removeAll()
        print("Key interceptor stopped.")
    }

    fileprivate func handleEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // Re-enable if system disabled the tap
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        // Track modifier key states
        if type == .flagsChanged {
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            let allModifierKeyCodes: Set<Int64> = [56, 60, 55, 54, 58, 61, 59, 62]
            if allModifierKeyCodes.contains(keyCode) {
                let flags = event.flags
                let isPressed: Bool
                switch keyCode {
                case 56, 60: isPressed = flags.contains(.maskShift)
                case 55, 54: isPressed = flags.contains(.maskCommand)
                case 58, 61: isPressed = flags.contains(.maskAlternate)
                case 59, 62: isPressed = flags.contains(.maskControl)
                default: isPressed = false
                }
                if isPressed {
                    activeModifierKeyCodes.insert(keyCode)
                } else {
                    activeModifierKeyCodes.remove(keyCode)
                }
            }
            return Unmanaged.passUnretained(event)
        }

        // Check rules on keyDown and keyUp
        if type == .keyDown || type == .keyUp {
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            let frontBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier

            for rule in rules {
                // Skip if rule is app-specific and frontmost app doesn't match
                if let targetID = rule.targetBundleID, targetID != frontBundleID {
                    continue
                }

                let requiredModKeyCodes = Set(rule.modifiers.map { $0.keyCode })
                if keyCode == rule.triggerKeyCode && requiredModKeyCodes.isSubset(of: activeModifierKeyCodes) {
                    event.setIntegerValueField(.keyboardEventKeycode, value: rule.outputKeyCode)
                    for mod in rule.modifiers {
                        switch mod {
                        case .leftShift, .rightShift: event.flags.remove(.maskShift)
                        case .leftCommand, .rightCommand: event.flags.remove(.maskCommand)
                        case .leftOption, .rightOption: event.flags.remove(.maskAlternate)
                        case .leftControl, .rightControl: event.flags.remove(.maskControl)
                        }
                    }
                    return Unmanaged.passUnretained(event)
                }
            }
        }

        return Unmanaged.passUnretained(event)
    }
}

private func eventCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo = userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let interceptor = Unmanaged<KeyInterceptor>.fromOpaque(userInfo).takeUnretainedValue()
    return interceptor.handleEvent(proxy: proxy, type: type, event: event)
}
