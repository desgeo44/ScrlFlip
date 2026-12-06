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
        // A step above the default symbol size and weight, to sit level with the system's own icons.
        // On a 1x display (one pixel per point) it's drawn at 14.25pt instead, where its strokes fall on
        // whole pixels and stay sharp; at 14.5 they're about 1.5 pixels wide and look blurry there.
        func symbol(_ size: CGFloat) -> NSImage? {
            NSImage(systemSymbolName: mode.symbol, accessibilityDescription: "ScrlFlip")?
                .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: size, weight: .medium))
        }
        var image = symbol(14.5)
        let lowRes = symbol(14.25)
        // The trackpad symbol's drawing isn't centred in its own frame, so it sat left in the menu bar.
        // Centre what's actually drawn, then nudge it right and a touch down: the hand's round bottom right reads lighter
        // than the trackpad's sharp top left. The mouse already sits right, so it's centred by its frame
        // as the button would.
        if let symbol = image {
            let slot = statusItem?.length ?? 28
            image = mode == .trackpad
                ? Self.opticallyCentred(symbol, lowRes: lowRes, slotWidth: slot, right: 1.5, down: 0.5)
                : Self.inSlot(symbol, lowRes: lowRes, slotWidth: slot, x: (slot - symbol.size.width) / 2, down: 0)
        }
        image?.isTemplate = true
        button.image = image
        button.setAccessibilityValue("\(mode.label) scrolling")
        button.toolTip = "Scrolling for \(mode.label.lowercased())"
    }

    /// The symbol on a canvas exactly as wide as the menu bar slot, its ink centred in it, then moved
    /// `right` and `down` points. The button centres the canvas vertically, so extra room at the top
    /// moves the symbol down. A full-width image leaves the button nothing to align, so it can't drift.
    private static func opticallyCentred(_ symbol: NSImage, lowRes: NSImage?, slotWidth: CGFloat, right: CGFloat,
                                         down: CGFloat) -> NSImage {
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
        return inSlot(symbol, lowRes: lowRes, slotWidth: slotWidth, x: max(slotWidth, size.width) / 2 - inkMid + right,
                      down: down)
    }

    /// The symbol at `x` on a canvas as wide as the menu bar slot, `down` points below centre.
    /// It's drawn on whole pixels of whichever display draws it: a symbol between two pixels is smeared
    /// across both, which shows on a 1x display (one pixel per point), where half a point is half a pixel.
    /// The canvas is a whole, even number of points tall, so the button centres it on whole points too.
    /// On a 1x display `lowRes`, if given, is drawn instead, centred where `symbol` would be.
    private static func inSlot(_ symbol: NSImage, lowRes: NSImage? = nil, slotWidth: CGFloat, x: CGFloat,
                               down: CGFloat) -> NSImage {
        let size = symbol.size
        let needed = size.height + 2 * down
        let canvas = NSSize(width: max(slotWidth, size.width), height: 2 * ceil(needed / 2))
        let y = (canvas.height - needed) / 2   // the extra room at the top is what moves it down
        return NSImage(size: canvas, flipped: false) { _ in
            let ctx = NSGraphicsContext.current?.cgContext
            let pixelsPerPoint = ctx.map { abs($0.userSpaceToDeviceSpaceTransform.a) } ?? 2
            var image = symbol
            var origin = CGPoint(x: x, y: y)
            if pixelsPerPoint < 1.5, let lowRes {
                image = lowRes
                origin.x += (size.width - lowRes.size.width) / 2
                origin.y += (size.height - lowRes.size.height) / 2
            }
            if let ctx {
                let device = ctx.convertToDeviceSpace(origin)
                // A nudge down of less than a pixel can't be drawn on a 1x display. There it's rounded down
                // to a whole pixel, then taken one pixel lower: the symbol's ink sits high in its frame, and
                // the trackpad's heavy top left needs it a little below centre to look centred.
                // (Device space may run either way up.)
                var dy = device.y.rounded()
                if down > 0, pixelsPerPoint < 1.5 {
                    let downward = ctx.convertToDeviceSpace(CGPoint(x: origin.x, y: origin.y - 1)).y < device.y
                    dy = downward ? device.y.rounded(.down) - 1 : device.y.rounded(.up) + 1
                }
                origin = ctx.convertToUserSpace(CGPoint(x: device.x.rounded(), y: dy))
            }
            image.draw(in: NSRect(origin: origin, size: image.size))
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
