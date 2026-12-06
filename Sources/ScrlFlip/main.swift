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
        // A step above the default symbol size and weight, to sit level with the system's own icons.
        var image = NSImage(systemSymbolName: mode.symbol, accessibilityDescription: "ScrlFlip")?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 14.5, weight: .medium))
        // The trackpad symbol's drawing isn't centred in its own frame, so it sat left in the menu bar.
        // Centre what's actually drawn, then nudge it right and a touch down: the hand's round bottom right reads lighter
        // than the trackpad's sharp top left. The mouse already sits right and is left as it is.
        if mode == .trackpad, let symbol = image {
            image = Self.opticallyCentred(symbol, slotWidth: statusItem?.length ?? 28, right: 1.5, down: 0.5)
        }
        image?.isTemplate = true
        button.image = image
        button.setAccessibilityValue("\(mode.label) scrolling")
        button.toolTip = "Scrolling for \(mode.label.lowercased())"
    }

    /// The symbol on a canvas exactly as wide as the menu bar slot, its ink centred in it, then moved
    /// `right` and `down` points. The button centres the canvas vertically, so extra room at the top
    /// moves the symbol down. A full-width image leaves the button nothing to align, so it can't drift.
    private static func opticallyCentred(_ symbol: NSImage, slotWidth: CGFloat, right: CGFloat, down: CGFloat) -> NSImage {
        let size = symbol.size
        let scale: CGFloat = 4
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale),
                                         pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return symbol }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        symbol.draw(in: NSRect(origin: .zero, size: size))
        NSGraphicsContext.restoreGraphicsState()
        // The leftmost and rightmost columns with any ink in them.
        var minX = rep.pixelsWide, maxX = -1
        for x in 0..<rep.pixelsWide {
            for y in 0..<rep.pixelsHigh where (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.1 {
                minX = min(minX, x); maxX = max(maxX, x); break
            }
        }
        guard maxX >= minX else { return symbol }
        let inkMid = CGFloat(minX + maxX + 1) / 2 / scale
        let canvas = NSSize(width: max(slotWidth, size.width), height: size.height + 2 * down)
        return NSImage(size: canvas, flipped: false) { _ in
            symbol.draw(in: NSRect(x: canvas.width / 2 - inkMid + right, y: 0, width: size.width, height: size.height))
            return true
        }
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
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
