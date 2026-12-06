import AppKit

// ScrlFlip: one menu bar switch between trackpad scrolling (natural) and mouse scrolling (standard).

// MARK: - Scroll direction

/// macOS calls trackpad-style scrolling "natural scrolling". Trackpad mode turns it on, Mouse mode
/// turns it off. The switch System Settings itself uses lives in a private framework: it applies at
/// once (no logging out) and saves the setting, so System Settings always shows the same value.
@MainActor
enum ScrollDirection {
    private typealias Getter = @convention(c) () -> Bool
    private typealias Setter = @convention(c) (Bool) -> Void

    private static let framework = dlopen(
        "/System/Library/PrivateFrameworks/PreferencePanesSupport.framework/PreferencePanesSupport", RTLD_LAZY)
    private static let getter: Getter? = framework.flatMap { dlsym($0, "swipeScrollDirection") }
        .map { unsafeBitCast($0, to: Getter.self) }
    private static let setter: Setter? = framework.flatMap { dlsym($0, "setSwipeScrollDirection") }
        .map { unsafeBitCast($0, to: Setter.self) }
    private static let key = "com.apple.swipescrolldirection" as CFString

    /// False if a future macOS drops the switch; the menu then says so instead of pretending.
    static var available: Bool { setter != nil }

    static var natural: Bool {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)   // pick up a change made in System Settings
        if let getter { return getter() }
        return (CFPreferencesCopyAppValue(key, kCFPreferencesAnyApplication) as? Bool) ?? true
    }

    static func set(natural: Bool) {
        guard let setter else { return }
        setter(natural)
        // Lets an open System Settings window redraw its switch.
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("SwipeScrollDirectionDidChangeNotification"), object: nil, userInfo: nil,
            deliverImmediately: true)
    }
}

enum ScrollMode: Int, CaseIterable {
    case trackpad, mouse

    var label: String { self == .trackpad ? "Trackpad" : "Mouse" }
    var symbol: String { self == .trackpad ? "rectangle.and.hand.point.up.left" : "computermouse" }
    var natural: Bool { self == .trackpad }

    @MainActor static var current: ScrollMode { ScrollDirection.natural ? .trackpad : .mouse }
}

