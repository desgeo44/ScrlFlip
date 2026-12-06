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
    }

    /// Reads the real setting and shows it in the menu bar: a hand on a trackpad, or a mouse.
    private func refresh() {
        mode = ScrollMode.current
        guard let button = statusItem?.button else { return }
        button.image = MenuBarIcon.image(mode, slotWidth: statusItem?.length ?? 28)
        button.setAccessibilityValue("\(mode.label) scrolling")
        button.toolTip = "Scrolling for \(mode.label.lowercased())"
    }

    private func setMode(_ new: ScrollMode) {
        ScrollDirection.set(natural: new.natural)
        refresh()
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
                  entries: { [weak self] in self?.entries() ?? [] },
                  onClose: { [weak button] in button?.highlight(false) })
    }

    private func entries() -> [TactileMenuEntry] {
        [
            .item(TactileMenuItem(title: "Scroll for",
                                  subtitle: ScrollDirection.available ? nil : "Not available on this macOS",
                                  segments: ScrollMode.allCases.map(\.label),
                                  selectedSegment: mode.rawValue,
                                  onSegment: { [weak self] in self?.setMode(ScrollMode(rawValue: $0) ?? .trackpad) },
                                  enabled: ScrollDirection.available)),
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
