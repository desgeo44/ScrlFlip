import Foundation
import IOKit
import IOKit.hid

/// Notices a mouse being plugged in, paired or removed, for automatic switching. It reads what's
/// connected from the I/O Registry, so it needs no permission (it never sees what a device does).
@MainActor
final class MouseWatcher {
    private let port = IONotificationPortCreate(kIOMainPortDefault)
    private var iterators: [io_iterator_t] = []
    private let changed: @MainActor (Bool) -> Void
    private var last: Bool?

    /// Calls `changed` with whether a mouse is connected, each time that changes.
    init(changed: @escaping @MainActor (Bool) -> Void) {
        self.changed = changed
        guard let port else { return }
        IONotificationPortSetDispatchQueue(port, .main)
        let me = Unmanaged.passUnretained(self).toOpaque()
        for type in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            let result = IOServiceAddMatchingNotification(port, type, Self.matching(), { refcon, iterator in
                MouseWatcher.drain(iterator)
                // The port runs on the main queue.
                nonisolated(unsafe) let data = refcon
                MainActor.assumeIsolated {
                    guard let data else { return }
                    Unmanaged<MouseWatcher>.fromOpaque(data).takeUnretainedValue().devicesChanged()
                }
            }, me, &iterator)
            guard result == KERN_SUCCESS else { continue }
            Self.drain(iterator)   // arms the notification
            iterators.append(iterator)
        }
        last = Self.mouseConnected
    }

    /// Bluetooth mice can drop and come back in a moment (on wake, say), so wait for things to settle.
    private func devicesChanged() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                let now = Self.mouseConnected
                guard now != self.last else { return }
                self.last = now
                self.changed(now)
            }
        }
    }

    /// Anything that calls itself a mouse, except trackpads: the built-in one and a Magic Trackpad
    /// say "mouse" too, but also say they're a touch pad.
    static var mouseConnected: Bool {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching(), &iterator) == KERN_SUCCESS else { return false }
        defer { IOObjectRelease(iterator) }
        var found = false
        while case let device = IOIteratorNext(iterator), device != 0 {
            defer { IOObjectRelease(device) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(device, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            let builtIn = (property(kIOHIDBuiltInKey) as? Bool) ?? false
            let pairs = (property(kIOHIDDeviceUsagePairsKey) as? [[String: Int]]) ?? []
            let touchPad = pairs.contains {
                $0[kIOHIDDeviceUsagePageKey] == kHIDPage_Digitizer && $0[kIOHIDDeviceUsageKey] == kHIDUsage_Dig_TouchPad
            }
            let virtual = (property(kIOHIDTransportKey) as? String) == "Virtual"
            if !builtIn, !touchPad, !virtual { found = true }
        }
        return found
    }

    private static func matching() -> CFMutableDictionary {
        let dict = IOServiceMatching(kIOHIDDeviceKey)! as NSMutableDictionary
        dict[kIOHIDPrimaryUsagePageKey] = kHIDPage_GenericDesktop
        dict[kIOHIDPrimaryUsageKey] = kHIDUsage_GD_Mouse
        return dict as CFMutableDictionary
    }

    private nonisolated static func drain(_ iterator: io_iterator_t) {
        while case let object = IOIteratorNext(iterator), object != 0 { IOObjectRelease(object) }
    }
}
