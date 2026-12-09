import AppKit
import AVFoundation

/// Says a switch made without the menu (the shortcut, or a mouse coming or going), while VoiceOver
/// is on. VoiceOver ignores accessibility announcements from an app that isn't in front, and a menu
/// bar app never is. So the line goes to VoiceOver through AppleScript, which queues it after what
/// VoiceOver is saying, in its own voice. That needs "Allow VoiceOver to be controlled with
/// AppleScript" in VoiceOver Utility and a one-time OK; without them, the Mac's speech voice says it.
@MainActor
final class Announcer {
    private let speech = AVSpeechSynthesizer()
    private let queue = DispatchQueue(label: "app.scrlflip.announce")

    func say(_ text: String) {
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        let quoted = text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        // Off the main thread: the first time, macOS asks for permission and the script waits for it.
        queue.async {
            var error: NSDictionary?
            NSAppleScript(source: "tell application \"VoiceOver\" to output \"\(quoted)\"")?
                .executeAndReturnError(&error)
            guard error != nil else { return }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self.speak(text) }
            }
        }
    }

    private func speak(_ text: String) {
        speech.stopSpeaking(at: .immediate)
        speech.speak(AVSpeechUtterance(string: text))
    }
}
