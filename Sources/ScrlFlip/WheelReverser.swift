import AppKit
import ApplicationServices

// MARK: - Both at once

/// Reverses a scroll wheel's scrolling and leaves the trackpad's alone, so natural scrolling can stay
/// on for the trackpad while the wheel scrolls the traditional way.
///
/// It sits in the stream of scroll events (an event tap) and flips the direction of each event a wheel
/// sends. A wheel sends separate clicks; a trackpad, and a Magic Mouse, send continuous scrolling, which
/// passes through untouched. Changing events this way needs the Accessibility permission.
@MainActor
final class WheelReverser {
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    var isRunning: Bool { tap != nil }

    /// Whether ScrlFlip has the Accessibility permission. Checked fresh each time: it can be given or
    /// taken away in System Settings while the app runs.
    static var hasAccess: Bool { AXIsProcessTrusted() }

    /// Asks for the permission, as Ledge does: macOS shows its prompt the first time, and System
    /// Settings opens at Accessibility, where ScrlFlip is switched on.
    static func requestAccess() {
        // kAXTrustedCheckOptionPrompt's value, spelled out (the constant isn't usable under Swift 6).
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Starts reversing. False without the permission (macOS won't hand over the events).
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }
        let mask = CGEventMask(1 << CGEventType.scrollWheel.rawValue)
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                          options: .defaultTap, eventsOfInterest: mask,
                                          callback: WheelReverser.handle, userInfo: nil)
        else { return false }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.source = source
        Self.current = tap
        return true
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        CFMachPortInvalidate(tap)
        self.tap = nil
        source = nil
        Self.current = nil
    }

    /// The running tap, for the callback to turn back on (it has no reference to the reverser).
    nonisolated(unsafe) private static var current: CFMachPort?

    /// Runs for every scroll event, on the main run loop, so it does as little as it can.
    private static let handle: CGEventTapCallBack = { _, type, event, _ in
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS turns a tap off if it's ever too slow; turn it straight back on.
            if let tap = WheelReverser.current { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        case .scrollWheel:
            guard event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 else {
                return Unmanaged.passUnretained(event)   // a trackpad or a Magic Mouse
            }
            // Every form the distance comes in: whole lines, points, and fixed point. All are read
            // before any is written, because writing the lines makes macOS work out the other two
            // again (already flipped), and flipping those a second time would undo it.
            let lines = (event.getIntegerValueField(.scrollWheelEventDeltaAxis1),
                         event.getIntegerValueField(.scrollWheelEventDeltaAxis2))
            let points = (event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1),
                          event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2))
            let fixed = (event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1),
                         event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2))
            event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: -lines.0)
            event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: -lines.1)
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: -points.0)
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: -points.1)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: -fixed.0)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: -fixed.1)
            return Unmanaged.passUnretained(event)
        default:
            return Unmanaged.passUnretained(event)
        }
    }
}
