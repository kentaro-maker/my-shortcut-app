# MyShortcutApp

A lightweight macOS menu bar app for keyboard shortcut remapping, built with Swift and AppKit.

## Concept

Claude Code's `/voice` command has dramatically reduced the effort of coding — you can just speak to write code. But there's still a lot of key-pressing involved. The keys I use most with Claude Code are:

- **2** (to select options)
- **Space** (to confirm)
- **Return** (to submit)

The problem? **Return is on the right side of the keyboard.** If I could keep everything on the left side, my workflow would be much faster — left hand handles all the interaction while the right hand stays free.

There are plenty of key remapping tools out there (Karabiner-Elements, BetterTouchTool, etc.), but configuring them felt like more overhead than just building exactly what I need. So I built this in a single session with Claude Code.

## Features

- **Menu bar app** — no Dock icon, runs quietly in the background
- **App-specific shortcuts** — rules can target specific apps (e.g., Terminal only) or work globally
- **GUI configuration** — add, edit, remove rules through a settings window
- **Modifier key support** — Left/Right Shift, Command, Option, Control
- **Persistent rules** — saved to UserDefaults, survives restarts

## Default Shortcuts

| Shortcut | Output | Scope |
|---|---|---|
| Left Control + J | Return | Terminal |
| Left Option + Space | Return | Terminal |

These let you press Return without moving your hand to the right side of the keyboard.

## Architecture

```
MyShortcutApp/
├── main.swift                  # App entry point
├── AppDelegate.swift           # Menu bar setup, enable/disable toggle
├── KeyInterceptor.swift        # CGEventTap-based key interception
├── ShortcutRule.swift           # Rule model, persistence, key code map
├── ConfigWindowController.swift # Settings window & rule editor
├── Info.plist                  # LSUIElement=true (menu bar only)
└── MyShortcutApp.entitlements  # Non-sandboxed (required for CGEventTap)
```

### How it works

1. **`KeyInterceptor`** creates a `CGEventTap` at the session level to intercept keyboard events before they reach any app
2. On each key event, it checks the pressed key + active modifiers against the configured rules
3. If a rule matches (and the frontmost app matches the rule's target), it rewrites the event's key code and strips the modifier flags
4. The modified event is passed through to the system as if the output key was pressed

### Key technical details

- Uses `CGEventTap` (user-level, not kernel) — no DriverKit or kext required
- Tracks modifier key state via `flagsChanged` events, distinguishing left vs. right modifiers
- App-specific rules check `NSWorkspace.shared.frontmostApplication?.bundleIdentifier`
- Rules are stored as JSON in `UserDefaults`

## Setup

### Requirements

- macOS 13.0+
- Xcode 15.0+

### Build & Run

1. Clone the repository
2. Open `MyShortcutApp.xcodeproj` in Xcode
3. Build and run (Cmd+R)

### Accessibility Permission (Required)

This app uses `CGEventTap` to intercept keyboard events, which requires Accessibility permission.

1. Open **System Settings → Privacy & Security → Accessibility**
2. Click the **+** button
3. Add the app:
   - If running from **Xcode**: add `/Applications/Xcode.app`
   - If running the **built .app**: add `MyShortcutApp.app`
   - If running from **Terminal**: add `/Applications/Utilities/Terminal.app`
4. Make sure the toggle is **ON**
5. **Restart the app** after granting permission

> **Note:** The app is intentionally not sandboxed. `CGEventTap` cannot function inside the App Sandbox.

## Usage

### Menu Bar

Click the keyboard icon (⌨) in the menu bar:

- **Enabled** — toggle interception on/off
- **Rule list** — shows all configured shortcuts
- **Configure Shortcuts...** (Cmd+,) — open the settings window
- **Quit** (Cmd+Q)

### Adding a Shortcut

1. Click **Configure Shortcuts...** from the menu bar
2. Click **Add Rule**
3. Select:
   - **Target App** — "All Apps" or a specific running app
   - **Modifier Keys** — check one or more (Left/Right Shift, Command, Option, Control)
   - **Trigger Key** — the key to press
   - **Output Key** — the key it becomes
4. Click **Add**

### Editing / Removing

- **Double-click** a rule or select it and click **Edit**
- Select a rule and click **Remove** to delete it

## License

MIT
