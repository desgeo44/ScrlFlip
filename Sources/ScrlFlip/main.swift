import SwiftUI
import AppKit
import os
import ServiceManagement

// MARK: - App

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let menu = TactileMenu()
    private var statusItem: NSStatusItem?
    private var mode = ScrollMode.current
    private let log = Logger(subsystem: "app.scrlflip.ScrlFlip", category: "app")
    private var hotKey: HotKey?
    private var mouseWatcher: MouseWatcher?
    private let reverser = WheelReverser()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Fixed width, so the menu bar doesn't shift when the wider trackpad icon swaps in.
        let item = NSStatusBar.system.statusItem(withLength: 28)
        if let button = item.button {
            button.target = self
            button.action = #selector(toggleMenu)
            // Opens on press, like a native menu.
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
        }
        statusItem = item
        item.fadeInIcon()
        refresh()
        IconSwitcher.shared.apply()   // also starts following the system's Light / Dark change

        // System Settings doesn't announce its changes, so look again whenever you switch apps
        // (leaving System Settings included) and each time the menu opens.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        setUpLaunchAtLoginOnce()

        let key = HotKey.switchMode
        hotKey = HotKey(keyCode: key.keyCode, modifiers: key.modifiers) { [weak self] in self?.switchWithShortcut() }
        if hotKey == nil { log.error("\(key.symbols, privacy: .public) is taken by another app") }
        mouseWatcher = MouseWatcher { [weak self] connected in self?.mouseChanged(connected) }
        if bothAtOnce { startBoth(); refresh() } else if automatic { followMouse() }
    }

    /// Reads the real setting and shows it in the menu bar: a hand on a trackpad, or a mouse.
    /// `crossfade` blends the icons over 150ms, for a switch you didn't make yourself (Flip
    /// automatically), so it's noticed. Switches you make stay instant. A fade isn't movement, so it
    /// stays with Reduce Motion on.
    private func refresh(crossfade: Bool = false) {
        checkBoth()
        mode = ScrollMode.current
        guard let button = statusItem?.button else { return }
        if crossfade {
            button.wantsLayer = true
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.15
            fade.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)   // the tactile curve
            button.layer?.add(fade, forKey: "modeChange")
        }
        button.image = MenuBarIcon.image(mode, slotWidth: statusItem?.length ?? 28)
        if bothAtOnce {
            button.setAccessibilityValue("Trackpad and mouse scrolling")
            button.toolTip = "Scrolling for trackpad and mouse at once"
        } else {
            button.setAccessibilityValue("\(mode.label) scrolling")
            button.toolTip = "Scrolling for \(mode.label.lowercased())" + (hotKey != nil ? " (\(HotKey.switchMode.symbols) to switch)" : "")
        }
    }

    private func setMode(_ new: ScrollMode, crossfade: Bool = false) {
        ScrollDirection.set(natural: new.natural)
        refresh(crossfade: crossfade)
    }

    /// ⌃⌥⌘S flips the mode from anywhere, with the same sound and tick as picking it in the menu.
    private func switchWithShortcut() {
        // While Both at once is on there's nothing to switch.
        guard ScrollDirection.available, !bothAtOnce else { NSSound.beep(); return }
        let new: ScrollMode = ScrollMode.current == .trackpad ? .mouse : .trackpad
        UISound.play(.tabSwitch)
        Haptics.tick(.generic)
        setMode(new)
        menu.reload()
        announce("Scrolling for \(new.label)")
    }

    private let announcer = Announcer()

    private func announce(_ text: String) { announcer.say(text) }

    // MARK: Both at once

    /// Off at first. When on, natural scrolling stays on for the trackpad and ScrlFlip reverses the
    /// scroll wheel itself, so there's nothing left to switch: the Scroll for choice and Flip
    /// automatically dim, and the shortcut does nothing. Needs the Accessibility permission. As in
    /// Ledge's menu, switching it on without access asks for it, and the switch shows as on once
    /// access is granted.
    private var wantsBoth: Bool {
        get { UserDefaults.standard.bool(forKey: "bothAtOnce") }
        set { UserDefaults.standard.set(newValue, forKey: "bothAtOnce") }
    }
    /// Whether it's actually on: wanted, and allowed.
    private var bothAtOnce: Bool { wantsBoth && WheelReverser.hasAccess }
    /// The Scroll for choice to go back to when Both at once is turned off.
    private var modeBeforeBoth: ScrollMode {
        get { ScrollMode(rawValue: UserDefaults.standard.integer(forKey: "modeBeforeBoth")) ?? .trackpad }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "modeBeforeBoth") }
    }

    private func toggleBoth() {
        if bothAtOnce {
            wantsBoth = false
            reverser.stop()
            // Back to switching: Flip automatically takes over if it's on, otherwise the earlier pick.
            if automatic { followMouse() } else { setMode(modeBeforeBoth) }
            refresh()
            return
        }
        modeBeforeBoth = ScrollMode.current
        wantsBoth = true
        if WheelReverser.hasAccess {
            startBoth()
            refresh()   // the icon, and the Scroll for pill behind the dimming, show Trackpad at once
        } else {
            WheelReverser.requestAccess()
        }
    }

    /// Natural scrolling on for the trackpad, and the wheel reversed.
    private func startBoth() {
        guard reverser.start() else { return }
        if !ScrollDirection.natural { ScrollDirection.set(natural: true) }
    }

    /// Keeps Both at once true to the moment, each time the app looks (on switching apps, leaving
    /// System Settings included, and when the menu opens): it starts once access is granted, and if
    /// access is taken away it turns off and the Scroll for choice comes back.
    private func checkBoth() {
        guard wantsBoth else { return }
        if WheelReverser.hasAccess {
            if !reverser.isRunning { startBoth() }
            else if !ScrollDirection.natural { ScrollDirection.set(natural: true) }
        } else if reverser.isRunning {
            wantsBoth = false
            reverser.stop()
            ScrollDirection.set(natural: modeBeforeBoth.natural)
        }
    }

    // MARK: Automatic switching

    /// Off at first. When on, connecting a mouse picks Mouse and removing it picks Trackpad. A
    /// manual pick in between still works; the next connect or disconnect takes over again.
    private var automatic: Bool {
        get { UserDefaults.standard.bool(forKey: "switchesAutomatically") }
        set { UserDefaults.standard.set(newValue, forKey: "switchesAutomatically") }
    }

    private func toggleAutomatic() {
        automatic.toggle()
        if automatic { followMouse() }
    }

    /// A mouse came or went: switch, with the same sound as the shortcut so you hear it happen, and
    /// tell VoiceOver why.
    private func mouseChanged(_ connected: Bool) {
        guard automatic, !bothAtOnce else { return }
        followMouse(connected, sound: true)
    }

    /// Quiet at launch and when the toggle is turned on, which makes its own sound.
    private func followMouse(_ connected: Bool = MouseWatcher.mouseConnected, sound: Bool = false) {
        let new: ScrollMode = connected ? .mouse : .trackpad
        guard ScrollDirection.available, new != ScrollMode.current else { return }
        setMode(new, crossfade: sound)   // a mouse came or went, so the icon fades to say so
        menu.reload()
        if sound {
            UISound.play(.tabSwitch)
            announce("Mouse \(connected ? "connected" : "removed"). Scrolling for \(new.label)")
        }
    }

    /// Quitting: the menu bar icon fades out first, then the app goes.
    private var quitting = false
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !quitting, let item = statusItem else { return .terminateNow }
        quitting = true
        item.fadeOutIcon { NSApp.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }

    @objc private func toggleMenu() {
        guard let button = statusItem?.button, let window = button.window, let screen = window.screen else { return }
        if menu.isOpen { menu.close(); return }
        refresh()
        menu.ignoredWindow = window
        let frame = window.convertToScreen(button.convert(button.bounds, to: nil))
        menu.ignoredFrame = frame
        button.highlight(true)
        menu.show(width: 248, at: NSPoint(x: frame.minX, y: frame.minY - 4), on: screen, anchor: .top,
                  growFromX: frame.midX,
                  entries: { [weak self] in self?.entries() ?? [] },
                  onClose: { [weak button] in button?.highlight(false) })
    }

    private func entries() -> [TactileMenuEntry] {
        let switching = ScrollDirection.available && !bothAtOnce
        return [
            .item(TactileMenuItem(title: "Scroll for",
                                  subtitle: ScrollDirection.available
                                      ? (hotKey != nil ? HotKey.switchMode.symbols : nil)
                                      : "Not available on this macOS",
                                  spokenSubtitle: hotKey != nil && ScrollDirection.available
                                      ? "Switch with \(HotKey.switchMode.spoken)" : nil,
                                  segments: ScrollMode.allCases.map(\.label),
                                  selectedSegment: mode.rawValue,
                                  onSegment: { [weak self] in self?.setMode(ScrollMode(rawValue: $0) ?? .trackpad) },
                                  enabled: switching)),
            .item(TactileMenuItem(title: "Flip automatically",
                                  toggle: automatic, enabled: switching,
                                  action: { [weak self] in self?.toggleAutomatic() })),
            .item(TactileMenuItem(title: "Both at once",
                                  subtitle: WheelReverser.hasAccess ? nil : "Needs Accessibility access",
                                  toggle: bothAtOnce, enabled: ScrollDirection.available,
                                  action: { [weak self] in self?.toggleBoth() })),
            .divider(),
            .item(TactileMenuItem(title: "Launch at login", toggle: launchesAtLogin,
                                  action: { [weak self] in self?.toggleLaunchAtLogin() })),
            .item(TactileMenuItem(title: "About ScrlFlip", action: { [weak self] in self?.showAbout() })),
            .divider(),
            .item(TactileMenuItem(title: "Quit ScrlFlip", shortcut: "⌘Q", action: { NSApp.terminate(nil) }))
        ]
    }

    // MARK: Launch at login

    private var launchesAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    /// Turned on by the first launch only, so switching it off in the menu sticks.
    private func setUpLaunchAtLoginOnce() {
        let key = "didSetUpLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        guard SMAppService.mainApp.status != .enabled else { return }
        do { try SMAppService.mainApp.register() } catch {
            log.error("Launch at login setup failed: \(String(describing: error), privacy: .public)")
        }
    }

    private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            log.error("Launch at login change failed: \(String(describing: error), privacy: .public)")
        }
        // macOS may ask the user to allow it in System Settings first.
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    // MARK: About

    private let about = AboutWindowController()

    private func showAbout() { about.show() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

// MARK: - Menu bar icon fade

extension NSStatusItem {
    /// The icon fades in when the app opens and out when it quits, instead of popping. Opacity only, so
    /// it's the same with Reduce Motion on. In on the strong ease-out; out a little faster, as exits
    /// should be. (The system adds and removes the slot itself; only the icon in it fades.)
    @MainActor func fadeInIcon() {
        guard let button else { return }
        button.alphaValue = 0
        // Next turn of the run loop, once the menu bar has placed the button.
        DispatchQueue.main.async {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.2
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
                button.animator().alphaValue = 1
            }
        }
    }

    @MainActor func fadeOutIcon(then done: @escaping @MainActor () -> Void) {
        guard let button else { done(); return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
            button.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated { done() }
        })
    }
}
