import AppKit
import Carbon.HIToolbox

/// A keyboard shortcut that works from any app. Carbon's hot keys need no permission (unlike
/// watching every key press), and the system keeps the key press from reaching the app in front.
@MainActor
final class HotKey {
    /// ⌃⌥⌘S: S for scroll. The three keys sit side by side on a MacBook and on other keyboards,
    /// need no Fn, and apps almost never use them together.
    static let switchMode = (keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(controlKey | optionKey | cmdKey),
                             symbols: "⌃⌥⌘S", spoken: "Control Option Command S")

    private var ref: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: @MainActor () -> Void

    init?(keyCode: UInt32, modifiers: UInt32, action: @escaping @MainActor () -> Void) {
        self.action = action
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let me = Unmanaged.passUnretained(self).toOpaque()
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            // Hot key events arrive on the main thread.
            nonisolated(unsafe) let data = userData
            MainActor.assumeIsolated {
                guard let data else { return }
                Unmanaged<HotKey>.fromOpaque(data).takeUnretainedValue().action()
            }
            return noErr
        }, 1, &spec, me, &handler)
        let id = EventHotKeyID(signature: OSType(0x5343524C), id: 1)   // "SCRL"
        // Fails if another app already holds the same shortcut. Kept for the app's lifetime otherwise.
        guard installed == noErr,
              RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr
        else {
            if let handler { RemoveEventHandler(handler) }
            return nil
        }
    }
}
